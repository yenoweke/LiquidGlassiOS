//
//  ViewController.swift
//  liquid-tg
//
//  Created by Dmitrii Chikovinskii on 04.12.2025.
//

import UIKit

class ViewController: UIViewController {

    private let imageView = UIImageView()
    private let draggableBox = LiquidGlassView()

    override func viewDidLoad() {
        super.viewDidLoad()
        setupImageView()
        setupDraggableBox()
    }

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
        // Configure blur effect
        var config = LiquidGlassConfiguration()
        config.blurRadius = 10
        config.sigma = 3
        config.cornerRadius = 16
        config.opacity = 1.0

        draggableBox.configuration = config
        draggableBox.sourceView = imageView
        draggableBox.continuousUpdate = true

        draggableBox.frame = CGRect(x: 0, y: 0, width: 150, height: 150)

        view.addSubview(draggableBox)

        draggableBox.center = view.center

        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        draggableBox.addGestureRecognizer(panGesture)
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: view)

        if let gestureView = gesture.view {
            gestureView.center = CGPoint(
                x: gestureView.center.x + translation.x,
                y: gestureView.center.y + translation.y
            )
        }

        gesture.setTranslation(.zero, in: view)
    }
}

