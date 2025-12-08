import Metal
import CoreVideo
import UIKit

/// Efficiently captures UIView content into MTLTexture using CVPixelBuffer
final class BackgroundCapture {

    private let device: MTLDevice
    private var textureCache: CVMetalTextureCache?
    private var pixelBufferPool: CVPixelBufferPool?

    // Current capture size
    private var currentWidth: Int = 0
    private var currentHeight: Int = 0

    // Cached texture (for static backgrounds)
    private var cachedCVTexture: CVMetalTexture?
    private var cachedPixelBuffer: CVPixelBuffer?

    init(device: MTLDevice) {
        self.device = device
        setupTextureCache()
    }

    deinit {
        purge()
    }

    /// Capture a region of the source view into a Metal texture
    /// - Parameters:
    ///   - sourceView: View to capture
    ///   - region: Region in source view's coordinate space
    ///   - scale: Render scale (0.5 for half resolution)
    /// - Returns: MTLTexture containing captured content
    func captureTexture(
        from sourceView: UIView,
        region: CGRect,
        scale: CGFloat = 1.0
    ) -> MTLTexture? {
        // Calculate pixel dimensions
        let screenScale = sourceView.window?.screen.scale ?? UIScreen.main.scale
        let effectiveScale = screenScale * scale

        let pixelWidth = Int(ceil(region.width * effectiveScale))
        let pixelHeight = Int(ceil(region.height * effectiveScale))

        guard pixelWidth > 0 && pixelHeight > 0 else { return nil }

        // Recreate pool if size changed
        if pixelWidth != currentWidth || pixelHeight != currentHeight {
            setupPixelBufferPool(width: pixelWidth, height: pixelHeight)
            currentWidth = pixelWidth
            currentHeight = pixelHeight
        }

        // Get pixel buffer from pool
        guard let pixelBuffer = acquirePixelBuffer() else { return nil }

        // Lock pixel buffer for CPU write
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }

        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)

        // Create CGContext for rendering
        guard let context = CGContext(
            data: baseAddress,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }

        // Setup transform for the region
        context.translateBy(x: 0, y: CGFloat(pixelHeight))
        context.scaleBy(x: effectiveScale, y: -effectiveScale)
        context.translateBy(x: -region.origin.x, y: -region.origin.y)

        // Render the layer
        sourceView.layer.render(in: context)

        // Create Metal texture from pixel buffer
        return createTexture(from: pixelBuffer)
    }

    /// Invalidate cached capture
    func invalidateCache() {
        cachedCVTexture = nil
        cachedPixelBuffer = nil
    }

    /// Release all resources
    func purge() {
        invalidateCache()
        pixelBufferPool = nil
        textureCache = nil
        currentWidth = 0
        currentHeight = 0
    }

    // MARK: - Private

    private func setupTextureCache() {
        var cache: CVMetalTextureCache?
        let result = CVMetalTextureCacheCreate(
            kCFAllocatorDefault,
            nil,
            device,
            nil,
            &cache
        )

        if result == kCVReturnSuccess {
            textureCache = cache
        }
    }

    private func setupPixelBufferPool(width: Int, height: Int) {
        pixelBufferPool = nil

        let poolAttributes: [String: Any] = [
            kCVPixelBufferPoolMinimumBufferCountKey as String: 3
        ]

        let pixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ]

        var pool: CVPixelBufferPool?
        let result = CVPixelBufferPoolCreate(
            kCFAllocatorDefault,
            poolAttributes as CFDictionary,
            pixelBufferAttributes as CFDictionary,
            &pool
        )

        if result == kCVReturnSuccess {
            pixelBufferPool = pool
        }
    }

    private func acquirePixelBuffer() -> CVPixelBuffer? {
        guard let pool = pixelBufferPool else { return nil }

        var pixelBuffer: CVPixelBuffer?
        let result = CVPixelBufferPoolCreatePixelBuffer(
            kCFAllocatorDefault,
            pool,
            &pixelBuffer
        )

        return result == kCVReturnSuccess ? pixelBuffer : nil
    }

    private func createTexture(from pixelBuffer: CVPixelBuffer) -> MTLTexture? {
        guard let cache = textureCache else { return nil }

        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)

        var cvTexture: CVMetalTexture?
        let result = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault,
            cache,
            pixelBuffer,
            nil,
            .bgra8Unorm,
            width,
            height,
            0,
            &cvTexture
        )

        guard result == kCVReturnSuccess, let texture = cvTexture else {
            return nil
        }

        // Keep reference to prevent deallocation
        cachedCVTexture = texture
        cachedPixelBuffer = pixelBuffer

        return CVMetalTextureGetTexture(texture)
    }
}
