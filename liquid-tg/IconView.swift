//
//  IconView.swift
//  liquid-tg
//
//  Created by Dmitrii Chikovinskii on 05.12.2025.
//

import UIKit

final class IconView: UIView {

    private let iconImageView = UIImageView()
    private let titleLabel = UILabel()
    private(set) var isSelected = false

    var onTap: (() -> Void)?

    init(sfSymbolName: String, title: String) {
        super.init(frame: .zero)

        // Configure icon
        let config = UIImage.SymbolConfiguration(pointSize: 32, weight: .regular)
        iconImageView.image = UIImage(systemName: sfSymbolName, withConfiguration: config)
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.tintColor = .label

        // Configure label
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 11)
        titleLabel.textAlignment = .center
        titleLabel.textColor = .label

        setupViews()

        // Add tap gesture
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        addGestureRecognizer(tapGesture)
        isUserInteractionEnabled = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews() {
        // Create vertical stack
        let stackView = UIStackView(arrangedSubviews: [iconImageView, titleLabel])
        stackView.axis = .vertical
        stackView.alignment = .center
        stackView.spacing = 0

        addSubview(stackView)

        stackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor),

            iconImageView.widthAnchor.constraint(equalToConstant: 32),
            iconImageView.heightAnchor.constraint(equalToConstant: 32)
        ])
    }

    @objc private func handleTap() {
        onTap?()
    }

    func setSelected(_ selected: Bool, animated: Bool = true) {
        isSelected = selected

        let targetScale: CGFloat = selected ? 1.20 : 1.0
        let targetColor: UIColor = selected ? .systemBlue : .label

        if animated {
            UIView.animate(
                withDuration: 0.25,
                delay: 0,
                usingSpringWithDamping: 0.7,
                initialSpringVelocity: 0.5,
                options: [.allowUserInteraction]
            ) {
                self.iconImageView.transform = CGAffineTransform(scaleX: targetScale, y: targetScale)
                self.titleLabel.transform = CGAffineTransform(scaleX: targetScale, y: targetScale)
                self.iconImageView.tintColor = targetColor
                self.titleLabel.textColor = targetColor
            }
        } else {
            iconImageView.transform = CGAffineTransform(scaleX: targetScale, y: targetScale)
            titleLabel.transform = CGAffineTransform(scaleX: targetScale, y: targetScale)
            iconImageView.tintColor = targetColor
            titleLabel.textColor = targetColor
        }
    }
}
