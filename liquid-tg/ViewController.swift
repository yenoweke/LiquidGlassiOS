//
//  ViewController.swift
//  liquid-tg
//
//  Created by Dmitrii Chikovinskii on 04.12.2025.
//

import UIKit

class ViewController: UIViewController {

    private let imageView = UIImageView()
    private let draggableBox = UIView()

    override func viewDidLoad() {
        super.viewDidLoad()
        setupImageView()
        setupDraggableBox()
    }

    private func setupImageView() {
        // Configure image view
        imageView.image = UIImage(named: "BackgroundImage")
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true

        // Add to view hierarchy
        view.addSubview(imageView)

        // Configure Auto Layout constraints
        imageView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: view.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func setupDraggableBox() {
        // Configure draggable box
        draggableBox.backgroundColor = UIColor.white.withAlphaComponent(0.8)
        draggableBox.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        draggableBox.layer.cornerRadius = 16

        // Add to view hierarchy
        view.addSubview(draggableBox)

        // Center the box on screen
        draggableBox.center = view.center

        // Add pan gesture recognizer for dragging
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

