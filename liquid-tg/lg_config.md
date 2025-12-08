# LiquidGlass Configuration

## Overview

`LiquidGlassConfiguration` controls the appearance of the liquid glass blur effect with refraction and Fresnel highlights.

---

## Blur Parameters

| Parameter | Type | Default | Range | Description |
|-----------|------|---------|-------|-------------|
| `blurRadius` | CGFloat | 20 | 0-200 | Radius of Gaussian blur in points. Higher values create stronger blur but may impact performance. |
| `sigma` | CGFloat? | nil | 0+ | Gaussian sigma controlling blur falloff. If nil, defaults to `blurRadius / 3`. |
| `cornerRadius` | CGFloat | 16 | 0+ | Corner radius for rounded corners in points. |
| `opacity` | CGFloat | 1.0 | 0.0-1.0 | Overall opacity of the blur effect. |
| `capturePadding` | CGFloat? | nil | 0+ | Padding around view for blur sampling. If nil, calculated as `blurRadius * 1.5`. |
| `quality` | QualityLevel? | nil | .low/.medium/.high/.ultra | Rendering quality. If nil, auto-detected based on device. |

---

## Refraction Parameters

Controls the lens-like distortion effect at the edges of the glass shape.

| Parameter | Type | Default | Range | Description |
|-----------|------|---------|-------|-------------|
| `refThickness` | CGFloat | 20 | 10-100 | Width of the refraction zone from edge in points. Higher = wider refraction band. |
| `refFactor` | CGFloat | 1.5 | 1.0-2.0 | Refraction index (similar to real glass ~1.5). Higher = stronger light bending. |

### How Refraction Works
- Near the edges, the background is displaced based on the surface normal
- Creates a magnifying glass / lens effect
- `refThickness` controls how far into the shape the effect extends
- `refFactor` controls the intensity of the displacement

---

## Fresnel Parameters

Controls the white highlight effect at the edges (simulates light reflection at acute angles).

| Parameter | Type | Default | Range | Description |
|-----------|------|---------|-------|-------------|
| `fresnelRange` | CGFloat | 500 | 100-1000 | Distance from edge where Fresnel appears in points. Smaller = narrower band. |
| `fresnelFactor` | CGFloat | 1.0 | 0.0-2.0 | Intensity of white highlight. Higher = brighter edges. |
| `fresnelHardness` | CGFloat | 0.0 | -0.5-0.5 | Shifts the Fresnel curve. Negative = effect extends further from edge. |

### How Fresnel Works
- Creates white highlights at the edges of the glass shape
- Based on the distance from the edge (SDF value)
- More pronounced at acute viewing angles (edges/corners)
- Mixed with the refracted color: `mix(color, white, fresnel)`

---

## Quality Levels

| Level | Max Blur Radius | Render Scale | Target Devices |
|-------|-----------------|--------------|----------------|
| `.low` | 16 | 0.5x | iPhone 6s/7 |
| `.medium` | 32 | 0.75x | iPhone 8/X |
| `.high` | 64 | 1.0x | iPhone 11+ |
| `.ultra` | 100 | 1.0x | iPhone 12 Pro+ |

---

## Preset Configurations

```swift
// Light blur (subtle)
LiquidGlassConfiguration.light
// blurRadius: 10, opacity: 0.9

// Regular blur (balanced)
LiquidGlassConfiguration.regular
// blurRadius: 25, opacity: 1.0

// Prominent blur (strong)
LiquidGlassConfiguration.prominent
// blurRadius: 50, opacity: 1.0

// Custom
LiquidGlassConfiguration.custom(blurRadius: 30, cornerRadius: 24)
```

---

## Example Usage

```swift
var config = LiquidGlassConfiguration()

// Blur settings
config.blurRadius = 25
config.cornerRadius = 20
config.opacity = 1.0

// Refraction (lens effect)
config.refThickness = 30      // Wider refraction zone
config.refFactor = 1.5        // Glass-like refraction

// Fresnel (edge highlights)
config.fresnelRange = 400     // Narrower fresnel band
config.fresnelFactor = 1.2    // Brighter highlights
config.fresnelHardness = -0.1 // Slightly softer transition

liquidGlassView.configuration = config
```

---

## Visual Guide

```
┌─────────────────────────────────┐
│    Fresnel (white highlight)    │  ← fresnelRange, fresnelFactor
│  ┌───────────────────────────┐  │
│  │   Refraction zone         │  │  ← refThickness, refFactor
│  │  ┌─────────────────────┐  │  │
│  │  │                     │  │  │
│  │  │   Blurred center    │  │  │  ← blurRadius, sigma
│  │  │                     │  │  │
│  │  └─────────────────────┘  │  │
│  └───────────────────────────┘  │
└─────────────────────────────────┘
         ↑ cornerRadius
```
