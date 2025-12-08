//
//  ViewController.swift
//  liquid-tg
//
//  Created by Dmitrii Chikovinskii on 04.12.2025.
//

import UIKit

class ViewController: UIViewController {

    // MARK: - Properties

    private let imageView = UIImageView()
    private let draggableBox = LiquidGlassView()
    private var controlPanel: SliderControlPanel!

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupImageView()
        setupDraggableBox()
        setupControlPanel()
    }

    // MARK: - Setup

    private func setupImageView() {
        imageView.image = UIImage(named: "BackgroundImage")
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true

        view.addSubview(imageView)

        imageView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: view.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func setupDraggableBox() {
        var config = LiquidGlassConfiguration()
        config.blurRadius = 2
        config.sigma = 1
        config.cornerRadius = 16
        config.opacity = 1.0

        draggableBox.configuration = config
        draggableBox.sourceView = imageView
        draggableBox.continuousUpdate = true

        draggableBox.frame = CGRect(x: 0, y: 0, width: 150, height: 150)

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
            controlPanel.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.4)
        ])
    }

    // MARK: - Layout

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        let availableHeight = view.bounds.height * 0.6
        draggableBox.center = CGPoint(
            x: view.bounds.width / 2,
            y: availableHeight / 2
        )
    }

    // MARK: - Gesture Handling

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: view)

        if let gestureView = gesture.view {
            var newCenter = CGPoint(
                x: gestureView.center.x + translation.x,
                y: gestureView.center.y + translation.y
            )

            let minY = gestureView.bounds.height / 2
            let maxY = view.bounds.height * 0.6 - gestureView.bounds.height / 2
            newCenter.y = max(minY, min(maxY, newCenter.y))

            let minX = gestureView.bounds.width / 2
            let maxX = view.bounds.width - gestureView.bounds.width / 2
            newCenter.x = max(minX, min(maxX, newCenter.x))

            gestureView.center = newCenter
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
