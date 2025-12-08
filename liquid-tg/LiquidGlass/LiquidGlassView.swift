import UIKit
import Metal
import QuartzCore

/// A UIView that displays a real-time blur effect of content behind it.
/// Uses Metal for GPU-accelerated rendering at 60 FPS.
public class LiquidGlassView: UIView {

    // MARK: - Public Properties

    /// Configuration for blur appearance
    public var configuration: LiquidGlassConfiguration = .light {
        didSet {
            renderer?.updateConfiguration(configuration)
        }
    }

    /// The view to capture and blur (usually the background view)
    /// If nil, uses superview
    public weak var sourceView: UIView? {
        didSet {
            renderer?.updateSourceView(sourceView ?? superview)
        }
    }

    /// Whether blur updates continuously every frame
    /// Enable for animated backgrounds (scrolling, video, etc.)
    public var continuousUpdate: Bool = false {
        didSet {
            renderer?.continuousUpdate = continuousUpdate
        }
    }

    /// Whether rendering is currently active
    public var isRendering: Bool {
        renderer?.isRendering ?? false
    }

    /// Current quality level being used
    public var currentQuality: QualityLevel {
        renderer?.currentQuality ?? .medium
    }

    // MARK: - Private Properties

    private var renderer: LiquidGlassRenderer?

    // MARK: - CAMetalLayer

    public override class var layerClass: AnyClass {
        CAMetalLayer.self
    }

    public var metalLayer: CAMetalLayer {
        layer as! CAMetalLayer
    }

    // MARK: - Initialization

    public override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    /// Create with specific configuration
    public convenience init(configuration: LiquidGlassConfiguration) {
        self.init(frame: .zero)
        self.configuration = configuration
    }

    private func commonInit() {
        // Configure metal layer
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.framebufferOnly = true
        metalLayer.contentsScale = UIScreen.main.scale

        // Make view transparent so Metal content shows
        backgroundColor = .clear
        isOpaque = false

        // Disable implicit animations on layer
        metalLayer.actions = [
            "bounds": NSNull(),
            "position": NSNull(),
            "contentsScale": NSNull()
        ]
    }

    // MARK: - Lifecycle

    public override func didMoveToSuperview() {
        super.didMoveToSuperview()

        if superview != nil {
            setupRenderer()
            renderer?.startRendering()
        } else {
            renderer?.stopRendering()
            renderer = nil
        }
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()

        if let window = window {
            metalLayer.contentsScale = window.screen.scale
            renderer?.setNeedsRender()
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()

        // Update drawable size
        let scale = metalLayer.contentsScale
        let drawableSize = CGSize(
            width: bounds.width * scale,
            height: bounds.height * scale
        )

        if metalLayer.drawableSize != drawableSize {
            metalLayer.drawableSize = drawableSize
            renderer?.setNeedsRender()
        }
    }

    // MARK: - Public Methods

    /// Force re-capture of background content
    public func invalidateBackground() {
        renderer?.setNeedsRender()
    }

    /// Pause rendering (for when view is not visible)
    public func pauseRendering() {
        renderer?.stopRendering()
    }

    /// Resume rendering
    public func resumeRendering() {
        renderer?.startRendering()
    }

    /// Update blur radius
    /// - Parameters:
    ///   - radius: New blur radius
    ///   - animated: Whether to animate the change (not yet implemented)
    public func setBlurRadius(_ radius: CGFloat, animated: Bool = false) {
        configuration.blurRadius = radius
        // TODO: Implement animation via CADisplayLink interpolation
    }

    /// Update sigma value
    /// - Parameter sigma: New sigma value
    public func setSigma(_ sigma: CGFloat) {
        configuration.sigma = sigma
    }

    /// Update morph scale for drag animation
    /// - Parameter scale: Scale factor (1.0 = no deformation)
    public func setMorphScale(_ scale: CGPoint) {
        configuration.morphScale = scale
    }

    // MARK: - Private Methods

    private func setupRenderer() {
        guard renderer == nil else { return }

        let effectiveSourceView = sourceView ?? superview
        renderer = LiquidGlassRenderer(
            metalLayer: metalLayer,
            sourceView: effectiveSourceView
        )
        renderer?.configuration = configuration
        renderer?.continuousUpdate = continuousUpdate
    }
}

// MARK: - Debug

#if DEBUG
extension LiquidGlassView {

    /// Debug info about current rendering state
    public var debugInfo: String {
        guard let renderer = renderer else {
            return "Renderer not initialized"
        }

        return """
        Quality: \(renderer.currentQuality.description)
        Rendering: \(renderer.isRendering)
        Continuous: \(continuousUpdate)
        Blur radius: \(configuration.blurRadius)
        Sigma: \(configuration.effectiveSigma)
        """
    }
}
#endif
