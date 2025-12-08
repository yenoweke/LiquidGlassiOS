import UIKit
import QuartzCore

// MARK: - Delegate Protocol

/// Protocol for customizing drag behavior of LiquidGlassView
public protocol LiquidGlassMorphingGestureDelegate: AnyObject {

    /// Called when drag gesture begins
    /// - Parameter handler: The gesture handler
    func morphingGestureDidBegin(_ handler: LiquidGlassMorphingGestureHandler)

    /// Returns the new center position for the view during drag
    /// - Parameters:
    ///   - handler: The gesture handler
    ///   - translation: Translation since last reset
    ///   - currentCenter: Current center of the view
    ///   - bounds: Bounds of the superview
    /// - Returns: New center position, or nil to prevent movement
    func morphingGesture(
        _ handler: LiquidGlassMorphingGestureHandler,
        positionForTranslation translation: CGPoint,
        currentCenter: CGPoint,
        in bounds: CGRect
    ) -> CGPoint?

    /// Called when drag gesture ends
    /// - Parameters:
    ///   - handler: The gesture handler
    ///   - velocity: Final velocity of the gesture
    func morphingGestureDidEnd(_ handler: LiquidGlassMorphingGestureHandler, velocity: CGPoint)
}

// MARK: - Default Implementations

public extension LiquidGlassMorphingGestureDelegate {
    func morphingGestureDidBegin(_ handler: LiquidGlassMorphingGestureHandler) {}
    func morphingGestureDidEnd(_ handler: LiquidGlassMorphingGestureHandler, velocity: CGPoint) {}
}

// MARK: - Gesture Handler

/// Handles pan gesture with morphing animation for LiquidGlassView
///
/// This class encapsulates:
/// - Velocity tracking from pan gesture
/// - Spring-based morphing animation
/// - Position updates via delegate
///
/// Usage:
/// ```swift
/// let handler = LiquidGlassMorphingGestureHandler(targetView: liquidGlassView)
/// handler.delegate = self
/// ```
public final class LiquidGlassMorphingGestureHandler {

    // MARK: - Public Properties

    /// Delegate for handling position updates and lifecycle events
    public weak var delegate: LiquidGlassMorphingGestureDelegate?

    /// Whether morphing effect is enabled (default: true)
    public var isMorphingEnabled: Bool = true

    /// Current drag state
    public private(set) var isDragging: Bool = false

    /// The target view being controlled
    public var targetView: LiquidGlassView? {
        _targetView
    }

    // MARK: - Private Properties

    private weak var _targetView: LiquidGlassView?
    private var panGestureRecognizer: UIPanGestureRecognizer?

    // Velocity tracking
    private var lastDragPosition: CGPoint = .zero
    private var lastDragTime: CFTimeInterval = 0

    // Spring animation state
    private var currentMorphScale: CGPoint = CGPoint(x: 1.0, y: 1.0)
    private var targetMorphScale: CGPoint = CGPoint(x: 1.0, y: 1.0)
    private var laggedTargetMorphScale: CGPoint = CGPoint(x: 1.0, y: 1.0)
    private var springVelocity: CGPoint = .zero

    // Display link for animation
    private var displayLink: CADisplayLink?

    // MARK: - Initialization

    /// Creates a gesture handler for the specified LiquidGlassView
    /// - Parameter targetView: The view to attach the gesture to
    public init(targetView: LiquidGlassView) {
        self._targetView = targetView
        setupGestureRecognizer()
    }

    deinit {
        stopAnimation()
        removeGestureRecognizer()
    }

    // MARK: - Private Setup

    private func setupGestureRecognizer() {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        _targetView?.addGestureRecognizer(pan)
        panGestureRecognizer = pan
    }

    private func removeGestureRecognizer() {
        if let gesture = panGestureRecognizer, let view = gesture.view {
            view.removeGestureRecognizer(gesture)
        }
        panGestureRecognizer = nil
    }

    // MARK: - Gesture Handling

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let targetView = _targetView,
              let superview = targetView.superview else { return }

        let translation = gesture.translation(in: superview)
        let currentTime = CACurrentMediaTime()

        switch gesture.state {
        case .began:
            handleGestureBegan(gesture: gesture, in: superview, at: currentTime)

        case .changed:
            handleGestureChanged(
                gesture: gesture,
                translation: translation,
                targetView: targetView,
                superview: superview,
                currentTime: currentTime
            )

        case .ended, .cancelled:
            handleGestureEnded(gesture: gesture, in: superview)

        default:
            break
        }

        gesture.setTranslation(.zero, in: superview)
    }

    private func handleGestureBegan(gesture: UIPanGestureRecognizer, in superview: UIView, at currentTime: CFTimeInterval) {
        lastDragPosition = gesture.location(in: superview)
        lastDragTime = currentTime
        isDragging = true
        startAnimation()
        delegate?.morphingGestureDidBegin(self)
    }

    private func handleGestureChanged(
        gesture: UIPanGestureRecognizer,
        translation: CGPoint,
        targetView: LiquidGlassView,
        superview: UIView,
        currentTime: CFTimeInterval
    ) {
        // Calculate velocity for morphing
        let currentPosition = gesture.location(in: superview)
        let dt = currentTime - lastDragTime

        if dt > 0.001 && isMorphingEnabled {
            let velocity = CGPoint(
                x: (currentPosition.x - lastDragPosition.x) / dt,
                y: (currentPosition.y - lastDragPosition.y) / dt
            )
            updateTargetMorphScale(from: velocity)
        }

        lastDragPosition = currentPosition
        lastDragTime = currentTime

        // Request new position from delegate
        if let newCenter = delegate?.morphingGesture(
            self,
            positionForTranslation: translation,
            currentCenter: targetView.center,
            in: superview.bounds
        ) {
            targetView.center = newCenter
        }
    }

    private func handleGestureEnded(gesture: UIPanGestureRecognizer, in superview: UIView) {
        isDragging = false
        targetMorphScale = CGPoint(x: 1.0, y: 1.0)
        delegate?.morphingGestureDidEnd(self, velocity: gesture.velocity(in: superview))
    }

    private func updateTargetMorphScale(from velocity: CGPoint) {
        guard let config = _targetView?.configuration else { return }

        // Clamp velocity to avoid extreme values
        let maxVelocity: CGFloat = 5000
        let clampedVelocity = CGPoint(
            x: max(-maxVelocity, min(maxVelocity, velocity.x)),
            y: max(-maxVelocity, min(maxVelocity, velocity.y))
        )

        let sizeFactor = config.morphSizeFactor
        let squishFactor = config.morphSquishFactor

        // Calculate stretch amount for each axis
        let stretchX = abs(clampedVelocity.x / 1000.0) * sizeFactor
        let stretchY = abs(clampedVelocity.y / 1000.0) * sizeFactor

        // When stretching on one axis, squish the other
        targetMorphScale = CGPoint(
            x: max(0.5, 1.0 + stretchX - stretchY * squishFactor),
            y: max(0.5, 1.0 + stretchY - stretchX * squishFactor)
        )
    }

    // MARK: - Spring Animation

    private func startAnimation() {
        guard displayLink == nil else { return }

        displayLink = CADisplayLink(target: self, selector: #selector(updateAnimation))
        displayLink?.add(to: .main, forMode: .common)
    }

    private func stopAnimation() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func updateAnimation(_ displayLink: CADisplayLink) {
        guard let config = _targetView?.configuration else { return }

        let stiffness = config.morphSpringStiffness
        let damping = config.morphSpringDamping
        let lagFactor = config.morphLagFactor

        // Apply lag - smoothly interpolate lagged target towards actual target
        // Cubic curve provides more control at high lag values
        let smoothingRate = 1.0 - pow(lagFactor, 3.0)
        laggedTargetMorphScale = CGPoint(
            x: laggedTargetMorphScale.x + (targetMorphScale.x - laggedTargetMorphScale.x) * smoothingRate,
            y: laggedTargetMorphScale.y + (targetMorphScale.y - laggedTargetMorphScale.y) * smoothingRate
        )

        // Spring physics for X axis
        let forceX = (laggedTargetMorphScale.x - currentMorphScale.x) * stiffness
        springVelocity.x += forceX
        springVelocity.x *= damping
        currentMorphScale.x += springVelocity.x

        // Spring physics for Y axis
        let forceY = (laggedTargetMorphScale.y - currentMorphScale.y) * stiffness
        springVelocity.y += forceY
        springVelocity.y *= damping
        currentMorphScale.y += springVelocity.y

        // Update view's morph scale
        _targetView?.setMorphScale(currentMorphScale)

        // Check if animation should stop (only when not dragging)
        if !isDragging && shouldStopAnimation() {
            finalizeAnimation()
        }
    }

    private func shouldStopAnimation() -> Bool {
        let epsilon: CGFloat = 0.001

        let atRestTarget = targetMorphScale.x == 1.0 && targetMorphScale.y == 1.0
        let laggedSettled = abs(laggedTargetMorphScale.x - 1.0) < epsilon &&
                           abs(laggedTargetMorphScale.y - 1.0) < epsilon
        let reachedTarget = abs(currentMorphScale.x - 1.0) < epsilon &&
                           abs(currentMorphScale.y - 1.0) < epsilon
        let velocityNegligible = abs(springVelocity.x) < epsilon &&
                                 abs(springVelocity.y) < epsilon

        return atRestTarget && laggedSettled && reachedTarget && velocityNegligible
    }

    private func finalizeAnimation() {
        currentMorphScale = CGPoint(x: 1.0, y: 1.0)
        laggedTargetMorphScale = CGPoint(x: 1.0, y: 1.0)
        springVelocity = .zero
        _targetView?.setMorphScale(currentMorphScale)
        stopAnimation()
    }

    // MARK: - Public Methods

    /// Resets morph scale to default (1.0, 1.0) immediately
    public func resetMorphScale() {
        targetMorphScale = CGPoint(x: 1.0, y: 1.0)
        currentMorphScale = CGPoint(x: 1.0, y: 1.0)
        laggedTargetMorphScale = CGPoint(x: 1.0, y: 1.0)
        springVelocity = .zero
        _targetView?.setMorphScale(currentMorphScale)
    }

    /// Detaches the gesture handler from its target view
    public func detach() {
        stopAnimation()
        removeGestureRecognizer()
        _targetView = nil
    }
}
