import UIKit

/// Defines a slider parameter with its range, conversion, and display properties
struct SliderParameterDefinition {
    let id: String
    let displayName: String
    let category: ParameterCategory

    let minValue: Float
    let maxValue: Float
    let defaultValue: Float
    let step: Float

    let valueFormat: String
    let suffix: String

    /// Converts web/slider value to iOS internal value
    let toIOSValue: (Float) -> CGFloat

    /// Converts iOS internal value to web/slider value
    let fromIOSValue: (CGFloat) -> Float
}

enum ParameterCategory: String, CaseIterable {
    case blur = "Blur"
    case refraction = "Refraction"
    case fresnel = "Fresnel"
    case glare = "Glare"
    case tint = "Tint"
}
