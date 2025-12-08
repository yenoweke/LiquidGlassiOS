#include <metal_stdlib>
using namespace metal;

// MARK: - Shared Types (must match ShaderTypes.swift)

struct BlurUniforms {
    float2 texelSize;
    int blurRadius;
    int padding;
};

struct CompositeUniforms {
    float2 viewSize;     // 8 bytes, aligned to 8
    float cornerRadius;  // 4 bytes
    float opacity;       // 4 bytes
};   // Total: 16 bytes

struct RefractionUniforms {
    float2 viewSize;      // 8 bytes
    float cornerRadius;   // 4 bytes
    float opacity;        // 4 bytes
    float refThickness;   // 4 bytes
    float refFactor;      // 4 bytes
    float fresnelRange;   // 4 bytes
    float fresnelFactor;  // 4 bytes
    float fresnelHardness;// 4 bytes
    // Glare parameters
    float glareRange;     // 4 bytes
    float glareFactor;    // 4 bytes
    float glareHardness;  // 4 bytes
    float glareConvergence; // 4 bytes
    float glareAngle;     // 4 bytes
    float glareOppositeFactor; // 4 bytes
    // Dispersion and tint
    float refDispersion;  // 4 bytes
    float padding;        // 4 bytes (alignment)
    float2 morphScale;    // 8 bytes - morph scale for stretch effect
    float4 tint;          // 16 bytes
};   // Total: 88 bytes

// Constants
constant float PI = 3.14159265359;

// Chromatic dispersion coefficients (different refraction indices for R/G/B)
constant float N_R = 1.0 - 0.08;   // Red refracts less
constant float N_G = 1.0;          // Green is baseline
constant float N_B = 1.0 + 0.08;    // Blue refracts more

// Convert 2D vector to angle (0 to 2*PI)
float vec2ToAngle(float2 v) {
    float angle = atan2(v.y, v.x);
    if (angle < 0.0) angle += 2.0 * PI;
    return angle;
}

struct Vertex {
    float2 position;
    float2 texCoord;
};

struct VertexOut {
    float4 position [[position]];
    float2 texCoord;
};

// MARK: - Vertex Shader

vertex VertexOut vertexPassthrough(
    uint vertexID [[vertex_id]],
    constant Vertex* vertices [[buffer(0)]]
) {
    VertexOut out;
    out.position = float4(vertices[vertexID].position, 0.0, 1.0);
    out.texCoord = vertices[vertexID].texCoord;
    return out;
}

// MARK: - Horizontal Gaussian Blur

fragment half4 gaussianBlurHorizontal(
    VertexOut in [[stage_in]],
    texture2d<half, access::sample> srcTexture [[texture(0)]],
    constant BlurUniforms& uniforms [[buffer(0)]],
    constant float* weights [[buffer(1)]]
) {
    constexpr sampler textureSampler(
        mag_filter::linear,
        min_filter::linear,
        address::clamp_to_edge
    );

    // Center sample
    half4 color = srcTexture.sample(textureSampler, in.texCoord) * half(weights[0]);

    // Symmetric samples left and right
    for (int i = 1; i <= uniforms.blurRadius; ++i) {
        half w = half(weights[i]);
        float offsetX = float(i) * uniforms.texelSize.x;

        color += srcTexture.sample(textureSampler, in.texCoord + float2(offsetX, 0.0)) * w;
        color += srcTexture.sample(textureSampler, in.texCoord - float2(offsetX, 0.0)) * w;
    }

    return color;
}

// MARK: - Vertical Gaussian Blur

fragment half4 gaussianBlurVertical(
    VertexOut in [[stage_in]],
    texture2d<half, access::sample> srcTexture [[texture(0)]],
    constant BlurUniforms& uniforms [[buffer(0)]],
    constant float* weights [[buffer(1)]]
) {
    constexpr sampler textureSampler(
        mag_filter::linear,
        min_filter::linear,
        address::clamp_to_edge
    );

    // Center sample
    half4 color = srcTexture.sample(textureSampler, in.texCoord) * half(weights[0]);

    // Symmetric samples up and down
    for (int i = 1; i <= uniforms.blurRadius; ++i) {
        half w = half(weights[i]);
        float offsetY = float(i) * uniforms.texelSize.y;

        color += srcTexture.sample(textureSampler, in.texCoord + float2(0.0, offsetY)) * w;
        color += srcTexture.sample(textureSampler, in.texCoord - float2(0.0, offsetY)) * w;
    }

    return color;
}

// MARK: - Composite Pass (Final Output with Corner Radius)

// Signed distance function for rounded rectangle
float roundedRectSDF(float2 position, float2 halfSize, float radius) {
    float2 q = abs(position) - halfSize + radius;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

fragment half4 compositeFragment(
    VertexOut in [[stage_in]],
    texture2d<half, access::sample> blurredTexture [[texture(0)]],
    constant CompositeUniforms& uniforms [[buffer(0)]]
) {
    constexpr sampler textureSampler(
        mag_filter::linear,
        min_filter::linear,
        address::clamp_to_edge
    );

    half4 color = blurredTexture.sample(textureSampler, in.texCoord);

    // Apply corner radius mask using SDF
    if (uniforms.cornerRadius > 0.0) {
        // Convert UV to pixel coordinates centered at view center
        float2 pixelPos = in.texCoord * uniforms.viewSize;
        float2 center = uniforms.viewSize * 0.5;
        float2 centered = pixelPos - center;

        // Calculate SDF for rounded rectangle
        float2 halfSize = center;
        float dist = roundedRectSDF(centered, halfSize, uniforms.cornerRadius);

        // Smooth edge with 1px antialiasing
        float alpha = 1.0 - smoothstep(-1.0, 1.0, dist);
        color.a *= half(alpha);
    }

    // Apply overall opacity
    color.a *= half(uniforms.opacity);

    return color;
}

// MARK: - Refraction Effect

// Sample texture with chromatic dispersion (different UV offsets for R/G/B)
half4 sampleWithDispersion(
    texture2d<half, access::sample> tex,
    sampler s,
    float2 baseUV,
    float2 offset,
    float dispersionFactor
) {
    // Each channel gets a different offset based on its refraction index
    // N_R - 1.0 = -0.02, so red offset is multiplied by (1.0 + 0.02 * factor) - MORE offset
    // N_G - 1.0 = 0.0, so green offset stays the same
    // N_B - 1.0 = +0.02, so blue offset is multiplied by (1.0 - 0.02 * factor) - LESS offset
    half4 pixel = half4(1.0h);
    pixel.r = tex.sample(s, baseUV + offset * (1.0 - (N_R - 1.0) * dispersionFactor)).r;
    pixel.g = tex.sample(s, baseUV + offset * (1.0 - (N_G - 1.0) * dispersionFactor)).g;
    pixel.b = tex.sample(s, baseUV + offset * (1.0 - (N_B - 1.0) * dispersionFactor)).b;
    return pixel;
}

// Calculate normal from SDF gradient using finite differences
float2 getNormalFromSDF(float2 pixelPos, float2 halfSize, float radius) {
    float eps = 1.0;  // 1 pixel epsilon
    float2 grad = float2(
        roundedRectSDF(pixelPos + float2(eps, 0.0), halfSize, radius) -
        roundedRectSDF(pixelPos - float2(eps, 0.0), halfSize, radius),
        roundedRectSDF(pixelPos + float2(0.0, eps), halfSize, radius) -
        roundedRectSDF(pixelPos - float2(0.0, eps), halfSize, radius)
    ) / (2.0 * eps);
    // Scale factor from GLSL: 1.414213562 * 1000.0
    return grad * 1414.21356;
}

fragment half4 refractionCompositeFragment(
    VertexOut in [[stage_in]],
    texture2d<half, access::sample> blurredTexture [[texture(0)]],
    constant RefractionUniforms& uniforms [[buffer(0)]]
) {
    constexpr sampler textureSampler(
        mag_filter::linear,
        min_filter::linear,
        address::clamp_to_edge
    );

    // Convert UV to centered pixel coordinates (in physical pixels)
    float2 pixelPos = in.texCoord * uniforms.viewSize - uniforms.viewSize * 0.5;
    float2 halfSize = uniforms.viewSize * 0.5;

    // Apply morph scale - divide pixelPos to "stretch" the shape visually
    // When morphScale > 1, coordinates are compressed, making the shape appear larger
    float2 scaledPixelPos = pixelPos / uniforms.morphScale;

    // Calculate SDF (negative = inside shape, in pixels)
    // Use scaledPixelPos so the shape visually stretches with morphScale
    float dist = roundedRectSDF(scaledPixelPos, halfSize, uniforms.cornerRadius);

    half4 color;

    if (dist < 0.0) {
        // Inside shape - apply refraction
        float2 normal = getNormalFromSDF(scaledPixelPos, halfSize, uniforms.cornerRadius);
        float nDist = -dist;  // positive distance inside (in pixels)

        // Snell's law approximation for edge factor
        // refThickness is already in pixels (scaled by contentsScale in Swift)
        float x_R_ratio = clamp(1.0 - nDist / uniforms.refThickness, 0.0, 1.0);
        float thetaI = asin(x_R_ratio * x_R_ratio);
        float sinThetaT = sin(thetaI) / uniforms.refFactor;
        float thetaT = asin(clamp(sinThetaT, -1.0, 1.0));
        float edgeFactor = -tan(thetaT - thetaI);

        // Force zero inside threshold
        if (nDist >= uniforms.refThickness) {
            edgeFactor = 0.0;
        }

        // Calculate Fresnel factor (based on distance from edge)
        // dist is negative inside shape
        // Formula from GLSL: pow(1.0 + (merged * resolution1x.y / 1500.0) * pow(500.0 / fresnelRange, 2.0) + fresnelHardness, 5.0)
        float fresnelRangeScale = pow(500.0 / uniforms.fresnelRange, 2.0);
        float fresnelBase = 1.0 + (dist * uniforms.viewSize.y / 1500.0) * fresnelRangeScale + uniforms.fresnelHardness;
        float fresnel = clamp(pow(fresnelBase, 5.0), 0.0, 1.0);

        // Calculate Glare geometric factor (similar to fresnel but with glare parameters)
        float glareRangeScale = pow(500.0 / uniforms.glareRange, 2.0);
        float glareGeoBase = 1.0 + (dist * uniforms.viewSize.y / 1500.0) * glareRangeScale + uniforms.glareHardness;
        float glareGeoFactor = clamp(pow(glareGeoBase, 5.0), 0.0, 1.0);

        // Get tint color from uniforms
        half4 tintColor = half4(uniforms.tint);

        if (edgeFactor > 0.0) {
            // Apply UV displacement based on normal and edge factor
            // Convert normal (which is in gradient space) to UV offset
            // Normalize by viewSize.y to get consistent scale, then apply 0.05 factor
            float2 uvOffset = -normal * edgeFactor * 0.05 / uniforms.viewSize.y;

            // Sample with chromatic dispersion (different offsets for R/G/B)
            color = sampleWithDispersion(
                blurredTexture,
                textureSampler,
                in.texCoord,
                uvOffset,
                uniforms.refDispersion
            );

            // Apply tint color (before fresnel/glare, as in GLSL STEP 9)
            color = mix(color, half4(tintColor.rgb, 1.0h), tintColor.a * 0.8h);

            // Apply Fresnel highlight - mix with white
            color = mix(color, half4(1.0), half(fresnel * uniforms.fresnelFactor * 0.7));

            // Calculate Glare angle factor
            // Based on normal direction and light angle
            float2 normalizedNormal = normalize(normal);
            float glareAngle = (vec2ToAngle(normalizedNormal) - PI / 4.0 + uniforms.glareAngle) * 2.0;

            // Determine if on far side (opposite to light direction)
            int glareFarside = 0;
            if ((glareAngle > PI * (2.0 - 0.5) && glareAngle < PI * (4.0 - 0.5)) ||
                glareAngle < PI * (0.0 - 0.5)) {
                glareFarside = 1;
            }

            // Calculate angle factor with opposite side attenuation
            // GLSL original: (glareFarside == 1 ? 0.8 : 1.2) * u_glareFactor
            // We use glareOppositeFactor to make it configurable (default 0.8/1.2 ≈ 0.667)
            float glareAngleFactor = (0.5 + sin(glareAngle) * 0.5) *
                (glareFarside == 1 ? 1.2 * uniforms.glareOppositeFactor : 1.2) *
                uniforms.glareFactor;
            glareAngleFactor = clamp(pow(glareAngleFactor, 0.3 + uniforms.glareConvergence * 1.5), 0.0, 1.0);

            // Apply glare - mix with white based on combined geo and angle factors
            color = mix(color, half4(1.0), half(glareAngleFactor * glareGeoFactor));
        } else {
            color = blurredTexture.sample(textureSampler, in.texCoord);

            // Apply tint color (even without refraction displacement)
            color = mix(color, half4(tintColor.rgb, 1.0h), tintColor.a * 0.8h);

            // Apply Fresnel highlight even without refraction displacement
            color = mix(color, half4(1.0), half(fresnel * uniforms.fresnelFactor * 0.7));
        }
    } else {
        // Outside shape
        color = blurredTexture.sample(textureSampler, in.texCoord);
    }

    // Apply corner radius mask using SDF
    if (uniforms.cornerRadius > 0.0) {
        float alpha = 1.0 - smoothstep(-1.0, 1.0, dist);
        color.a *= half(alpha);
    }

    // Apply overall opacity
    color.a *= half(uniforms.opacity);

    return color;
}
