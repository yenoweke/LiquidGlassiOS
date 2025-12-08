import Foundation
import Metal

/// Calculates and caches Gaussian blur kernel weights
final class GaussianWeights {

    private let device: MTLDevice
    private var cachedWeightsBuffer: MTLBuffer?
    private var cachedRadius: Int = -1
    private var cachedSigma: Float = -1

    init(device: MTLDevice) {
        self.device = device
    }

    /// Get or create Metal buffer with Gaussian weights
    /// - Parameters:
    ///   - radius: Blur radius (number of samples per direction)
    ///   - sigma: Gaussian sigma (controls blur falloff)
    /// - Returns: MTLBuffer containing Float weights array
    func weightsBuffer(radius: Int, sigma: Float) -> MTLBuffer? {
        // Return cached buffer if parameters match
        if radius == cachedRadius && abs(sigma - cachedSigma) < 0.001 {
            return cachedWeightsBuffer
        }

        let weights = calculateWeights(radius: radius, sigma: sigma)

        // Create new buffer
        cachedWeightsBuffer = device.makeBuffer(
            bytes: weights,
            length: MemoryLayout<Float>.stride * weights.count,
            options: .storageModeShared
        )

        cachedRadius = radius
        cachedSigma = sigma

        return cachedWeightsBuffer
    }

    /// Calculate normalized Gaussian weights
    /// - Parameters:
    ///   - radius: Blur radius
    ///   - sigma: Gaussian sigma
    /// - Returns: Array of weights where index 0 is center weight
    func calculateWeights(radius: Int, sigma: Float) -> [Float] {
        guard radius > 0 && sigma > 0 else {
            return [1.0]
        }

        var weights = [Float](repeating: 0, count: radius + 1)
        let sigma2 = 2.0 * sigma * sigma

        // Calculate raw Gaussian values
        var sum: Float = 0
        for i in 0...radius {
            let x = Float(i)
            let weight = exp(-(x * x) / sigma2)
            weights[i] = weight

            // Count center once, others twice (symmetric)
            if i == 0 {
                sum += weight
            } else {
                sum += weight * 2
            }
        }

        // Normalize so all weights sum to 1.0
        for i in 0...radius {
            weights[i] /= sum
        }

        return weights
    }

    /// Invalidate cached buffer
    func invalidateCache() {
        cachedWeightsBuffer = nil
        cachedRadius = -1
        cachedSigma = -1
    }
}
