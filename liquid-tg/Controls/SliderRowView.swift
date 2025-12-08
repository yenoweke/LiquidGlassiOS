import UIKit

protocol SliderRowViewDelegate: AnyObject {
    func sliderRowView(_ row: SliderRowView, didChangeValue value: Float, for parameterId: String)
}

/// A single row containing a parameter label, slider, and value display
final class SliderRowView: UIView {

    // MARK: - Properties

    weak var delegate: SliderRowViewDelegate?

    private let definition: SliderParameterDefinition

    private let nameLabel = UILabel()
    private let slider = UISlider()
    private let valueLabel = UILabel()

    // MARK: - Initialization

    init(definition: SliderParameterDefinition) {
        self.definition = definition
        super.init(frame: .zero)
        setupUI()
        configureForDefinition()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not implemented")
    }

    // MARK: - Setup

    private func setupUI() {
        nameLabel.font = .systemFont(ofSize: 13, weight: .medium)
        nameLabel.textColor = .white.withAlphaComponent(0.9)
        nameLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        slider.addTarget(self, action: #selector(sliderValueChanged(_:)), for: .valueChanged)
        slider.minimumTrackTintColor = .systemBlue
        slider.maximumTrackTintColor = .white.withAlphaComponent(0.3)

        valueLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        valueLabel.textColor = .white.withAlphaComponent(0.7)
        valueLabel.textAlignment = .right
        valueLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        let stackView = UIStackView(arrangedSubviews: [nameLabel, slider, valueLabel])
        stackView.axis = .horizontal
        stackView.spacing = 10
        stackView.alignment = .center

        addSubview(stackView)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor),

            nameLabel.widthAnchor.constraint(equalToConstant: 90),
            valueLabel.widthAnchor.constraint(equalToConstant: 65)
        ])
    }

    private func configureForDefinition() {
        nameLabel.text = definition.displayName
        slider.minimumValue = definition.minValue
        slider.maximumValue = definition.maxValue
        slider.value = definition.defaultValue
        updateValueLabel()
    }

    // MARK: - Public Methods

    /// Set slider value from iOS internal value (with conversion)
    func setIOSValue(_ iosValue: CGFloat) {
        let displayValue = definition.fromIOSValue(iosValue)
        slider.value = displayValue
        updateValueLabel()
    }

    /// Get current iOS internal value
    var currentIOSValue: CGFloat {
        definition.toIOSValue(slider.value)
    }

    // MARK: - Private Methods

    private func updateValueLabel() {
        let formattedValue = String(format: definition.valueFormat, slider.value)
        valueLabel.text = "\(formattedValue)\(definition.suffix)"
    }

    @objc private func sliderValueChanged(_ sender: UISlider) {
        let rounded = (sender.value / definition.step).rounded() * definition.step
        sender.value = rounded

        updateValueLabel()
        delegate?.sliderRowView(self, didChangeValue: sender.value, for: definition.id)
    }
}
