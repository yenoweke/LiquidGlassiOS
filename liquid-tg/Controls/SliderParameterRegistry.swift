import UIKit

/// Registry of all configurable slider parameters
struct SliderParameterRegistry {

    static let allParameters: [SliderParameterDefinition] = [
        // MARK: - Blur Parameters
        SliderParameterDefinition(
            id: "blurRadius",
            displayName: "Blur Radius",
            category: .blur,
            minValue: 1, maxValue: 200, defaultValue: 1, step: 1,
            valueFormat: "%.0f", suffix: "px",
            toIOSValue: { CGFloat($0) },
            fromIOSValue: { Float($0) }
        ),
        SliderParameterDefinition(
            id: "cornerRadius",
            displayName: "Corner Radius",
            category: .blur,
            minValue: 1, maxValue: 100, defaultValue: 16, step: 1,
            valueFormat: "%.0f", suffix: "px",
            toIOSValue: { CGFloat($0) },
            fromIOSValue: { Float($0) }
        ),
        SliderParameterDefinition(
            id: "opacity",
            displayName: "Opacity",
            category: .blur,
            minValue: 0, maxValue: 1, defaultValue: 1, step: 0.01,
            valueFormat: "%.2f", suffix: "",
            toIOSValue: { CGFloat($0) },
            fromIOSValue: { Float($0) }
        ),

        // MARK: - Refraction Parameters
        SliderParameterDefinition(
            id: "refThickness",
            displayName: "Thickness",
            category: .refraction,
            minValue: 1, maxValue: 80, defaultValue: 20, step: 0.01,
            valueFormat: "%.1f", suffix: "",
            toIOSValue: { CGFloat($0) },
            fromIOSValue: { Float($0) }
        ),
        SliderParameterDefinition(
            id: "refFactor",
            displayName: "Refr. Index",
            category: .refraction,
            minValue: 1, maxValue: 4, defaultValue: 1.4, step: 0.01,
            valueFormat: "%.2f", suffix: "",
            toIOSValue: { CGFloat($0) },
            fromIOSValue: { Float($0) }
        ),
        SliderParameterDefinition(
            id: "refDispersion",
            displayName: "Dispersion",
            category: .refraction,
            minValue: 0, maxValue: 50, defaultValue: 7, step: 0.01,
            valueFormat: "%.1f", suffix: "",
            toIOSValue: { CGFloat($0) },
            fromIOSValue: { Float($0) }
        ),

        // MARK: - Fresnel Parameters
        SliderParameterDefinition(
            id: "fresnelRange",
            displayName: "Range",
            category: .fresnel,
            minValue: 0, maxValue: 100, defaultValue: 30, step: 0.01,
            valueFormat: "%.1f", suffix: "",
            toIOSValue: { CGFloat($0) * 16.67 },
            fromIOSValue: { Float($0) / 16.67 }
        ),
        SliderParameterDefinition(
            id: "fresnelFactor",
            displayName: "Intensity",
            category: .fresnel,
            minValue: 0, maxValue: 100, defaultValue: 20, step: 0.01,
            valueFormat: "%.1f", suffix: "%",
            toIOSValue: { CGFloat($0) / 50.0 },
            fromIOSValue: { Float($0) * 50.0 }
        ),
        SliderParameterDefinition(
            id: "fresnelHardness",
            displayName: "Hardness",
            category: .fresnel,
            minValue: 0, maxValue: 100, defaultValue: 20, step: 0.01,
            valueFormat: "%.1f", suffix: "",
            toIOSValue: { CGFloat(($0 - 50.0) / 100.0) },
            fromIOSValue: { Float($0 * 100.0 + 50.0) }
        ),

        // MARK: - Glare Parameters
        SliderParameterDefinition(
            id: "glareRange",
            displayName: "Range",
            category: .glare,
            minValue: 0, maxValue: 100, defaultValue: 30, step: 0.01,
            valueFormat: "%.1f", suffix: "",
            toIOSValue: { CGFloat($0) * 16.67 },
            fromIOSValue: { Float($0) / 16.67 }
        ),
        SliderParameterDefinition(
            id: "glareFactor",
            displayName: "Intensity",
            category: .glare,
            minValue: 0, maxValue: 120, defaultValue: 90, step: 0.01,
            valueFormat: "%.1f", suffix: "%",
            toIOSValue: { CGFloat($0) / 50.0 },
            fromIOSValue: { Float($0) * 50.0 }
        ),
        SliderParameterDefinition(
            id: "glareHardness",
            displayName: "Hardness",
            category: .glare,
            minValue: 0, maxValue: 100, defaultValue: 20, step: 0.01,
            valueFormat: "%.1f", suffix: "",
            toIOSValue: { CGFloat(($0 - 50.0) / 100.0) },
            fromIOSValue: { Float($0 * 100.0 + 50.0) }
        ),
        SliderParameterDefinition(
            id: "glareConvergence",
            displayName: "Convergence",
            category: .glare,
            minValue: 0, maxValue: 100, defaultValue: 50, step: 0.01,
            valueFormat: "%.0f", suffix: "%",
            toIOSValue: { CGFloat($0) / 100.0 },
            fromIOSValue: { Float($0) * 100.0 }
        ),
        SliderParameterDefinition(
            id: "glareAngle",
            displayName: "Light Angle",
            category: .glare,
            minValue: -180, maxValue: 180, defaultValue: -45, step: 0.01,
            valueFormat: "%.0f", suffix: "°",
            toIOSValue: { CGFloat($0) * .pi / 180.0 },
            fromIOSValue: { Float($0) * 180.0 / .pi }
        ),
        SliderParameterDefinition(
            id: "glareOppositeFactor",
            displayName: "Opposite",
            category: .glare,
            minValue: 0, maxValue: 100, defaultValue: 80, step: 0.01,
            valueFormat: "%.0f", suffix: "%",
            toIOSValue: { CGFloat($0) / 100.0 },
            fromIOSValue: { Float($0) * 100.0 }
        ),

        // MARK: - Tint Parameters
        SliderParameterDefinition(
            id: "tintR",
            displayName: "Red",
            category: .tint,
            minValue: 0, maxValue: 255, defaultValue: 0, step: 1,
            valueFormat: "%.0f", suffix: "",
            toIOSValue: { CGFloat($0) / 255.0 },
            fromIOSValue: { Float($0) * 255.0 }
        ),
        SliderParameterDefinition(
            id: "tintG",
            displayName: "Green",
            category: .tint,
            minValue: 0, maxValue: 255, defaultValue: 0, step: 1,
            valueFormat: "%.0f", suffix: "",
            toIOSValue: { CGFloat($0) / 255.0 },
            fromIOSValue: { Float($0) * 255.0 }
        ),
        SliderParameterDefinition(
            id: "tintB",
            displayName: "Blue",
            category: .tint,
            minValue: 0, maxValue: 255, defaultValue: 0, step: 1,
            valueFormat: "%.0f", suffix: "",
            toIOSValue: { CGFloat($0) / 255.0 },
            fromIOSValue: { Float($0) * 255.0 }
        ),
        SliderParameterDefinition(
            id: "tintA",
            displayName: "Alpha",
            category: .tint,
            minValue: 0, maxValue: 100, defaultValue: 0, step: 1,
            valueFormat: "%.0f", suffix: "%",
            toIOSValue: { CGFloat($0) / 100.0 },
            fromIOSValue: { Float($0) * 100.0 }
        )
    ]

    /// Returns parameters grouped by category
    static var parametersByCategory: [(category: ParameterCategory, parameters: [SliderParameterDefinition])] {
        ParameterCategory.allCases.compactMap { category in
            let params = allParameters.filter { $0.category == category }
            return params.isEmpty ? nil : (category, params)
        }
    }

    /// Find parameter by ID
    static func parameter(for id: String) -> SliderParameterDefinition? {
        allParameters.first { $0.id == id }
    }
}
