// Sumi Horizon: misty ink-wash peaks, soft celestial disc, and calm water.
// Follows the active Hongye day (warm paper + sumi ink) or night (obsidian +
// moonlit slate) palette from Ghostty. Turns pure black when the terminal
// background is cleared to #000000 by `screensaver blank`.

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float noise1(float x) {
    float i = floor(x);
    float f = fract(x);
    float u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    return mix(hash11(i), hash11(i + 1.0), u);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 rot = mat2(0.80, 0.60, -0.60, 0.80);
    for (int i = 0; i < 4; i++) {
        v += a * noise2(p);
        p = rot * p * 2.04 + vec2(17.1, 31.7);
        a *= 0.5;
    }
    return v;
}

// Sculptural shan-shui mountain silhouette: combines broad sweeping peaks with
// organic ridged crags, avoiding repetitive horizontal bands.
float peakProfile(float x, float sharpness) {
    float v = 0.0;
    float a = 0.54;
    float f = 1.0;
    for (int i = 0; i < 6; i++) {
        float n = noise1(x * f + float(i) * 23.17);
        float ridged = 1.0 - abs(n * 2.0 - 1.0);
        ridged = pow(ridged, 1.45);
        v += a * mix(n, ridged, sharpness);
        f *= 2.08;
        a *= 0.48;
    }
    return v;
}

// Each layer has its own compositional role:
// 0: towering distant alpine range on the left, dipping under the disc
// 1: sweeping mid-far peaks framing both left and far-right
// 2: rolling central-left & right shoulders
// 3: intimate near-left promontory with an open misty channel to the right
// 4: low foreground ink headland hugging the left and far-right edges
float mountainHeight(float sx, float t, int idx) {
    float fi = float(idx);
    float speed = 0.0018 + fi * 0.0011;
    float drift = t * speed;

    if (idx == 0) {
        float r = peakProfile(sx * 1.55 + 5.8 + drift, 0.70);
        float leftMassif = exp(-pow((sx + 0.50) / 0.46, 2.0));
        float leftShoulder = exp(-pow((sx + 0.88) / 0.34, 2.0));
        float rightPeak = exp(-pow((sx - 0.88) / 0.40, 2.0));
        float valley = exp(-pow((sx - 0.24) / 0.46, 2.0));
        return 0.29 + (0.24 * leftMassif + 0.13 * leftShoulder + 0.14 * rightPeak - 0.07 * valley)
             + r * (0.19 + 0.19 * leftMassif);
    } else if (idx == 1) {
        float r = peakProfile(sx * 1.65 + 17.8 + drift, 0.60);
        float leftShoulder = exp(-pow((sx + 0.34) / 0.52, 2.0));
        float rightMassif = exp(-pow((sx - 0.68) / 0.46, 2.0));
        return 0.27 + (0.15 * leftShoulder + 0.17 * rightMassif)
             + r * (0.15 + 0.12 * max(leftShoulder, rightMassif));
    } else if (idx == 2) {
        float r = peakProfile(sx * 1.90 + 31.2 + drift, 0.52);
        float leftHill = exp(-pow((sx + 0.62) / 0.50, 2.0));
        float midKnoll = exp(-pow((sx + 0.04) / 0.36, 2.0));
        float rightEdge = exp(-pow((sx - 0.92) / 0.38, 2.0));
        return 0.25 + (0.15 * leftHill + 0.07 * midKnoll + 0.12 * rightEdge) + r * 0.13;
    } else if (idx == 3) {
        float r = peakProfile(sx * 2.25 + 49.6 + drift, 0.42);
        float prom = smoothstep(0.42, -0.55, sx);
        float farRightSpur = smoothstep(0.46, 1.05, sx) * 0.65;
        return 0.235 + (0.115 * prom + 0.075 * farRightSpur) + r * (0.085 * max(prom, farRightSpur) + 0.02);
    } else {
        float r = peakProfile(sx * 2.75 + 71.3 + drift, 0.36);
        float leftBank = smoothstep(0.02, -0.82, sx);
        float rightBank = smoothstep(0.44, 0.98, sx);
        return 0.225 + (0.070 * leftBank + 0.050 * rightBank) + r * 0.055 * max(leftBank, rightBank);
    }
}

vec3 renderScene(
    vec2 p,
    vec2 uv,
    float t,
    float isDay,
    float blurAmt,
    vec3 bg,
    vec3 fg,
    vec3 accent,
    vec3 pine,
    vec3 warm,
    vec3 crimson,
    vec3 blue,
    vec3 teal,
    vec3 mistTone,
    vec2 discPos
) {
    // 1. Atmospheric sky gradient.
    vec3 daySkyTop = mix(bg, mix(accent, blue, 0.5), 0.09);
    vec3 daySkyBot = mix(bg, mistTone, 0.72);
    vec3 nightSkyTop = mix(bg, vec3(0.032, 0.044, 0.064), 0.48);
    vec3 nightSkyBot = mix(bg, accent, 0.21);
    vec3 skyTop = mix(nightSkyTop, daySkyTop, isDay);
    vec3 skyBot = mix(nightSkyBot, daySkyBot, isDay);

    float skyGrad = pow(clamp((uv.y - 0.24) / 0.76, 0.0, 1.0), 0.68);
    vec3 col = mix(skyBot, skyTop, skyGrad);

    // Subtle warm horizon lift (dawn paper warmth / Beinecke candlelit mist).
    float horizBand = exp(-pow((uv.y - 0.30) / 0.20, 2.0));
    vec3 nightHoriz = mix(accent, warm, 0.45) * 0.16;
    vec3 dayHoriz = (mix(bg, warm, 0.10) - bg) * 0.65;
    col += mix(nightHoriz, dayHoriz, isDay) * horizBand;

    // 2. Calm sparse stars at night (upper sky, hidden in reflections).
    if (isDay < 0.99 && blurAmt < 0.25) {
        vec2 starGrid = floor(p * 118.0);
        vec2 starLocal = fract(p * 118.0) - 0.5;
        float rnd = hash21(starGrid);
        if (rnd > 0.980) {
            vec2 jitter = (vec2(hash21(starGrid + 7.1), hash21(starGrid + 19.3)) - 0.5) * 0.66;
            float d = length(starLocal - jitter);
            float twinkle = 0.68 + 0.32 * sin(t * (0.35 + rnd * 1.1) + rnd * 62.8);
            float size = mix(0.08, 0.14, fract(rnd * 97.3));
            float star = smoothstep(size, 0.015, d) * twinkle;
            float skyFade = smoothstep(0.40, 0.78, uv.y);
            vec3 starCol = mix(fg, blue, 0.24);
            col += starCol * star * 0.72 * skyFade * (1.0 - isDay);
        }
    }

    // Soft high drifting cloud veils across the upper sky.
    float highWarp = fbm2(vec2(p.x * 0.9 - t * 0.008, p.y * 2.2 + 4.0));
    float highMist = fbm2(vec2(p.x * 1.45 - t * 0.012 + highWarp * 0.6, p.y * 3.6 + 1.8));
    float highBand = smoothstep(0.32, 0.78, uv.y) * smoothstep(1.02, 0.58, uv.y);
    vec3 highMistCol = mix(mix(bg, accent, 0.26), mix(bg, vec3(1.0, 0.99, 0.97), 0.55), isDay);
    col = mix(col, highMistCol, smoothstep(0.42, 0.82, highMist) * highBand * mix(0.26, 0.42, isDay));

    // 3. Soft celestial disc (mist-veiled dawn sun in day / parchment moon at night).
    float dDisc = length(p - discPos);
    float discR = 0.068;
    float discEdge = 0.0045 + blurAmt * 0.012;
    float discMask = 1.0 - smoothstep(discR - discEdge, discR + discEdge, dDisc);

    float haloTight = exp(-dDisc * 7.5);
    float haloWide = exp(-dDisc * 2.3);

    // Day sun: delicate warm cinnabar-apricot wash (echoing Hongye crimson & ochre).
    vec3 daySunCol = mix(bg, mix(crimson, warm, 0.55), 0.34);
    vec3 nightMoonCol = mix(fg, warm, 0.14);
    vec3 discCol = mix(nightMoonCol, daySunCol, isDay);

    vec3 dayHalo = mix(daySunCol, vec3(1.0, 0.97, 0.93), 0.55) - col;
    vec3 nightHalo = mix(accent, warm, 0.38);
    col += mix(nightHalo, dayHalo, isDay) * (haloTight * mix(0.30, 0.38, isDay) + haloWide * mix(0.18, 0.14, isDay));

    float discTex = fbm2((p - discPos) * 26.0 + vec2(3.1, 1.7));
    vec3 shadedDisc = discCol * mix(0.92 + 0.08 * discTex, 0.96 + 0.04 * discTex, isDay);
    col = mix(col, shadedDisc, discMask * mix(0.94, 0.78, isDay));

    // Delicate mist ribbon drifting across the lower edge of the sun/moon.
    float frontWisp = fbm2(vec2(p.x * 2.2 - t * 0.016, p.y * 5.0 + 7.1));
    float wispBand = exp(-pow((p.y - (discPos.y - 0.025)) / 0.075, 2.0));
    float wispMask = smoothstep(0.46, 0.84, frontWisp) * wispBand;
    col = mix(col, mix(skyBot, bg, 0.30), wispMask * mix(0.30, 0.45, isDay));

    // 4. Five sculptural sumi-e mountain layers interleaved with rolling valley mist.
    for (int i = 0; i < 5; i++) {
        float fi = float(i);
        float depth = fi / 4.0;

        float h = mountainHeight(p.x, t, i);
        // Broad smooth slope sample (not fine high-freq noise) faded near the crest
        // so shading wraps diagonally over ridges without vertical column streaks.
        float hR = mountainHeight(p.x + 0.085, t, i);
        float hL = mountainHeight(p.x - 0.085, t, i);
        float slope = clamp((hR - hL) / 0.17, -1.2, 1.2);

        float edgeSoft = mix(0.0070, 0.0022, depth) + blurAmt * 0.016;
        float mask = 1.0 - smoothstep(h - edgeSoft, h + edgeSoft, uv.y);

        // Classic sumi-e ink wash: richer pigment along the crest, dissolving
        // organically into pale valley fog toward the mountain foot.
        float belowCrest = clamp((h - uv.y) / mix(0.22, 0.14, depth), 0.0, 1.0);
        float inkWash = mix(1.0, mix(0.10, 0.62, depth), pow(belowCrest, 0.72));

        // Confine directional slope light to the upper crest band to avoid vertical streaking.
        float crestBand = smoothstep(0.36, 0.0, belowCrest);
        float lightSide = smoothstep(-0.30, 0.75, slope) * crestBand;
        float brush = fbm2(vec2(p.x * (3.0 + fi * 0.85) + fi * 5.3 + belowCrest * 0.35, uv.y * 7.5));
        float crestDark = smoothstep(0.14, 0.0, belowCrest);

        // Day ink palette: soft misty blue-slate -> pine-ink -> rich sumi charcoal.
        vec3 dayFar = mix(bg, mix(accent, blue, 0.45), 0.25);
        vec3 dayMid = mix(bg, mix(accent, pine, 0.46), 0.56);
        vec3 dayNear = mix(bg, mix(fg, accent, 0.18), 0.86);
        vec3 dayRidge = depth < 0.5
            ? mix(dayFar, dayMid, depth * 2.0)
            : mix(dayMid, dayNear, (depth - 0.5) * 2.0);
        dayRidge = mix(dayRidge, mix(dayRidge, bg, 0.22), lightSide * 0.45);
        dayRidge = mix(dayRidge, mix(bg, fg, 0.90), crestDark * (0.08 + 0.16 * depth) * (1.0 - 0.4 * lightSide));
        dayRidge = mix(dayRidge, mix(bg, mistTone, 0.55), (1.0 - inkWash) * 0.84);
        dayRidge += (brush - 0.5) * 0.036 * (0.45 + 0.55 * depth);

        // Night ink palette: atmospheric moonlit depth with soft upper-crest moonlight.
        vec3 nightFar = mix(bg, mix(accent, blue, 0.35), 0.28);
        vec3 nightMid = mix(bg, mix(accent, teal, 0.40), 0.15);
        vec3 nightNear = mix(bg, vec3(0.025, 0.032, 0.042), 0.65);
        vec3 nightRidge = depth < 0.5
            ? mix(nightFar, nightMid, depth * 2.0)
            : mix(nightMid, nightNear, (depth - 0.5) * 2.0);
        float moonProx = exp(-pow((p.x - discPos.x) * 0.85, 2.0));
        nightRidge += mix(accent, warm, 0.25) * lightSide * (0.035 + 0.045 * moonProx) * (1.0 - 0.45 * depth);
        float graze = smoothstep(0.008, 0.0, max(0.0, h - uv.y)) * (0.25 + 0.75 * moonProx) * (0.45 + 0.55 * smoothstep(-0.3, 0.7, slope));
        nightRidge += mix(accent, fg, 0.35) * graze * mix(0.14, 0.06, depth);
        // Dissolve ridge base into luminous lunar valley mist.
        vec3 nightValley = mix(bg, accent, 0.23 + 0.08 * moonProx);
        nightRidge = mix(nightValley, nightRidge, inkWash);
        nightRidge += (brush - 0.5) * 0.016;

        vec3 ridgeCol = mix(nightRidge, dayRidge, isDay);
        col = mix(col, ridgeCol, mask);

        // Lush domain-warped valley mist drifting between the mountain layers.
        if (i < 4) {
            float mistSpeed = 0.009 + fi * 0.005;
            vec2 mp = vec2(p.x * (1.50 + fi * 0.28) - t * mistSpeed + fi * 4.7, uv.y * 6.0 + fi * 2.9);
            float warp = fbm2(mp * 0.65 + vec2(t * 0.005, 0.0));
            float mistNoise = fbm2(mp + vec2(warp * 1.15, warp * 0.45));

            float valleyY = mix(0.40, 0.27, depth);
            float valleyBand = exp(-pow((uv.y - valleyY) / mix(0.095, 0.055, depth), 2.0));
            float mistAlpha = smoothstep(0.30, 0.76, mistNoise) * valleyBand * mix(0.56, 0.38, depth);

            vec3 dayMist = mix(bg, mistTone, 0.35);
            vec3 nightMist = mix(bg, mix(accent, fg, 0.25), 0.28 + 0.12 * moonProx);
            col = mix(col, mix(nightMist, dayMist, isDay), mistAlpha * mix(0.84, 0.92, isDay));
        }
    }

    return col;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    // Blank cover mode: `screensaver blank` sets terminal background to #000000.
    vec3 term = texture(iChannel0, vec2(0.5)).rgb;
    if (max(term.r, max(term.g, term.b)) < 0.002) {
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }

    vec2 uv = fragCoord.xy / iResolution.xy;
    float aspect = iResolution.x / iResolution.y;
    vec2 p = vec2((uv.x - 0.5) * aspect, uv.y);

    // Derive palette from active Ghostty / Hongye theme.
    vec3 bg = iBackgroundColor;
    vec3 fg = iForegroundColor;
    vec3 accent = iCursorColor;
    vec3 crimson = iPalette[1];
    vec3 pine = iPalette[2];
    vec3 warm = iPalette[3];
    vec3 blue = iPalette[4];
    vec3 teal = iPalette[6];
    vec3 mistTone = iPalette[7];

    float bgLum = dot(bg, vec3(0.299, 0.587, 0.114));
    float isDay = smoothstep(0.35, 0.65, bgLum);

    float t = iTime;
    float horizon = 0.25;
    vec2 discPos = vec2(0.25 * aspect, 0.72 + 0.006 * sin(t * 0.05));

    vec3 col;
    if (uv.y >= horizon) {
        col = renderScene(p, uv, t, isDay, 0.0, bg, fg, accent, pine, warm, crimson, blue, teal, mistTone, discPos);
    } else {
        // Tranquil misty water below the horizon.
        float waterDepth = clamp((horizon - uv.y) / horizon, 0.0, 1.0);

        // Organic layered horizontal ripple distortion, calmer near the distant shore.
        float rN1 = noise2(vec2(p.x * 5.5 - t * 0.07, uv.y * 55.0));
        float rN2 = noise2(vec2(p.x * 11.0 + t * 0.05, uv.y * 110.0));
        float ripWave = sin(uv.y * 175.0 - t * 0.85 + rN1 * 5.0);
        float ripple = ((rN1 - 0.5) * 0.65 + (rN2 - 0.5) * 0.35 + ripWave * 0.25) * (0.004 + 0.022 * waterDepth);

        vec2 refUv = vec2(uv.x, horizon + (horizon - uv.y) * 1.16);
        vec2 refP = vec2(p.x + ripple, refUv.y);

        // Soften reflected silhouettes smoothly with water depth.
        vec3 refl = renderScene(refP, refUv, t, isDay, 0.35 + 0.65 * waterDepth, bg, fg, accent, pine, warm, crimson, blue, teal, mistTone, discPos);

        vec3 dayWater = mix(bg, mix(accent, mistTone, 0.65), 0.32);
        vec3 nightWater = mix(bg, accent, 0.11);
        vec3 waterTint = mix(nightWater, dayWater, isDay);
        col = mix(refl, waterTint, 0.36 + 0.38 * waterDepth);

        // Broken silk-like specular reflection beneath the sun/moon disc.
        float dx = abs(p.x - discPos.x + (rN1 - 0.5) * 0.03);
        float shimmerSpread = 0.028 + 0.078 * waterDepth;
        float shimmerBand = exp(-pow(dx / shimmerSpread, 2.0));
        float glintWave = smoothstep(0.35, 0.92, 0.5 + 0.5 * sin(uv.y * 210.0 - t * 1.1 + rN1 * 7.5))
                        * smoothstep(0.28, 0.85, rN2);
        vec3 shimmerCol = mix(mix(warm, fg, 0.42), mix(vec3(1.0, 0.97, 0.92), warm, 0.20), isDay);
        col += shimmerCol * shimmerBand * glintWave * (1.0 - 0.25 * waterDepth) * mix(0.34, 0.24, isDay);
    }

    // Soft organic shore mist dissolving the horizon seam naturally.
    float shoreNoise = fbm2(vec2(p.x * 2.1 - t * 0.013, uv.y * 10.0 + 3.0));
    float shoreMist = exp(-pow((uv.y - (horizon + 0.004)) / 0.056, 2.0));
    vec3 shoreCol = mix(mix(bg, accent, 0.22), mix(bg, mistTone, 0.42), isDay);
    col = mix(col, shoreCol, shoreMist * (0.55 + 0.45 * shoreNoise) * mix(0.74, 0.88, isDay));

    // Gentle tonal vignette for depth and calm focus.
    vec2 vuv = uv - 0.5;
    float vig = 1.0 - dot(vuv, vuv) * mix(0.40, 0.16, isDay);
    col *= clamp(vig, 0.0, 1.0);

    // Fine washi paper texture (day) / film dither (night) to prevent 8-bit banding.
    float grain = hash21(fragCoord.xy) - 0.5;
    float paperFiber = (noise2(fragCoord.xy * vec2(0.08, 0.52)) - 0.5) * 0.5
                     + (noise2(fragCoord.xy * vec2(0.42, 0.08)) - 0.5) * 0.5;
    col += grain * mix(0.011, 0.014, isDay) + paperFiber * 0.016 * isDay;

    // Gentle fade-in from the active theme background over the first 1.2 s.
    float fadeIn = smoothstep(0.0, 1.2, t);
    col = mix(bg, col, fadeIn);

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
