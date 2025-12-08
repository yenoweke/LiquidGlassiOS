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
    float padding;        // 4 bytes
};   // Total: 40 bytes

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

    // Calculate SDF (negative = inside shape, in pixels)
    float dist = roundedRectSDF(pixelPos, halfSize, uniforms.cornerRadius);

    half4 color;

    if (dist < 0.0) {
        // Inside shape - apply refraction
        float2 normal = getNormalFromSDF(pixelPos, halfSize, uniforms.cornerRadius);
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

        if (edgeFactor > 0.0) {
            // Apply UV displacement based on normal and edge factor
            // Convert normal (which is in gradient space) to UV offset
            // Normalize by viewSize.y to get consistent scale, then apply 0.05 factor
            float2 uvOffset = normal * edgeFactor * 0.05 / uniforms.viewSize.y;
            float2 refractedUV = in.texCoord - uvOffset;
            color = blurredTexture.sample(textureSampler, refractedUV);

            // Apply Fresnel highlight - mix with white
            color = mix(color, half4(1.0), half(fresnel * uniforms.fresnelFactor * 0.7));
        } else {
            color = blurredTexture.sample(textureSampler, in.texCoord);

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
