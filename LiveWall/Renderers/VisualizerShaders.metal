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

// MARK: - Math, Noise & Dither Helpers

float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float hash31(float3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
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
    float2x2 rot = float2x2(0.80, -0.60, 0.60, 0.80);
    for (int i = 0; i < 4; i++) {
        value += amplitude * noise(p);
        p = rot * p * 2.02 + float2(1.7, 9.2);
        amplitude *= 0.5;
    }
    return value;
}

float bayer4(int2 p) {
    int x = p.x & 3;
    int y = p.y & 3;
    const int m[16] = {
         0,  8,  2, 10,
        12,  4, 14,  6,
         3, 11,  1,  9,
        15,  7, 13,  5
    };
    return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

float bayer8(int2 p) {
    int x = p.x & 7;
    int y = p.y & 7;
    return (4.0 * bayer4(int2(x >> 1, y >> 1)) * 16.0 + bayer4(int2(x & 1, y & 1)) * 16.0) / 64.0;
}

float3 jewelPalette(float t) {
    // Ported from wave-screens.ts OWN hues (aqua, rose, gold, periwinkle, peach, purple, sky)
    const float3 hues[7] = {
        float3(128.0, 216.0, 238.0) / 255.0,
        float3(234.0, 102.0, 160.0) / 255.0,
        float3(255.0, 200.0,  24.0) / 255.0,
        float3(156.0, 160.0, 255.0) / 255.0,
        float3(255.0, 176.0, 124.0) / 255.0,
        float3(178.0,  44.0, 228.0) / 255.0,
        float3(126.0, 194.0, 255.0) / 255.0
    };
    float f = fract(t) * 7.0;
    int i0 = int(floor(f)) % 7;
    int i1 = (i0 + 1) % 7;
    return mix(hues[i0], hues[i1], smoothstep(0.0, 1.0, fract(f)));
}

float3 cosinePalette(float t, float3 a, float3 b, float3 c, float3 d) {
    return a + b * cos(6.2831853 * (c * t + d));
}

bool isDarkBackground(constant VisualizerUniforms &u) {
    return dot(u.backgroundColor.rgb, float3(0.299, 0.587, 0.114)) < 0.5;
}

float sampleArray(constant float *arr, uint count, float t) {
    if (count == 0u) return 0.0;
    float idx = clamp(t, 0.0, 1.0) * float(count - 1u);
    uint i0 = uint(floor(idx));
    uint i1 = min(i0 + 1u, count - 1u);
    return mix(arr[i0], arr[i1], fract(idx));
}

// Crisp rounded LED square cell mask inside [0, 1]^2
float ledCellMask(float2 f, float gap, float corner) {
    float2 q = abs(f - 0.5) - (0.5 - gap - corner);
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
    return 1.0 - smoothstep(-0.04, 0.05, d);
}

// Adds a subtle white-hot core when energy peaks (PixelUI "hot" look)
float3 applyHeat(float3 baseColor, float hot, bool dark) {
    float h = clamp(hot, 0.0, 1.0);
    if (dark) {
        return mix(baseColor, float3(1.0, 0.99, 0.97), h * 0.72);
    }
    return baseColor * (1.0 - h * 0.15);
}

float sdRoundedBox(float2 p, float2 b, float r) {
    float2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// MARK: - Ambient Backdrop

float3 renderBackdrop(float2 uv, constant VisualizerUniforms &u) {
    float aspect = u.resolution.x / max(u.resolution.y, 1.0);
    float2 p = (uv - 0.5) * float2(aspect, 1.0) * 2.0;
    bool dark = isDarkBackground(u);

    float t = u.time * 0.06;
    float n = fbm(p * 1.15 + float2(t, -t * 0.65));
    float vignette = clamp(1.0 - dot(p, p) * (dark ? 0.28 : 0.08), 0.0, 1.0);

    float3 bg = dark ? mix(float3(0.03, 0.032, 0.048), u.backgroundColor.rgb, 0.7) : u.backgroundColor.rgb;
    float3 tint = mix(u.primaryColor.rgb, u.secondaryColor.rgb, n);
    float strength = dark ? (0.14 + u.averageLevel * 0.08) : (0.12 + u.averageLevel * 0.06);

    float3 color = dark ? (bg + tint * strength * vignette) : mix(bg, tint, strength * vignette);

    // Subtle micro-dither to eliminate banding
    color += (bayer8(int2(uv * u.resolution)) - 0.5) / 255.0;
    return color;
}

// MARK: - Mode 0: Fluid Waveform (Modern Silk + PixelVoiceNote LED Matrix)

float4 renderFluidWaveform(
    float2 uv,
    constant VisualizerUniforms &u,
    constant float *waveform,
    uint waveformCount
) {
    float3 color = renderBackdrop(uv, u);
    bool dark = isDarkBackground(u);
    float aspect = u.resolution.x / max(u.resolution.y, 1.0);
    float glow = 0.45 + u.glowIntensity * 0.9;

    // 1. Atmospheric silk ribbons underneath (bass + mid harmonic waves)
    float midY = 0.5;
    float r1 = sin(uv.x * 7.5 + u.time * 1.3 + u.bassLevel * 3.0) * (0.045 + u.bassLevel * 0.085)
             + sin(uv.x * 15.0 - u.time * 0.9) * 0.018 * (0.5 + u.midLevel);
    float r2 = sin(uv.x * 5.2 - u.time * 1.05 + 1.4) * (0.035 + u.midLevel * 0.075)
             + cos(uv.x * 11.0 + u.time * 1.6) * 0.015 * (0.5 + u.trebleLevel);
    float d1 = abs(uv.y - midY - r1);
    float d2 = abs(uv.y - midY - r2);
    float3 ribbonCol1 = mix(u.primaryColor.rgb, u.accentColor.rgb, uv.x);
    float3 ribbonCol2 = mix(u.secondaryColor.rgb, jewelPalette(uv.x * 0.6 + u.time * 0.05), 0.45);

    if (dark) {
        color += ribbonCol1 * exp(-d1 * 24.0) * 0.42 * glow;
        color += ribbonCol2 * exp(-d2 * 30.0) * 0.30 * glow;
        color += float3(1.0) * exp(-d1 * 110.0) * (0.14 + u.bassLevel * 0.25) * u.glowIntensity;
    } else {
        color = mix(color, ribbonCol1, exp(-d1 * 22.0) * 0.38);
        color = mix(color, ribbonCol2, exp(-d2 * 28.0) * 0.28);
    }

    // 2. Crisp PixelVoiceNote-inspired symmetric LED columns
    float cols = 96.0;
    float rows = round(cols / max(aspect, 0.5));
    float2 gridPos = float2(uv.x * cols, (uv.y - 0.5) * rows);
    float colIdx = floor(gridPos.x);
    float2 cellF = fract(float2(gridPos.x, gridPos.y + 0.5));

    // Only light every other column (classic PixelVoiceNote rhythm)
    bool isBarCol = (int(colIdx) & 1) == 0;
    float colT = (colIdx + 0.5) / cols;
    float env = smoothstep(0.0, 0.12, colT) * smoothstep(1.0, 0.88, colT);

    float wRaw = sampleArray(waveform, waveformCount, colT);
    float synthetic = abs(sin(colT * 11.0 + u.time * 2.1) * cos(colT * 5.3 - u.time * 1.4));
    float amp = clamp((abs(wRaw) * 1.8 + synthetic * (0.12 + u.averageLevel * 0.28)) * env, 0.0, 1.0);
    float halfH = max(0.0, floor(amp * rows * 0.28));
    float rowDist = abs(floor(gridPos.y + 0.5));

    float mask = ledCellMask(cellF, 0.13, 0.16);
    float3 barHue = mix(jewelPalette(colT * 0.45 + 0.52 + u.time * 0.04), u.accentColor.rgb, 0.35);

    if (isBarCol && env > 0.01) {
        if (rowDist <= halfH) {
            float normDist = halfH > 0.0 ? (rowDist / max(halfH, 1.0)) : 0.0;
            bool isPeak = (rowDist >= halfH - 0.5 && halfH >= 2.0);
            float hot = isPeak ? (0.45 + amp * 0.55) : (0.12 * (1.0 - normDist));
            float level = isPeak ? 1.0 : mix(0.95, 0.55, normDist * 0.65);
            float3 ledCol = applyHeat(barHue, hot, dark);
            if (dark) {
                color = mix(color, ledCol * level, mask * 0.92);
            } else {
                color = mix(color, ledCol * 0.85, mask * level * 0.88);
            }
        } else if (rowDist <= halfH + 2.5 && halfH >= 1.0 && dark) {
            // Subtle dim pixel bleed above & below peak
            color += barHue * mask * (0.06 + u.glowIntensity * 0.06) * amp;
        } else if (rowDist == 0.0) {
            // Quiet center baseline pixel dot
            float baseAlpha = dark ? 0.14 : 0.16;
            color = mix(color, dark ? float3(1.0) : float3(0.08), mask * baseAlpha);
        }
    }

    // Soft bloom halo around the LED waveform peaks
    if (dark) {
        float halo = exp(-abs(uv.y - 0.5) * (9.5 - u.averageLevel * 3.0)) * env * (0.12 + amp * 0.35);
        color += barHue * halo * u.glowIntensity * 0.45;
    }

    return float4(clamp(color, 0.0, 1.0), 1.0);
}

// MARK: - Mode 1: Circular Bars (Polar LED Pixel Halo + Hot Tips)

float4 renderCircularBars(
    float2 uv,
    constant VisualizerUniforms &u,
    constant float *levels,
    uint levelCount
) {
    float3 color = renderBackdrop(uv, u);
    bool dark = isDarkBackground(u);

    float aspect = u.resolution.x / max(u.resolution.y, 1.0);
    float2 p = (uv - 0.5) * float2(aspect, 1.0) * 2.0;

    float radius = length(p);
    float angle = atan2(p.y, p.x);
    float normAngle = fract((angle + M_PI_F) / (2.0 * M_PI_F));

    // Mirror spectrum smoothly left-to-right for balanced symmetry
    float mirrorAngle = abs(normAngle * 2.0 - 1.0);
    float barCount = 72.0;
    float barPos = normAngle * barCount;
    float barIdx = floor(barPos);
    float barLocal = fract(barPos);

    float sampleT = abs((barIdx / barCount) * 2.0 - 1.0);
    float rawLevel = sampleArray(levels, levelCount, sampleT * 0.85);
    float breath = 0.05 + 0.04 * sin(u.time * 1.6 + barIdx * 0.3);
    float level = clamp(rawLevel * 1.15 + breath * u.averageLevel, 0.04, 1.0);

    float innerR = 0.28 + u.bassLevel * 0.06;
    float cellStep = 0.022;
    float maxCells = 24.0;
    float litCells = floor(max(1.0, level * maxCells));
    float rFromInner = (radius - innerR) / cellStep;
    float cellIdx = floor(rFromInner);
    float cellLocalR = fract(rFromInner);

    float angMask = ledCellMask(float2(barLocal, cellLocalR), 0.14, 0.18);
    float3 ringHue = mix(jewelPalette(mirrorAngle * 0.55 + u.time * 0.04 + 0.45), u.primaryColor.rgb, 0.38);

    if (cellIdx >= 0.0 && cellIdx < maxCells) {
        if (cellIdx < litCells) {
            float progress = cellIdx / max(litCells, 1.0);
            bool isTip = (cellIdx >= litCells - 1.0);
            float hot = isTip ? (0.55 + level * 0.45) : (progress * 0.22);
            float3 col = applyHeat(mix(ringHue, u.accentColor.rgb, progress * 0.4), hot, dark);
            float alpha = isTip ? 1.0 : mix(0.45, 0.96, progress);
            if (dark) {
                color = mix(color, col * (0.9 + u.glowIntensity * 0.35), angMask * alpha);
            } else {
                color = mix(color, col * 0.85, angMask * alpha);
            }
        } else {
            // Unlit LED track cell (PixelThinkingLights style faint grid)
            float faint = dark ? 0.045 : 0.055;
            color = mix(color, dark ? float3(1.0) : float3(0.08), angMask * faint * (1.0 - cellIdx / maxCells));
        }
    }

    // Inner pulsing core ring (segmented pixel dots)
    float coreRingDist = abs(radius - (innerR - 0.045));
    float coreGlow = exp(-coreRingDist * 65.0) * (0.45 + u.bassLevel * 0.85);
    float coreDot = smoothstep(0.35, 0.1, abs(fract(normAngle * 36.0) - 0.5)) * smoothstep(0.015, 0.004, coreRingDist);
    float3 coreCol = applyHeat(mix(u.secondaryColor.rgb, u.accentColor.rgb, u.midLevel), u.bassLevel * 0.7, dark);
    if (dark) {
        color += coreCol * (coreGlow * 0.55 * u.glowIntensity + coreDot * 0.85);
        // Subtle radial ambient bloom
        float radialBloom = exp(-pow(abs(radius - (innerR + 0.18)), 2.0) * 14.0) * (0.1 + u.averageLevel * 0.25);
        color += ringHue * radialBloom * u.glowIntensity * 0.55;
        // Soft center aura
        color += mix(u.primaryColor.rgb, float3(1.0), 0.25) * exp(-radius * radius * 28.0) * (0.12 + u.bassLevel * 0.32) * u.glowIntensity;
    } else {
        color = mix(color, coreCol * 0.8, coreDot * 0.75 + coreGlow * 0.25);
    }

    return float4(clamp(color, 0.0, 1.0), 1.0);
}

// MARK: - Mode 2: Particle Field (Dithered Lattice + Crisp Stardust Motes)

float4 renderParticleFieldBackdrop(float2 uv, constant VisualizerUniforms &u) {
    float3 color = renderBackdrop(uv, u);
    bool dark = isDarkBackground(u);
    float aspect = u.resolution.x / max(u.resolution.y, 1.0);

    // Subtle Bayer-dithered ambient pixel grid inspired by PixelGenerate
    float gridScale = 64.0;
    float2 g = float2(uv.x * gridScale, uv.y * gridScale / max(aspect, 0.5));
    int2 cell = int2(floor(g));
    float2 f = fract(g);
    float m = ledCellMask(f, 0.22, 0.15);

    float2 p = (uv - 0.5) * float2(aspect, 1.0) * 2.0;
    float pulse = 0.5 + 0.5 * sin(length(p) * 3.8 - u.time * 1.1 - u.bassLevel * 2.0);
    float dither = bayer8(cell);
    float show = step(dither, pulse * (0.18 + u.averageLevel * 0.25));
    float fade = clamp(1.0 - dot(p, p) * 0.22, 0.0, 1.0);

    float3 latticeCol = mix(u.primaryColor.rgb, u.accentColor.rgb, pulse);
    if (dark) {
        color += latticeCol * m * show * fade * (0.09 + u.glowIntensity * 0.06);
    } else {
        color = mix(color, latticeCol * 0.8, m * show * fade * 0.12);
    }

    return float4(clamp(color, 0.0, 1.0), 1.0);
}

struct ParticleVertex {
    float4 position [[position]];
    float2 offset;
    float3 color;
    float hot;
};

vertex ParticleVertex particleVertex(uint vertexID [[vertex_id]], uint instance [[instance_id]],
                                     constant VisualizerUniforms &u [[buffer(0)]],
                                     constant Particle *particles [[buffer(1)]]) {
    Particle part = particles[instance];
    float2 corner = float2(vertexID & 1, vertexID >> 1) * 2.0 - 1.0;

    // Delicate stardust motes with crisp pixel cores (no blown-out overlap)
    float scale = (0.75 + 0.45 * u.particleDensity) * (u.resolution.y / 900.0);
    float radius = clamp(part.size * (0.65 + part.energy * 0.95) * scale * 1.15, 1.2, 6.2);
    float2 offset = corner * 2.2;
    float2 uv = part.position + offset * radius / max(u.resolution, float2(1.0));

    // Only twinkle a fraction brightly to create depth & starry spacing
    float twinkle = 0.55 + 0.45 * sin(u.time * 2.4 + part.phase * 7.0);
    float sparsity = step(0.42 - 0.25 * u.particleDensity, hash21(float2(float(instance), 3.1)));
    float hueShift = fract(part.phase * 0.35 + u.time * 0.02);
    float3 pCol = mix(jewelPalette(hueShift), mix(u.primaryColor.rgb, u.accentColor.rgb, part.energy), 0.45);
    float hot = smoothstep(0.62, 0.98, part.energy);
    float3 finalCol = mix(pCol, float3(1.0, 0.98, 0.95), hot * 0.55);
    float brightness = sparsity * twinkle * (0.12 + part.energy * 0.62) * (0.45 + u.glowIntensity * 0.55);

    return {
        float4(uv * float2(2.0, -2.0) + float2(-1.0, 1.0), 0.0, 1.0),
        offset,
        finalCol * brightness,
        hot
    };
}

fragment float4 particleFragment(ParticleVertex in [[stage_in]]) {
    float2 a = abs(in.offset);
    float core = 1.0 - smoothstep(0.18, 0.42, max(a.x, a.y));
    float halo = exp(-dot(in.offset, in.offset) * 2.6) * 0.32;
    return float4(in.color * (core + halo), 0.0);
}

// MARK: - Mode 3: Glowing Orbs (PixelThinkingLights LED Matrix Orbs)

float4 renderGlowingOrbs(float2 uv, constant VisualizerUniforms &u) {
    float3 color = renderBackdrop(uv, u);
    bool dark = isDarkBackground(u);
    float aspect = u.resolution.x / max(u.resolution.y, 1.0);

    // Fine pixel LED lattice
    float cols = 88.0;
    float rows = round(cols / max(aspect, 0.5));
    float2 g = float2(uv.x * cols, uv.y * rows);
    int2 cell = int2(floor(g));
    float2 cellF = fract(g);
    float2 cellUV = (float2(cell) + 0.5) / float2(cols, rows);
    float2 p = (cellUV - 0.5) * float2(aspect, 1.0) * 2.0;

    float field = 0.0;
    float3 accColor = float3(0.0);
    float weightSum = 0.0001;

    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float phase = u.time * (0.28 + fi * 0.055) + fi * 1.68;
        float2 center = float2(
            sin(phase * 0.92 + fi * 0.4) * (0.92 + u.bassLevel * 0.18),
            cos(phase * 0.74 + fi * 0.9) * (0.44 + u.midLevel * 0.14)
        );
        float r = 0.26 + u.trebleLevel * 0.08 + u.bassLevel * 0.08 + 0.045 * sin(fi + u.time);
        float d = length(p - center);
        float energy = exp(-d * d / (r * r * 0.58));
        float3 orbHue = mix(jewelPalette(fi / 6.0 + u.time * 0.03), mix(u.primaryColor.rgb, u.secondaryColor.rgb, fi / 5.0), 0.35);
        field += energy;
        accColor += orbHue * energy;
        weightSum += energy;
    }

    float3 orbColor = accColor / weightSum;
    float intensity = clamp(field * (0.86 + u.averageLevel * 0.48), 0.0, 1.55);
    float dither = bayer8(cell);
    float lit = smoothstep(dither * 0.55 - 0.1, dither * 0.55 + 0.25, intensity);
    float cellMask = ledCellMask(cellF, 0.13, 0.18);

    // Hot white core where orbs overlap
    float hot = smoothstep(0.75, 1.35, intensity) * u.glowIntensity;
    float3 cellCol = applyHeat(orbColor, hot, dark);

    // Smooth ambient glow behind the LED cells
    float smoothBloom = clamp(field * 0.36, 0.0, 1.0);
    if (dark) {
        color += orbColor * smoothBloom * u.glowIntensity * 0.38;
        // Faint unlit LED matrix background
        float baseGrid = 0.038 * (1.0 - clamp(dot(p, p) * 0.25, 0.0, 0.8));
        color += float3(1.0) * cellMask * baseGrid;
        // Lit LED orbs
        color = mix(color, cellCol * (0.75 + u.glowIntensity * 0.55), cellMask * lit * clamp(intensity, 0.0, 1.0));
    } else {
        color = mix(color, orbColor, smoothBloom * 0.22);
        color = mix(color, cellCol * 0.85, cellMask * lit * clamp(intensity * 0.9, 0.0, 1.0));
    }

    return float4(clamp(color, 0.0, 1.0), 1.0);
}

// MARK: - Mode 4: Flowing Gradients (Domain-Warped Liquid + Ordered Dither)

float4 renderFlowingGradients(float2 uv, constant VisualizerUniforms &u) {
    bool dark = isDarkBackground(u);
    float aspect = u.resolution.x / max(u.resolution.y, 1.0);
    float2 p = (uv - 0.5) * float2(aspect, 1.0) * 2.0;

    float t = u.time * 0.11 + u.bassLevel * 0.35;
    float2 q = float2(
        fbm(p * 1.15 + float2(t, t * 0.4)),
        fbm(p * 1.15 + float2(5.2 - t * 0.5, 1.3 + t * 0.3))
    );
    float2 r = float2(
        fbm(p * 1.3 + 1.8 * q + float2(1.7 + t * 0.35, 9.2)),
        fbm(p * 1.3 + 1.8 * q + float2(8.3, 2.8 - t * 0.3))
    );
    float f = fbm(p * 1.1 + 1.6 * r + u.averageLevel * 0.25);

    // Rich modern gradient ramp tuned separately for light & dark themes
    float3 c0, c1, c2, c3;
    if (dark) {
        c0 = float3(0.03, 0.035, 0.09);
        c1 = mix(u.primaryColor.rgb, float3(0.22, 0.56, 1.0), 0.35);
        c2 = mix(u.secondaryColor.rgb, float3(0.72, 0.24, 0.96), 0.40);
        c3 = mix(u.accentColor.rgb, jewelPalette(f * 1.15 + t * 0.28), 0.62);
    } else {
        c0 = float3(0.95, 0.94, 0.99);
        c1 = mix(u.primaryColor.rgb, float3(0.40, 0.62, 0.99), 0.55);
        c2 = mix(u.secondaryColor.rgb, float3(0.76, 0.46, 0.96), 0.55);
        c3 = mix(u.accentColor.rgb, float3(1.0, 0.66, 0.40), 0.55);
    }

    float3 color = mix(c0, c1, smoothstep(0.18, 0.56, f));
    color = mix(color, c2, smoothstep(0.28, 0.74, length(q)));
    color = mix(color, c3, smoothstep(0.40, 0.86, r.x) * (0.68 + u.glowIntensity * 0.32));

    // Crisp subtle contour shimmer + ordered Bayer pixel dithering (PixelDitherWaves vibe)
    float cellPx = max(2.0, round(u.resolution.y / 220.0));
    int2 dCell = int2(floor(uv * u.resolution / cellPx));
    float dither = bayer8(dCell);
    float levels = dark ? 14.0 : 16.0;
    float3 dithered = floor(color * levels + dither) / levels;
    color = mix(color, dithered, dark ? 0.58 : 0.44);

    // Subtle shimmering highlights along fluid contours
    float ridge1 = 1.0 - smoothstep(0.0, 0.032, abs(f - 0.50));
    float ridge2 = 1.0 - smoothstep(0.0, 0.025, abs(r.y - 0.58));
    float ridge = clamp(ridge1 + ridge2 * 0.65, 0.0, 1.0);
    color += (dark ? float3(1.0, 0.97, 1.0) : float3(1.0, 0.98, 1.0)) * ridge * (0.09 + u.trebleLevel * 0.12) * (0.5 + 0.5 * u.glowIntensity);

    float vignette = clamp(1.0 - dot(p, p) * (dark ? 0.22 : 0.06), 0.0, 1.0);
    color = dark ? (color * (0.28 + 0.72 * vignette)) : mix(float3(0.95, 0.94, 0.98), color, 0.72 + 0.28 * vignette);

    return float4(clamp(color, 0.0, 1.0), 1.0);
}

// MARK: - Mode 5: Dither Waves (Direct Port of PixelDitherWaves + generate-drawing.ts)

float4 renderDitherWaves(float2 uv, constant VisualizerUniforms &u, constant float *levels, uint levelCount) {
    bool dark = isDarkBackground(u);
    float aspect = u.resolution.x / max(u.resolution.y, 1.0);

    // Crisp LED pixel lattice
    float cols = 92.0;
    float rows = round(cols / max(aspect, 0.5));
    float2 g = float2(uv.x * cols, uv.y * rows);
    int2 cell = int2(floor(g));
    float2 cellF = fract(g);
    float2 cellUV = (float2(cell) + 0.5) / float2(cols, rows);
    float2 p = (cellUV - 0.5) * float2(aspect, 1.0) * 2.0;

    float3 color = dark ? float3(0.032, 0.032, 0.042) : float3(0.965, 0.965, 0.975);

    // Subtle drifting wave center responding gently to audio
    float2 origin = float2(sin(u.time * 0.22) * 0.14, cos(u.time * 0.19) * 0.09);
    float2 rel = p - origin;
    float r = length(rel);
    float a = atan2(rel.y, rel.x);

    // Jewel palette tokens from generate-drawing.ts
    const float3 colLead = float3(255.0, 178.0, 92.0) / 255.0;
    const float3 colTrail = float3(150.0, 112.0, 255.0) / 255.0;
    const float3 colCore = float3(110.0, 240.0, 232.0) / 255.0;
    const float3 colPale = float3(242.0, 246.0, 255.0) / 255.0;

    // Three overlapping concentric dithered wave fronts
    float bestTotal = 0.0;
    float3 chosenRGB = float3(0.0);
    float bestCore = 0.0;

    for (int w = 0; w < 3; w++) {
        float wf = float(w);
        float cycle = fract(u.time * (0.18 + u.averageLevel * 0.05) + wf / 3.0);
        float front = cycle * 1.95;
        float lifeFade = sin(cycle * M_PI_F);
        float sway = (0.05 + u.bassLevel * 0.05) * (
            0.6 * sin(2.0 * a + u.time * 1.15 + wf * 2.1) +
            0.4 * sin(3.0 * a - u.time * 1.45 + 1.9)
        );
        float d = r - front + sway;

        float band = 0.0;
        if (d < 0.22) {
            if (d >= 0.0) {
                band = smoothstep(0.0, 1.0, 1.0 - d / 0.22);
            } else {
                float lobe = 0.5 + 0.5 * sin(2.0 * a + u.time * 1.3 + wf) * cos(a - u.time * 0.7 + 1.1);
                float trailLen = 0.36 + 0.24 * lobe + u.bassLevel * 0.14;
                band = pow(clamp(1.0 - (-d) / trailLen, 0.0, 1.0), 2.1);
            }
            band *= (0.55 + u.glowIntensity * 0.65) * (0.45 + 0.55 * lifeFade);
        }

        if (band > bestTotal) {
            bestTotal = band;
            float pickSide = hash31(float3(float2(cell), 12.0 + wf));
            float pickCore = hash31(float3(float2(cell), 13.0 + wf));
            float hueT = 0.15 - (a / (2.0 * M_PI_F) + u.time * 0.11 + wf * 0.28) + d * 0.32;
            float3 rgb = jewelPalette(hueT);

            float leadG = exp(-pow((d - 0.07) / 0.11, 2.0));
            float trailG = exp(-pow((d + 0.18) / 0.16, 2.0));
            if (pickSide < 0.24 * leadG) rgb = colLead;
            else if (pickSide > 1.0 - 0.24 * trailG) rgb = colTrail;

            float coreG = exp(-pow((d + 0.015) / 0.055, 2.0));
            if (pickCore < 0.55 * coreG) rgb = colCore;
            bestCore = max(bestCore, coreG * lifeFade);
            chosenRGB = rgb;
        }
    }

    // Audio-reactive perimeter rim light (generate-drawing.ts rounded-card rim glow)
    float edgeDist = -sdRoundedBox(p, float2(aspect, 1.0) - float2(0.02), 0.08);
    float rimWidth = 0.06 + u.bassLevel * 0.06;
    float rim = exp(-pow(max(edgeDist, 0.0) / max(rimWidth, 0.01), 2.0)) * (0.35 + u.averageLevel * 0.55);
    float rimLine = (edgeDist > 0.0 && edgeDist < 0.024) ? (0.45 + u.midLevel * 0.45) : 0.0;

    float rimHueT = 0.5 - (a / (2.0 * M_PI_F) + u.time * 0.18);
    float3 rimRGB = jewelPalette(rimHueT);
    float total = 1.0 - (1.0 - clamp(bestTotal, 0.0, 1.0)) * (1.0 - clamp(rim, 0.0, 1.0)) * (1.0 - rimLine);

    float pickShade = 0.78 + 0.22 * hash21(float2(cell) + 7.1);
    float3 litRGB = (rim > bestTotal) ? rimRGB : chosenRGB;
    if (rimLine > 0.2 && hash21(float2(cell) + 3.9) < 0.55) litRGB = colPale;

    // Ordered Bayer 8x8 dithering for iconic pixel-wave aesthetic
    float bayer = bayer8(cell);
    float level = step(bayer, total);
    float cellMask = ledCellMask(cellF, 0.14, 0.16);

    // Subtle soft glow under the crisp dithered pixels
    if (dark) {
        color += litRGB * total * u.glowIntensity * 0.16;
        // Faint unlit grid dots
        color += float3(1.0) * cellMask * 0.028;
        // Crisp lit dithered pixel
        float3 finalCell = applyHeat(litRGB * pickShade, bestCore * 0.45 * u.glowIntensity, true);
        color = mix(color, finalCell, cellMask * level * (0.85 + 0.15 * u.glowIntensity));
    } else {
        color = mix(color, litRGB * 0.88, cellMask * level * 0.82);
    }

    return float4(clamp(color, 0.0, 1.0), 1.0);
}

// MARK: - Mode 6: Pixel Spectrum (Port of PixelBars.tsx + PixelVisitors.tsx)

float4 renderPixelSpectrum(
    float2 uv,
    constant VisualizerUniforms &u,
    constant float *levels,
    uint levelCount
) {
    float3 color = renderBackdrop(uv, u);
    bool dark = isDarkBackground(u);

    // Column layout inspired by PixelBars (wide crisp columns with clean gaps)
    float totalCols = 48.0;
    float barRows = 30.0;
    float padX = 0.06;
    float padY = 0.12;
    float innerW = 1.0 - padX * 2.0;
    float innerH = 1.0 - padY * 2.0;

    float2 area = float2((uv.x - padX) / innerW, (1.0 - uv.y - padY) / innerH);
    bool inside = (area.x >= 0.0 && area.x <= 1.0 && area.y >= 0.0 && area.y <= 1.0);

    if (inside) {
        float colF = area.x * totalCols;
        float colIdx = floor(colF);
        float colLocal = fract(colF);

        float rowF = area.y * barRows;
        float rowIdx = floor(rowF);
        float rowLocal = fract(rowF);

        // Horizontal subtle grid lines (every 6 rows, PixelVisitors style)
        float gridLine = (fmod(rowIdx, 6.0) == 0.0 && rowLocal < 0.12) ? 1.0 : 0.0;
        if (dark) {
            color += float3(1.0) * gridLine * 0.04;
        } else {
            color = mix(color, float3(0.08), gridLine * 0.06);
        }

        // Stacked pixel cells (3 segments tall per bar color band, crisp horizontal gap)
        float colT = (colIdx + 0.5) / totalCols;
        float raw = sampleArray(levels, levelCount, colT * 0.9);
        float motion = 0.06 * sin(u.time * 2.2 + colIdx * 0.5) * u.averageLevel;
        float val = clamp(raw * 1.1 + motion, 0.03, 1.0);

        float litRows = max(1.0, floor(val * barRows));
        float cellMask = ledCellMask(float2(colLocal, rowLocal), 0.12, 0.14);

        // 3 stacked color bands like PixelBars (primary / secondary / accent)
        float bandT = rowIdx / barRows;
        float3 colColor;
        if (bandT < 0.48) {
            colColor = mix(u.primaryColor.rgb, float3(0.36, 0.62, 1.0), 0.35); // Blue/primary
        } else if (bandT < 0.76) {
            colColor = mix(u.secondaryColor.rgb, float3(0.62, 0.44, 1.0), 0.35); // Violet/secondary
        } else {
            colColor = mix(u.accentColor.rgb, float3(1.0, 0.74, 0.24), 0.70); // Warm golden amber peak
        }

        // Floor-to-top brightness fade + top 4-pixel white-hot glow (GLOW = [0.9, 0.55, 0.3, 0.12])
        if (rowIdx < litRows) {
            float belowPeak = litRows - 1.0 - rowIdx;
            float topGlow = (belowPeak < 1.0) ? 0.90 :
                            (belowPeak < 2.0) ? 0.55 :
                            (belowPeak < 3.0) ? 0.30 :
                            (belowPeak < 4.0) ? 0.12 : 0.0;
            float heightFade = mix(0.32, 1.0, rowIdx / max(litRows - 1.0, 1.0));
            float hot = topGlow * (0.4 + 0.6 * u.glowIntensity) * (0.5 + 0.5 * val);
            float3 finalCol = applyHeat(colColor, hot, dark);
            if (dark) {
                color = mix(color, finalCol * (heightFade + topGlow * 0.25), cellMask * 0.95);
            } else {
                color = mix(color, finalCol * 0.88, cellMask * heightFade * 0.92);
            }
        } else {
            // Very faint unlit column slot
            float faint = dark ? 0.025 : 0.032;
            color = mix(color, dark ? float3(1.0) : float3(0.08), cellMask * faint);
        }

        // Subtle glowing bloom right at the column peak
        if (dark) {
            float peakY = litRows / barRows;
            float dPeak = abs(area.y - peakY);
            float bloom = exp(-dPeak * 18.0) * val * u.glowIntensity * 0.22;
            color += mix(colColor, float3(1.0), 0.35) * bloom * (0.4 + 0.6 * smoothstep(0.0, 0.2, colLocal) * smoothstep(1.0, 0.8, colLocal));
        }
    }

    // Minimal baseline rule along floor
    float floorLine = smoothstep(0.004, 0.0, abs(1.0 - uv.y - padY)) * step(padX, uv.x) * step(uv.x, 1.0 - padX);
    color = mix(color, dark ? float3(1.0) : float3(0.08), floorLine * 0.18);

    return float4(clamp(color, 0.0, 1.0), 1.0);
}

// MARK: - Fragment Shader Dispatch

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
            return renderParticleFieldBackdrop(uv, uniforms);
        case 3:
            return renderGlowingOrbs(uv, uniforms);
        case 4:
            return renderFlowingGradients(uv, uniforms);
        case 5:
            return renderDitherWaves(uv, uniforms, levels, levelCount);
        case 6:
            return renderPixelSpectrum(uv, uniforms, levels, levelCount);
        default:
            return float4(renderBackdrop(uv, uniforms), 1.0);
    }
}

// MARK: - Vertex Shader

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
