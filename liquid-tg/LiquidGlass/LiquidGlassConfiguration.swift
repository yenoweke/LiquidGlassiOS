import UIKit

/// Configuration for LiquidGlassView blur effect
public struct LiquidGlassConfiguration {

    /// Blur radius in points (0-200)
    /// Higher values create stronger blur but may impact performance on older devices
    public var blurRadius: CGFloat = 4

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
    public var refThickness: CGFloat = 15.0

    /// Refraction index factor (glass is typically 1.5)
    /// Controls how strongly light bends at the edges
    public var refFactor: CGFloat = 1.42

    /// Chromatic dispersion strength (0.0 - 10.0)
    /// Controls rainbow color separation at edges due to different
    /// refraction indices for R/G/B channels
    public var refDispersion: CGFloat = 1.5

    // MARK: - Tint Properties

    /// Tint color for the glass effect
    /// Alpha controls tint intensity (0 = no tint, 1 = full tint)
    public var tint: UIColor = .clear

    // MARK: - Fresnel Properties

    /// Range of the Fresnel effect from edge (in points)
    /// Smaller values = narrower fresnel band at edges
    public var fresnelRange: CGFloat = 100.0

    /// Intensity of Fresnel highlight (0.0 - 1.0+)
    /// Higher values create brighter white highlights at edges
    public var fresnelFactor: CGFloat = 1.0

    /// Hardness/sharpness of Fresnel transition
    /// Negative values make fresnel appear further from edge
    public var fresnelHardness: CGFloat = 0.0

    // MARK: - Glare Properties

    /// Range of the glare effect from edge (in points)
    /// Smaller values = narrower glare band at edges
    public var glareRange: CGFloat = 500.0

    /// Intensity of glare highlights (0.0 - 2.0)
    /// Higher values create brighter directional highlights
    public var glareFactor: CGFloat = 1.0

    /// Hardness/sharpness of glare transition
    /// Negative values make glare appear further from edge
    public var glareHardness: CGFloat = 0.5

    /// Convergence/focus of glare effect (0.0 - 1.0)
    /// Higher values create more focused, sharper highlights
    public var glareConvergence: CGFloat = 0.8

    /// Angle of the light source in radians
    /// Controls the direction of glare highlights
    public var glareAngle: CGFloat = .pi / 4

    /// Factor for glare on the opposite side (0.0 - 1.0)
    /// Controls intensity of secondary highlights
    /// Default 0.667 matches GLSL original (0.8/1.2)
    public var glareOppositeFactor: CGFloat = 0.667

    // MARK: - Morphing Properties

    /// Current morph scale (1.0 = no deformation)
    /// Controlled automatically via velocity tracking during drag
    public var morphScale: CGPoint = CGPoint(x: 1.0, y: 1.0)

    /// Factor for how much velocity affects shape size (0.0 - 1.0)
    /// Higher values create stronger stretch effect during movement
    public var morphSizeFactor: CGFloat = 0.2

    /// Spring stiffness for returning to original shape (0.0 - 1.0)
    /// Higher values = faster return to normal
    public var morphSpringStiffness: CGFloat = 0.08

    /// Spring damping to prevent oscillation (0.0 - 1.0)
    /// Higher values = less bouncing
    public var morphSpringDamping: CGFloat = 0.8

    /// Squish factor for perpendicular axis (0.0 - 1.0)
    /// When stretching on X, Y will shrink by this ratio (and vice versa)
    /// 0.0 = no squish, 1.0 = full inverse squish (preserves "volume")
    public var morphSquishFactor: CGFloat = 0.8

    /// Lag/delay factor for morph effect (0.0 - 1.0)
    /// Higher values = more delay/smoothing before morph catches up
    /// 0.0 = instant response, 0.9 = very smooth/delayed
    public var morphLagFactor: CGFloat = 0.85

    public init() {}

    // MARK: - Computed Properties

    /// Effective sigma value (calculated if not explicitly set)
    public var effectiveSigma: CGFloat {
        sigma ?? 0 //(blurRadius / 3.0)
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
