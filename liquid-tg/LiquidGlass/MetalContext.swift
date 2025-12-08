import Metal
import UIKit

final class MetalContext {

    static let shared: MetalContext? = {
        guard let device = MTLCreateSystemDefaultDevice() else {
            return nil
        }
        return MetalContext(device: device)
    }()

    let device: MTLDevice
    let commandQueue: MTLCommandQueue
    let library: MTLLibrary

    // Pipeline states
    private(set) var horizontalBlurPipelineState: MTLRenderPipelineState!
    private(set) var verticalBlurPipelineState: MTLRenderPipelineState!
    private(set) var compositePipelineState: MTLRenderPipelineState!
    private(set) var refractionCompositePipelineState: MTLRenderPipelineState!

    // Vertex buffer for full-screen quad
    private(set) var quadVertexBuffer: MTLBuffer!

    // Quality settings based on device capability
    let recommendedQuality: QualityLevel

    private init?(device: MTLDevice) {
        self.device = device

        guard let commandQueue = device.makeCommandQueue() else {
            return nil
        }
        self.commandQueue = commandQueue

        guard let library = device.makeDefaultLibrary() else {
            return nil
        }
        self.library = library

        self.recommendedQuality = Self.detectQualityLevel(device: device)

        do {
            try setupPipelineStates()
            setupQuadVertexBuffer()
        } catch {
            print("MetalContext: Failed to setup pipeline states: \(error)")
            return nil
        }
    }

    private func setupPipelineStates() throws {
        let vertexFunction = library.makeFunction(name: "vertexPassthrough")
        let horizontalBlurFunction = library.makeFunction(name: "gaussianBlurHorizontal")
        let verticalBlurFunction = library.makeFunction(name: "gaussianBlurVertical")
        let compositeFunction = library.makeFunction(name: "compositeFragment")

        // Blur pipeline descriptor (for intermediate textures)
        let blurPipelineDescriptor = MTLRenderPipelineDescriptor()
        blurPipelineDescriptor.vertexFunction = vertexFunction
        blurPipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm

        // Horizontal blur
        blurPipelineDescriptor.fragmentFunction = horizontalBlurFunction
        horizontalBlurPipelineState = try device.makeRenderPipelineState(descriptor: blurPipelineDescriptor)

        // Vertical blur
        blurPipelineDescriptor.fragmentFunction = verticalBlurFunction
        verticalBlurPipelineState = try device.makeRenderPipelineState(descriptor: blurPipelineDescriptor)

        // Composite pipeline (for final output with alpha blending)
        let compositePipelineDescriptor = MTLRenderPipelineDescriptor()
        compositePipelineDescriptor.vertexFunction = vertexFunction
        compositePipelineDescriptor.fragmentFunction = compositeFunction
        compositePipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        compositePipelineDescriptor.colorAttachments[0].isBlendingEnabled = true
        compositePipelineDescriptor.colorAttachments[0].rgbBlendOperation = .add
        compositePipelineDescriptor.colorAttachments[0].alphaBlendOperation = .add
        compositePipelineDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        compositePipelineDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        compositePipelineDescriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        compositePipelineDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        compositePipelineState = try device.makeRenderPipelineState(descriptor: compositePipelineDescriptor)

        // Refraction composite pipeline (with alpha blending)
        let refractionCompositeFunction = library.makeFunction(name: "refractionCompositeFragment")

        let refractionPipelineDescriptor = MTLRenderPipelineDescriptor()
        refractionPipelineDescriptor.vertexFunction = vertexFunction
        refractionPipelineDescriptor.fragmentFunction = refractionCompositeFunction
        refractionPipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        refractionPipelineDescriptor.colorAttachments[0].isBlendingEnabled = true
        refractionPipelineDescriptor.colorAttachments[0].rgbBlendOperation = .add
        refractionPipelineDescriptor.colorAttachments[0].alphaBlendOperation = .add
        refractionPipelineDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        refractionPipelineDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        refractionPipelineDescriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        refractionPipelineDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        refractionCompositePipelineState = try device.makeRenderPipelineState(descriptor: refractionPipelineDescriptor)
    }

    private func setupQuadVertexBuffer() {
        // Full-screen quad vertices (position and texCoord)
        // Using triangle strip: 4 vertices
        let vertices: [Vertex] = [
            Vertex(position: SIMD2<Float>(-1, -1), texCoord: SIMD2<Float>(0, 1)), // bottom-left
            Vertex(position: SIMD2<Float>( 1, -1), texCoord: SIMD2<Float>(1, 1)), // bottom-right
            Vertex(position: SIMD2<Float>(-1,  1), texCoord: SIMD2<Float>(0, 0)), // top-left
            Vertex(position: SIMD2<Float>( 1,  1), texCoord: SIMD2<Float>(1, 0)), // top-right
        ]

        quadVertexBuffer = device.makeBuffer(
            bytes: vertices,
            length: MemoryLayout<Vertex>.stride * vertices.count,
            options: .storageModeShared
        )
    }

    private static func detectQualityLevel(device: MTLDevice) -> QualityLevel {
        // Check GPU family support for iOS
        if #available(iOS 13.0, *) {
            if device.supportsFamily(.apple7) {
                return .ultra  // A14 Bionic and later (iPhone 12+)
            } else if device.supportsFamily(.apple5) {
                return .high   // A12 Bionic and later (iPhone XS+)
            } else if device.supportsFamily(.apple4) {
                return .medium // A11 (iPhone 8/X)
            } else if device.supportsFamily(.apple3) {
                return .medium // A9/A10 (iPhone 6s/7)
            }
        }
        return .low
    }
}

// MARK: - Quality Level

public enum QualityLevel: Int, CaseIterable {
    case low = 0
    case medium = 1
    case high = 2
    case ultra = 3

    var maxBlurRadius: Int {
        switch self {
        case .low: return 16
        case .medium: return 32
        case .high: return 64
        case .ultra: return 100
        }
    }

    var renderScale: CGFloat {
        switch self {
        case .low: return 0.5
        case .medium: return 0.75
        case .high: return 1.0
        case .ultra: return 1.0
        }
    }

    var description: String {
        switch self {
        case .low: return "Low (iPhone 6s/7)"
        case .medium: return "Medium (iPhone 8/X)"
        case .high: return "High (iPhone 11+)"
        case .ultra: return "Ultra (iPhone 12 Pro+)"
        }
    }
}
