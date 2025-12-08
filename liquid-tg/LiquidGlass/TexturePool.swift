import Metal
import Foundation

/// Thread-safe texture pool for reusing intermediate render textures
final class TexturePool {

    private let device: MTLDevice
    private var pool: [TextureKey: [MTLTexture]] = [:]
    private let lock = NSLock()

    struct TextureKey: Hashable {
        let width: Int
        let height: Int
        let format: MTLPixelFormat

        func hash(into hasher: inout Hasher) {
            hasher.combine(width)
            hasher.combine(height)
            hasher.combine(format.rawValue)
        }
    }

    init(device: MTLDevice) {
        self.device = device
    }

    /// Acquire a texture from the pool or create a new one
    /// - Parameters:
    ///   - width: Texture width in pixels
    ///   - height: Texture height in pixels
    ///   - format: Pixel format (default: .bgra8Unorm)
    /// - Returns: MTLTexture ready for use as render target
    func acquire(width: Int, height: Int, format: MTLPixelFormat = .bgra8Unorm) -> MTLTexture? {
        lock.lock()
        defer { lock.unlock() }

        let key = TextureKey(width: width, height: height, format: format)

        // Try to reuse from pool
        if var available = pool[key], !available.isEmpty {
            let texture = available.removeLast()
            pool[key] = available
            return texture
        }

        // Create new texture
        return createTexture(width: width, height: height, format: format)
    }

    /// Release a texture back to the pool for reuse
    /// - Parameter texture: Texture to release
    func release(_ texture: MTLTexture) {
        lock.lock()
        defer { lock.unlock() }

        let key = TextureKey(
            width: texture.width,
            height: texture.height,
            format: texture.pixelFormat
        )

        pool[key, default: []].append(texture)
    }

    /// Release all pooled textures (call on memory warning)
    func purge() {
        lock.lock()
        defer { lock.unlock() }

        pool.removeAll()
    }

    /// Get current pool statistics
    var stats: (textureCount: Int, uniqueSizes: Int) {
        lock.lock()
        defer { lock.unlock() }

        let count = pool.values.reduce(0) { $0 + $1.count }
        return (count, pool.count)
    }

    // MARK: - Private

    private func createTexture(width: Int, height: Int, format: MTLPixelFormat) -> MTLTexture? {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: format,
            width: width,
            height: height,
            mipmapped: false
        )

        // GPU-only storage for intermediate textures (most efficient)
        descriptor.storageMode = .private
        descriptor.usage = [.renderTarget, .shaderRead]

        return device.makeTexture(descriptor: descriptor)
    }
}
