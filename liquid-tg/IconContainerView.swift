//
//  IconContainerView.swift
//  liquid-tg
//
//  Created by Dmitrii Chikovinskii on 05.12.2025.
//

import UIKit

final class IconContainerView: UIView {

    private let iconView1: IconView
    private let iconView2: IconView
    private let iconView3: IconView
    private var allIconViews: [IconView] = []

    override init(frame: CGRect) {
        // Create icon views with SF Symbols
        iconView1 = IconView(sfSymbolName: "star.fill", title: "Star")
        iconView2 = IconView(sfSymbolName: "heart.fill", title: "Heart")
        iconView3 = IconView(sfSymbolName: "bell.fill", title: "Bell")

        super.init(frame: frame)

        allIconViews = [iconView1, iconView2, iconView3]

        setupViews()
        setupTapHandlers()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews() {
        // Configure container
        backgroundColor = .white
        layer.cornerRadius = 32
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.1
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowRadius = 8

        // Create horizontal stack view
        let stackView = UIStackView(arrangedSubviews: [iconView1, iconView2, iconView3])
        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.distribution = .equalSpacing
        stackView.spacing = 60

        addSubview(stackView)

        stackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: centerYAnchor),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 32),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -32),

            heightAnchor.constraint(equalToConstant: 64)
        ])
    }

    private func setupTapHandlers() {
        for iconView in allIconViews {
            iconView.onTap = { [weak self, weak iconView] in
                guard let self = self, let tappedView = iconView else { return }
                self.handleIconTap(tappedView)
            }
        }
    }

    private func handleIconTap(_ tappedView: IconView) {
        // Deselect all icons first
        for iconView in allIconViews {
            if iconView !== tappedView {
                iconView.setSelected(false)
            }
        }

        // Toggle the tapped icon
        tappedView.setSelected(!tappedView.isSelected)
    }

    // MARK: - Public Methods

    /// Selects all icons in the container
    func selectAllIcons(animated: Bool = true) {
        for iconView in allIconViews {
            iconView.setSelected(true, animated: animated)
        }
    }

    /// Deselects all icons in the container
    func deselectAllIcons(animated: Bool = true) {
        for iconView in allIconViews {
            iconView.setSelected(false, animated: animated)
        }
    }
}
