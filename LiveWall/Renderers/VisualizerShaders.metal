#include <metal_stdlib>
using namespace metal;

// MARK: - Shared Types

struct VisualizerUniforms {
    float time;
    float deltaTime;
    float averageLevel;
    float bassLevel;
    float midLevel;
    float trebleLevel;
    float glowIntensity;
    float particleDensity;
    int mode;
    float2 resolution;
    float4 primaryColor;
    float4 secondaryColor;
    float4 accentColor;
    float4 backgroundColor;
};

struct Particle {
    float2 position;
    float2 velocity;
    float size;
    float energy;
    float phase;
};

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

// MARK: - Utility Functions

float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float a = hash21(i);
    float b = hash21(i + float2(1.0, 0.0));
    float c = hash21(i + float2(0.0, 1.0));
    float d = hash21(i + float2(1.0, 1.0));
    float2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(float2 p) {
    float value = 0.0;
    float amplitude = 0.5;
    for (int i = 0; i < 5; i++) {
        value += amplitude * noise(p);
        p *= 2.0;
        amplitude *= 0.5;
    }
    return value;
}

float3 palette(float t, float3 a, float3 b, float3 c, float3 d) {
    return a + b * cos(6.28318 * (c * t + d));
}

// MARK: - Background

float4 renderBackground(float2 uv, constant VisualizerUniforms &u) {
    float2 p = uv * 2.0 - 1.0;
    p.x *= u.resolution.x / u.resolution.y;

    float t = u.time * 0.08;
    float n = fbm(p * 1.5 + float2(t, -t * 0.7));
    float vignette = 1.0 - dot(p, p) * 0.35;

    float3 bg = u.backgroundColor.rgb;
    float3 tint = mix(u.primaryColor.rgb, u.secondaryColor.rgb, n) * 0.25;
    float3 color = bg + tint * vignette;

    return float4(color, 1.0);
}

// MARK: - Mode: Fluid Waveform

float4 renderFluidWaveform(
    float2 uv,
    constant VisualizerUniforms &u,
    constant float *waveform,
    uint waveformCount
) {
    float4 bg = renderBackground(uv, u);
    float3 color = bg.rgb;

    for (uint i = 0; i < waveformCount; i += 4) {
        float t = float(i) / float(waveformCount);
        float sample = waveform[i];
        float y = 0.15 * sin(u.time * 1.5 + t * 12.0) * sample;

        float dist = abs((uv.x - (t * 0.85 + 0.075)) * 2.0) + abs(uv.y - 0.5 - y);
        float glow = exp(-dist * 18.0) * sample * u.glowIntensity;
        float3 lineColor = mix(u.primaryColor.rgb, u.accentColor.rgb, t);
        color += lineColor * glow * 1.2;
    }

    // Secondary flowing ribbon
    float ribbon = sin(uv.x * 8.0 + u.time * 2.0 + u.bassLevel * 6.0) * 0.04 * u.bassLevel;
    float ribbonDist = abs(uv.y - 0.5 - ribbon);
    color += u.secondaryColor.rgb * exp(-ribbonDist * 30.0) * 0.6 * u.glowIntensity;

    return float4(color, 1.0);
}

// MARK: - Mode: Circular Bars

float4 renderCircularBars(
    float2 uv,
    constant VisualizerUniforms &u,
    constant float *levels,
    uint levelCount
) {
    float4 bg = renderBackground(uv, u);
    float3 color = bg.rgb;

    float2 p = uv * 2.0 - 1.0;
    p.x *= u.resolution.x / u.resolution.y;

    float angle = atan2(p.y, p.x);
    float radius = length(p);
    float normalizedAngle = (angle + M_PI_F) / (2.0 * M_PI_F);

    uint barIndex = uint(normalizedAngle * float(levelCount)) % levelCount;
    float level = levels[barIndex];

    float innerRadius = 0.18 + u.bassLevel * 0.05;
    float barHeight = 0.08 + level * 0.35;
    float outerRadius = innerRadius + barHeight;

    float localAngle = fract(normalizedAngle * float(levelCount));
    float edge = smoothstep(0.0, 0.15, localAngle) * smoothstep(1.0, 0.85, localAngle);

    float ring = smoothstep(outerRadius, outerRadius - 0.01, radius)
               * smoothstep(innerRadius, innerRadius + 0.01, radius);
    ring *= edge;

    float3 barColor = mix(u.primaryColor.rgb, u.accentColor.rgb, level);
    color += barColor * ring * (0.8 + u.glowIntensity * 0.5);

    // Center orb
    float orb = exp(-radius * radius * 12.0) * (0.4 + u.averageLevel);
    color += mix(u.secondaryColor.rgb, u.primaryColor.rgb, u.midLevel) * orb * u.glowIntensity;

    return float4(color, 1.0);
}

// MARK: - Mode: Particle Field

struct ParticleVertex {
    float4 position [[position]];
    float2 offset;
    float3 color;
};

// Limit each Gaussian to three radii, where its contribution falls below 0.013%.
vertex ParticleVertex particleVertex(uint vertexID [[vertex_id]], uint instance [[instance_id]],
                                     constant VisualizerUniforms &u [[buffer(0)]],
                                     constant Particle *particles [[buffer(1)]]) {
    Particle part = particles[instance];
    float2 corner = float2(vertexID & 1, vertexID >> 1) * 2.0 - 1.0;
    float radius = part.size * (1.0 + part.energy * 2.0) * u.particleDensity * 20.0;
    float2 offset = corner * 3.0;
    float2 uv = part.position + offset * radius / u.resolution;
    float3 color = mix(u.accentColor.rgb, u.primaryColor.rgb, part.energy);
    return {float4(uv * float2(2, -2) + float2(-1, 1), 0, 1), offset,
            color * part.energy * u.glowIntensity};
}

fragment float4 particleFragment(ParticleVertex in [[stage_in]]) {
    return float4(in.color * exp(-dot(in.offset, in.offset)), 0);
}

// MARK: - Mode: Glowing Orbs

float4 renderGlowingOrbs(float2 uv, constant VisualizerUniforms &u) {
    float4 bg = renderBackground(uv, u);
    float3 color = bg.rgb;

    float2 p = uv * 2.0 - 1.0;
    p.x *= u.resolution.x / u.resolution.y;

    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float phase = u.time * (0.3 + fi * 0.05) + fi * 1.7;
        float2 center = float2(
            sin(phase) * (0.35 + u.bassLevel * 0.15),
            cos(phase * 0.8) * (0.25 + u.midLevel * 0.1)
        );
        float radius = 0.08 + u.trebleLevel * 0.04 + fi * 0.01;
        float dist = length(p - center);
        float orb = exp(-dist * dist / (radius * radius * 0.5));
        float3 orbColor = mix(u.primaryColor.rgb, u.secondaryColor.rgb, fi / 5.0);
        color += orbColor * orb * (0.5 + u.glowIntensity * 0.6) * (0.6 + u.averageLevel);
    }

    return float4(color, 1.0);
}

// MARK: - Mode: Flowing Gradients

float4 renderFlowingGradients(float2 uv, constant VisualizerUniforms &u) {
    float2 p = uv * 2.0 - 1.0;
    p.x *= u.resolution.x / u.resolution.y;

    float t = u.time * 0.12 + u.bassLevel * 2.0;
    float n1 = fbm(p * 2.0 + float2(t, t * 0.5));
    float n2 = fbm(p * 3.0 - float2(t * 0.7, t * 0.3));

    float3 a = u.backgroundColor.rgb;
    float3 b = u.primaryColor.rgb * 0.5;
    float3 c = u.secondaryColor.rgb;
    float3 d = u.accentColor.rgb * 0.3;

    float3 color = palette(n1 + n2 * 0.5 + u.averageLevel * 0.3, a, b, c, d);
    float vignette = 1.0 - dot(p, p) * 0.25;
    color *= vignette;

    return float4(color, 1.0);
}

// MARK: - Fragment Shader

fragment float4 visualizerFragment(
    VertexOut in [[stage_in]],
    constant VisualizerUniforms &uniforms [[buffer(0)]],
    constant float *waveform [[buffer(1)]],
    constant float *levels [[buffer(2)]],
    constant uint &waveformCount [[buffer(3)]],
    constant uint &levelCount [[buffer(4)]]
) {
    float2 uv = in.uv;

    switch (uniforms.mode) {
        case 0:
            return renderFluidWaveform(uv, uniforms, waveform, waveformCount);
        case 1:
            return renderCircularBars(uv, uniforms, levels, levelCount);
        case 2:
            return renderBackground(uv, uniforms);
        case 3:
            return renderGlowingOrbs(uv, uniforms);
        case 4:
            return renderFlowingGradients(uv, uniforms);
        default:
            return renderBackground(uv, uniforms);
    }
}

// MARK: - Vertex Shader

/// Full-screen triangle generated from vertex_id (no vertex buffer needed).
vertex VertexOut visualizerVertex(uint vertexID [[vertex_id]]) {
    float2 positions[3] = {
        float2(-1.0, -1.0),
        float2( 3.0, -1.0),
        float2(-1.0,  3.0)
    };
    float2 uvs[3] = {
        float2(0.0, 1.0),
        float2(2.0, 1.0),
        float2(0.0, -1.0)
    };

    VertexOut out;
    out.position = float4(positions[vertexID], 0.0, 1.0);
    out.uv = uvs[vertexID];
    return out;
}
