import Metal
import MetalKit
import QuartzCore
import UIKit

/// Renders blur effect using Metal with CADisplayLink synchronization
final class LiquidGlassRenderer {

    // MARK: - Properties

    private weak var metalLayer: CAMetalLayer?
    private weak var sourceView: UIView?

    private let context: MetalContext
    private let texturePool: TexturePool
    private let backgroundCapture: BackgroundCapture
    private let gaussianWeights: GaussianWeights

    // Display link
    private var displayLink: CADisplayLink?
    private(set) var isRendering: Bool = false

    // Triple buffering
    private let maxFramesInFlight = 3
    private let frameSemaphore: DispatchSemaphore
    private var currentFrameIndex = 0

    // Configuration
    var configuration: LiquidGlassConfiguration = LiquidGlassConfiguration()
    var continuousUpdate: Bool = false

    // Dirty flag for on-demand rendering
    private var needsRender: Bool = true

    // View transform tracking for automatic updates
    private var lastViewFrame: CGRect = .zero
    private var lastSourceBounds: CGRect = .zero

    // Quality
    private(set) var currentQuality: QualityLevel

    // MARK: - Initialization

    init?(metalLayer: CAMetalLayer, sourceView: UIView?) {
        guard let context = MetalContext.shared else {
            return nil
        }

        self.context = context
        self.metalLayer = metalLayer
        self.sourceView = sourceView

        self.texturePool = TexturePool(device: context.device)
        self.backgroundCapture = BackgroundCapture(device: context.device)
        self.gaussianWeights = GaussianWeights(device: context.device)

        self.frameSemaphore = DispatchSemaphore(value: maxFramesInFlight)
        self.currentQuality = configuration.quality ?? context.recommendedQuality

        setupNotifications()
    }

    deinit {
        stopRendering()
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Public Methods

    func startRendering() {
        guard !isRendering else { return }

        displayLink = CADisplayLink(target: self, selector: #selector(render(_:)))
        displayLink?.add(to: .main, forMode: .common)
        isRendering = true
    }

    func stopRendering() {
        displayLink?.invalidate()
        displayLink = nil
        isRendering = false
    }

    func setNeedsRender() {
        needsRender = true
    }

    func updateSourceView(_ view: UIView?) {
        sourceView = view
        backgroundCapture.invalidateCache()
        setNeedsRender()
    }

    func updateConfiguration(_ config: LiquidGlassConfiguration) {
        configuration = config
        currentQuality = config.quality ?? context.recommendedQuality
        gaussianWeights.invalidateCache()
        setNeedsRender()
    }

    // MARK: - Render Loop

    @objc private func render(_ displayLink: CADisplayLink) {
        // Check if render is needed
        guard shouldRender() else { return }

        // Wait for available frame slot
        guard frameSemaphore.wait(timeout: .now()) == .success else { return }

        guard let metalLayer = metalLayer,
              let drawable = metalLayer.nextDrawable() else {
            frameSemaphore.signal()
            return
        }

        autoreleasepool {
            performRender(to: drawable)
        }

        needsRender = false
        currentFrameIndex = (currentFrameIndex + 1) % maxFramesInFlight
    }

    private func shouldRender() -> Bool {
        // Always render if continuous update is enabled
        if continuousUpdate { return true }

        // Render if explicitly requested
        if needsRender { return true }

        // Check if view position changed
        if let layer = metalLayer {
            let currentFrame = layer.frame
            if currentFrame != lastViewFrame {
                lastViewFrame = currentFrame
                return true
            }
        }

        // Check if source view changed
        if let source = sourceView {
            let currentBounds = source.bounds
            if currentBounds != lastSourceBounds {
                lastSourceBounds = currentBounds
                return true
            }
        }

        return false
    }

    private func performRender(to drawable: CAMetalDrawable) {
        guard let metalLayer = metalLayer,
              let sourceView = sourceView else {
            frameSemaphore.signal()
            return
        }

        // Calculate capture region in source view coordinates
        let viewFrame = metalLayer.frame
        let captureRegion = calculateCaptureRegion(viewFrame: viewFrame, in: sourceView)

        // Get render scale from quality
        let renderScale = currentQuality.renderScale

        // Capture background
        guard let sourceTexture = backgroundCapture.captureTexture(
            from: sourceView,
            region: captureRegion,
            scale: renderScale
        ) else {
            frameSemaphore.signal()
            return
        }

        // Calculate effective blur parameters
        let effectiveRadius = configuration.effectiveBlurRadius(for: currentQuality)
        let effectiveSigma = Float(configuration.effectiveSigma)

        // Get weights buffer
        guard let weightsBuffer = gaussianWeights.weightsBuffer(
            radius: effectiveRadius,
            sigma: effectiveSigma
        ) else {
            frameSemaphore.signal()
            return
        }

        // Create command buffer
        guard let commandBuffer = context.commandQueue.makeCommandBuffer() else {
            frameSemaphore.signal()
            return
        }

        // Acquire intermediate textures
        let textureWidth = sourceTexture.width
        let textureHeight = sourceTexture.height

        guard let intermediateTexture1 = texturePool.acquire(width: textureWidth, height: textureHeight),
              let intermediateTexture2 = texturePool.acquire(width: textureWidth, height: textureHeight) else {
            frameSemaphore.signal()
            return
        }

        // Setup blur uniforms
        var blurUniforms = BlurUniforms(
            texelSize: SIMD2<Float>(1.0 / Float(textureWidth), 1.0 / Float(textureHeight)),
            blurRadius: Int32(effectiveRadius),
            padding: 0
        )

        // Pass 1: Vertical blur (source → intermediate1)
        encodeBlurPass(
            commandBuffer: commandBuffer,
            sourceTexture: sourceTexture,
            destinationTexture: intermediateTexture1,
            uniforms: &blurUniforms,
            weightsBuffer: weightsBuffer,
            isHorizontal: false
        )

        // Pass 2: Horizontal blur (intermediate1 → intermediate2)
        encodeBlurPass(
            commandBuffer: commandBuffer,
            sourceTexture: intermediateTexture1,
            destinationTexture: intermediateTexture2,
            uniforms: &blurUniforms,
            weightsBuffer: weightsBuffer,
            isHorizontal: true
        )

        // Pass 3: Refraction composite to drawable
        let outputSize = SIMD2<Float>(Float(drawable.texture.width), Float(drawable.texture.height))
        encodeRefractionCompositePass(
            commandBuffer: commandBuffer,
            sourceTexture: intermediateTexture2,
            destinationTexture: drawable.texture,
            viewSize: outputSize
        )

        // Present and cleanup
        commandBuffer.present(drawable)

        commandBuffer.addCompletedHandler { [weak self] _ in
            guard let self = self else { return }

            // Release textures back to pool
            self.texturePool.release(intermediateTexture1)
            self.texturePool.release(intermediateTexture2)

            // Signal semaphore
            self.frameSemaphore.signal()
        }

        commandBuffer.commit()
    }

    // MARK: - Render Passes

    private func encodeBlurPass(
        commandBuffer: MTLCommandBuffer,
        sourceTexture: MTLTexture,
        destinationTexture: MTLTexture,
        uniforms: inout BlurUniforms,
        weightsBuffer: MTLBuffer,
        isHorizontal: Bool
    ) {
        let renderPassDescriptor = MTLRenderPassDescriptor()
        renderPassDescriptor.colorAttachments[0].texture = destinationTexture
        renderPassDescriptor.colorAttachments[0].loadAction = .dontCare
        renderPassDescriptor.colorAttachments[0].storeAction = .store

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else {
            return
        }

        let pipelineState = isHorizontal ? context.horizontalBlurPipelineState : context.verticalBlurPipelineState

        encoder.setRenderPipelineState(pipelineState!)
        encoder.setVertexBuffer(context.quadVertexBuffer, offset: 0, index: 0)
        encoder.setFragmentTexture(sourceTexture, index: 0)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<BlurUniforms>.size, index: 0)
        encoder.setFragmentBuffer(weightsBuffer, offset: 0, index: 1)

        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.endEncoding()
    }

    private func encodeCompositePass(
        commandBuffer: MTLCommandBuffer,
        sourceTexture: MTLTexture,
        destinationTexture: MTLTexture,
        viewSize: SIMD2<Float>
    ) {
        let renderPassDescriptor = MTLRenderPassDescriptor()
        renderPassDescriptor.colorAttachments[0].texture = destinationTexture
        renderPassDescriptor.colorAttachments[0].loadAction = .clear
        renderPassDescriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        renderPassDescriptor.colorAttachments[0].storeAction = .store

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else {
            return
        }

        var compositeUniforms = CompositeUniforms(
            viewSize: viewSize,
            cornerRadius: Float(configuration.cornerRadius * (metalLayer?.contentsScale ?? 1)),
            opacity: Float(configuration.opacity)
        )

        encoder.setRenderPipelineState(context.compositePipelineState)
        encoder.setVertexBuffer(context.quadVertexBuffer, offset: 0, index: 0)
        encoder.setFragmentTexture(sourceTexture, index: 0)
        encoder.setFragmentBytes(&compositeUniforms, length: MemoryLayout<CompositeUniforms>.size, index: 0)

        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.endEncoding()
    }

    private func encodeRefractionCompositePass(
        commandBuffer: MTLCommandBuffer,
        sourceTexture: MTLTexture,
        destinationTexture: MTLTexture,
        viewSize: SIMD2<Float>
    ) {
        let renderPassDescriptor = MTLRenderPassDescriptor()
        renderPassDescriptor.colorAttachments[0].texture = destinationTexture
        renderPassDescriptor.colorAttachments[0].loadAction = .clear
        renderPassDescriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        renderPassDescriptor.colorAttachments[0].storeAction = .store

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else {
            return
        }

        let scale = metalLayer?.contentsScale ?? 1

        // Extract tint color components
        var tintR: CGFloat = 0, tintG: CGFloat = 0, tintB: CGFloat = 0, tintA: CGFloat = 0
        configuration.tint.getRed(&tintR, green: &tintG, blue: &tintB, alpha: &tintA)

        var refractionUniforms = RefractionUniforms(
            viewSize: viewSize,
            cornerRadius: Float(configuration.cornerRadius * scale),
            opacity: Float(configuration.opacity),
            refThickness: Float(configuration.refThickness * scale),
            refFactor: Float(configuration.refFactor),
            fresnelRange: Float(configuration.fresnelRange),
            fresnelFactor: Float(configuration.fresnelFactor),
            fresnelHardness: Float(configuration.fresnelHardness),
            glareRange: Float(configuration.glareRange),
            glareFactor: Float(configuration.glareFactor),
            glareHardness: Float(configuration.glareHardness),
            glareConvergence: Float(configuration.glareConvergence),
            glareAngle: Float(configuration.glareAngle),
            glareOppositeFactor: Float(configuration.glareOppositeFactor),
            refDispersion: Float(configuration.refDispersion),
            padding: 0,
            morphScale: SIMD2<Float>(
                Float(configuration.morphScale.x),
                Float(configuration.morphScale.y)
            ),
            tint: SIMD4<Float>(Float(tintR), Float(tintG), Float(tintB), Float(tintA))
        )

        encoder.setRenderPipelineState(context.refractionCompositePipelineState)
        encoder.setVertexBuffer(context.quadVertexBuffer, offset: 0, index: 0)
        encoder.setFragmentTexture(sourceTexture, index: 0)
        encoder.setFragmentBytes(&refractionUniforms, length: MemoryLayout<RefractionUniforms>.size, index: 0)

        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.endEncoding()
    }

    // MARK: - Helpers

    private func calculateCaptureRegion(viewFrame: CGRect, in sourceView: UIView) -> CGRect {
        // Convert view frame to source view coordinates
        guard let superview = metalLayer?.superlayer?.delegate as? UIView else {
            return viewFrame
        }

        let convertedFrame = superview.convert(viewFrame, to: sourceView)

        // Add padding for blur sampling
        let padding = configuration.effectiveCapturePadding
        return convertedFrame.insetBy(dx: -padding, dy: -padding)
    }

    // MARK: - Notifications

    private func setupNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryWarning),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppWillResignActive),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    @objc private func handleMemoryWarning() {
        texturePool.purge()
        backgroundCapture.purge()
        gaussianWeights.invalidateCache()
    }

    @objc private func handleAppWillResignActive() {
        stopRendering()
    }

    @objc private func handleAppDidBecomeActive() {
        if metalLayer?.superlayer != nil {
            startRendering()
        }
    }
}
