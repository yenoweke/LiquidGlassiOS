import UIKit

protocol SliderControlPanelDelegate: AnyObject {
    func sliderControlPanel(_ panel: SliderControlPanel, didUpdate configuration: LiquidGlassConfiguration)
}

/// Main control panel containing all parameter sliders
final class SliderControlPanel: UIView {

    // MARK: - Properties

    weak var delegate: SliderControlPanelDelegate?

    private var configuration: LiquidGlassConfiguration
    private var sliderRows: [String: SliderRowView] = [:]

    private let scrollView = UIScrollView()
    private let contentStackView = UIStackView()

    private var tintR: CGFloat = 0
    private var tintG: CGFloat = 0
    private var tintB: CGFloat = 0
    private var tintA: CGFloat = 0

    // MARK: - Initialization

    init(configuration: LiquidGlassConfiguration) {
        self.configuration = configuration
        super.init(frame: .zero)
        extractTintComponents()
        setupUI()
        populateSliders()
        syncSlidersToConfiguration()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not implemented")
    }

    // MARK: - Setup

    private func setupUI() {
        backgroundColor = UIColor.black.withAlphaComponent(0.75)

        scrollView.showsVerticalScrollIndicator = true
        scrollView.alwaysBounceVertical = true
        addSubview(scrollView)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        contentStackView.axis = .vertical
        contentStackView.spacing = 2
        scrollView.addSubview(contentStackView)

        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            contentStackView.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 8),
            contentStackView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -20),
            contentStackView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 16),
            contentStackView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -16),
            contentStackView.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -32)
        ])
    }

    private func populateSliders() {
        for (category, parameters) in SliderParameterRegistry.parametersByCategory {
            let header = SectionHeaderView(title: category.rawValue)
            contentStackView.addArrangedSubview(header)

            for definition in parameters {
                let row = SliderRowView(definition: definition)
                row.delegate = self
                sliderRows[definition.id] = row
                contentStackView.addArrangedSubview(row)
            }
        }
    }

    // MARK: - Configuration Sync

    private func extractTintComponents() {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if configuration.tint.getRed(&r, green: &g, blue: &b, alpha: &a) {
            tintR = r
            tintG = g
            tintB = b
            tintA = a
        }
    }

    private func syncSlidersToConfiguration() {
        sliderRows["blurRadius"]?.setIOSValue(configuration.blurRadius)
        sliderRows["cornerRadius"]?.setIOSValue(configuration.cornerRadius)
        sliderRows["opacity"]?.setIOSValue(configuration.opacity)

        sliderRows["refThickness"]?.setIOSValue(configuration.refThickness)
        sliderRows["refFactor"]?.setIOSValue(configuration.refFactor)
        sliderRows["refDispersion"]?.setIOSValue(configuration.refDispersion)

        sliderRows["fresnelRange"]?.setIOSValue(configuration.fresnelRange)
        sliderRows["fresnelFactor"]?.setIOSValue(configuration.fresnelFactor)
        sliderRows["fresnelHardness"]?.setIOSValue(configuration.fresnelHardness)

        sliderRows["glareRange"]?.setIOSValue(configuration.glareRange)
        sliderRows["glareFactor"]?.setIOSValue(configuration.glareFactor)
        sliderRows["glareHardness"]?.setIOSValue(configuration.glareHardness)
        sliderRows["glareConvergence"]?.setIOSValue(configuration.glareConvergence)
        sliderRows["glareAngle"]?.setIOSValue(configuration.glareAngle)
        sliderRows["glareOppositeFactor"]?.setIOSValue(configuration.glareOppositeFactor)

        sliderRows["tintR"]?.setIOSValue(tintR)
        sliderRows["tintG"]?.setIOSValue(tintG)
        sliderRows["tintB"]?.setIOSValue(tintB)
        sliderRows["tintA"]?.setIOSValue(tintA)
    }

    /// Update panel with new configuration
    func updateConfiguration(_ config: LiquidGlassConfiguration) {
        self.configuration = config
        extractTintComponents()
        syncSlidersToConfiguration()
    }
}

// MARK: - SliderRowViewDelegate

extension SliderControlPanel: SliderRowViewDelegate {

    func sliderRowView(_ row: SliderRowView, didChangeValue value: Float, for parameterId: String) {
        guard let definition = SliderParameterRegistry.parameter(for: parameterId) else { return }

        let iosValue = definition.toIOSValue(value)

        switch parameterId {
        case "blurRadius":
            configuration.blurRadius = iosValue
        case "cornerRadius":
            configuration.cornerRadius = iosValue
        case "opacity":
            configuration.opacity = iosValue

        case "refThickness":
            configuration.refThickness = iosValue
        case "refFactor":
            configuration.refFactor = iosValue
        case "refDispersion":
            configuration.refDispersion = iosValue

        case "fresnelRange":
            configuration.fresnelRange = iosValue
        case "fresnelFactor":
            configuration.fresnelFactor = iosValue
        case "fresnelHardness":
            configuration.fresnelHardness = iosValue

        case "glareRange":
            configuration.glareRange = iosValue
        case "glareFactor":
            configuration.glareFactor = iosValue
        case "glareHardness":
            configuration.glareHardness = iosValue
        case "glareConvergence":
            configuration.glareConvergence = iosValue
        case "glareAngle":
            configuration.glareAngle = iosValue
        case "glareOppositeFactor":
            configuration.glareOppositeFactor = iosValue

        case "tintR":
            tintR = iosValue
            configuration.tint = UIColor(red: tintR, green: tintG, blue: tintB, alpha: tintA)
        case "tintG":
            tintG = iosValue
            configuration.tint = UIColor(red: tintR, green: tintG, blue: tintB, alpha: tintA)
        case "tintB":
            tintB = iosValue
            configuration.tint = UIColor(red: tintR, green: tintG, blue: tintB, alpha: tintA)
        case "tintA":
            tintA = iosValue
            configuration.tint = UIColor(red: tintR, green: tintG, blue: tintB, alpha: tintA)

        default:
            break
        }

        delegate?.sliderControlPanel(self, didUpdate: configuration)
    }
}
