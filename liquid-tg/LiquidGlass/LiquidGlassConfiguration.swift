import UIKit

/// Configuration for LiquidGlassView blur effect
public struct LiquidGlassConfiguration {

    /// Blur radius in points (0-200)
    /// Higher values create stronger blur but may impact performance on older devices
    public var blurRadius: CGFloat = 20

    /// Gaussian sigma controlling blur falloff
    /// If nil, defaults to blurRadius / 3 (standard Gaussian distribution)
    public var sigma: CGFloat?

    /// Corner radius in points for rounded corners
    public var cornerRadius: CGFloat = 16

    /// Quality level for rendering
    /// If nil, automatically detected based on device capability
    public var quality: QualityLevel?

    /// Overall opacity of the blur effect (0.0 - 1.0)
    public var opacity: CGFloat = 1.0

    /// Padding around the view for blur sampling (in points)
    /// Larger blur radius needs more padding to avoid edge artifacts
    /// If nil, automatically calculated as blurRadius * 1.5
    public var capturePadding: CGFloat?

    // MARK: - Refraction Properties

    /// Thickness of the refraction edge effect in points
    /// Higher values create a wider refraction zone from the edge
    public var refThickness: CGFloat = 20.0

    /// Refraction index factor (glass is typically 1.5)
    /// Controls how strongly light bends at the edges
    public var refFactor: CGFloat = 1.5

    // MARK: - Fresnel Properties

    /// Range of the Fresnel effect from edge (in points)
    /// Smaller values = narrower fresnel band at edges
    public var fresnelRange: CGFloat = 500.0

    /// Intensity of Fresnel highlight (0.0 - 1.0+)
    /// Higher values create brighter white highlights at edges
    public var fresnelFactor: CGFloat = 1.0

    /// Hardness/sharpness of Fresnel transition
    /// Negative values make fresnel appear further from edge
    public var fresnelHardness: CGFloat = 0.0

    public init() {}

    // MARK: - Computed Properties

    /// Effective sigma value (calculated if not explicitly set)
    public var effectiveSigma: CGFloat {
        sigma ?? (blurRadius / 3.0)
    }

    /// Effective capture padding
    public var effectiveCapturePadding: CGFloat {
        capturePadding ?? (blurRadius * 1.5)
    }

    /// Clamped blur radius based on quality level
    public func effectiveBlurRadius(for quality: QualityLevel) -> Int {
        min(Int(blurRadius), quality.maxBlurRadius)
    }
}

// MARK: - Convenience Initializers

public extension LiquidGlassConfiguration {

    /// Create a light blur configuration (subtle effect)
    static var light: LiquidGlassConfiguration {
        var config = LiquidGlassConfiguration()
        config.blurRadius = 10
        config.opacity = 0.9
        return config
    }

    /// Create a regular blur configuration (balanced)
    static var regular: LiquidGlassConfiguration {
        var config = LiquidGlassConfiguration()
        config.blurRadius = 25
        config.opacity = 1.0
        return config
    }

    /// Create a prominent blur configuration (strong effect)
    static var prominent: LiquidGlassConfiguration {
        var config = LiquidGlassConfiguration()
        config.blurRadius = 50
        config.opacity = 1.0
        return config
    }

    /// Create configuration with specific radius and corner radius
    static func custom(blurRadius: CGFloat, cornerRadius: CGFloat = 16) -> LiquidGlassConfiguration {
        var config = LiquidGlassConfiguration()
        config.blurRadius = blurRadius
        config.cornerRadius = cornerRadius
        return config
    }
}
