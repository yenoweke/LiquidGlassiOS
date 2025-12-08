//
//  ViewController.swift
//  liquid-tg
//
//  Created by Dmitrii Chikovinskii on 04.12.2025.
//

import UIKit

class ViewController: UIViewController {

    // MARK: - Properties

    private let contentContainerView = UIView()
    private let imageView = UIImageView()
    private let iconContainerView = IconContainerView()
    private let draggableBox = LiquidGlassView()
    private var controlPanel: SliderControlPanel!
    private var initialLayoutDone = false

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupContentContainer()
        setupImageView()
        setupIconContainerView()
        setupDraggableBox()
        setupControlPanel()
    }

    // MARK: - Setup

    private func setupContentContainer() {
        contentContainerView.backgroundColor = .clear
        view.addSubview(contentContainerView)

        contentContainerView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            contentContainerView.topAnchor.constraint(equalTo: view.topAnchor),
            contentContainerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func setupImageView() {
        imageView.image = UIImage(named: "BackgroundImage")
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true

        contentContainerView.addSubview(imageView)

        imageView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentContainerView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentContainerView.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentContainerView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentContainerView.trailingAnchor)
        ])
    }

    private func setupIconContainerView() {
        contentContainerView.addSubview(iconContainerView)

        iconContainerView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconContainerView.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
    }

    private func setupDraggableBox() {
        var config = LiquidGlassConfiguration()
        config.cornerRadius = 37
        config.opacity = 1.0
        // config.capturePadding = 8.0

        draggableBox.configuration = config
        draggableBox.sourceView = contentContainerView
        draggableBox.continuousUpdate = true

        draggableBox.frame = CGRect(x: 0, y: 0, width: 100, height: 74)

        view.addSubview(draggableBox)

        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        draggableBox.addGestureRecognizer(panGesture)
    }

    private func setupControlPanel() {
        controlPanel = SliderControlPanel(configuration: draggableBox.configuration)
        controlPanel.delegate = self

        view.addSubview(controlPanel)

        controlPanel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            controlPanel.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            controlPanel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            controlPanel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            controlPanel.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.4),

            // Position iconContainerView 16pt above controlPanel
            iconContainerView.bottomAnchor.constraint(equalTo: controlPanel.topAnchor, constant: -16)
        ])
    }

    // MARK: - Layout

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        // Only set initial position once, preserve X position after that
        if !initialLayoutDone {
            draggableBox.center = CGPoint(
                x: view.bounds.width / 2,
                y: iconContainerView.center.y
            )
            initialLayoutDone = true
        } else {
            // Keep current X, update Y to match iconContainerView
            draggableBox.center = CGPoint(
                x: draggableBox.center.x,
                y: iconContainerView.center.y
            )
        }
    }

    // MARK: - Gesture Handling

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: view)

        if let gestureView = gesture.view {
            // Only horizontal movement allowed
            var newCenterX = gestureView.center.x + translation.x

            // Horizontal bounds
            let minX = gestureView.bounds.width / 2
            let maxX = view.bounds.width - gestureView.bounds.width / 2
            newCenterX = max(minX, min(maxX, newCenterX))

            // Keep Y fixed at iconContainerView center
            gestureView.center = CGPoint(
                x: newCenterX,
                y: iconContainerView.center.y
            )
        }

        gesture.setTranslation(.zero, in: view)
    }
}

// MARK: - SliderControlPanelDelegate

extension ViewController: SliderControlPanelDelegate {

    func sliderControlPanel(_ panel: SliderControlPanel, didUpdate configuration: LiquidGlassConfiguration) {
        draggableBox.configuration = configuration
    }
}
