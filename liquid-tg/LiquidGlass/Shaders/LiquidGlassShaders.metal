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
