// Flowing Silk / Sumi Currents: 3D twisting translucent ribbons, flowing wash
// currents, and drifting motes. Follows the active Hongye day (warm paper +
// sumi/teal/pine/ochre ink) or night (obsidian + luminous slate/teal/amber
// silk) palette from Ghostty. Turns pure black when cleared to #000000 by
// `screensaver blank`.

float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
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
        p = rot * p * 2.02 + vec2(13.7, 29.3);
        a *= 0.5;
    }
    return v;
}

vec3 ribbonPalette(int i, float isDay, vec3 fg, vec3 accent, vec3 crimson, vec3 pine, vec3 warm, vec3 blue, vec3 teal) {
    int k = i - (i / 6) * 6;
    if (k == 0) return mix(accent, accent, isDay);
    if (k == 1) return mix(teal, pine, isDay);
    if (k == 2) return mix(blue, blue, isDay);
    if (k == 3) return mix(warm, mix(warm, crimson, 0.42), isDay);
    if (k == 4) return mix(pine, teal, isDay);
    return mix(mix(fg, accent, 0.5), mix(fg, accent, 0.35), isDay);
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
    vec2 p = (uv - 0.5) * vec2(aspect, 1.0);

    // Active Hongye palette from Ghostty.
    vec3 bg = iBackgroundColor;
    vec3 fg = iForegroundColor;
    vec3 accent = iCursorColor;
    vec3 crimson = iPalette[1];
    vec3 pine = iPalette[2];
    vec3 warm = iPalette[3];
    vec3 blue = iPalette[4];
    vec3 teal = iPalette[6];
    vec3 softTone = iPalette[7];

    float bgLum = dot(bg, vec3(0.299, 0.587, 0.114));
    float isDay = smoothstep(0.35, 0.65, bgLum);

    float t = iTime;

    // Gentle diagonal flow frame so ribbons sweep gracefully across the screen.
    float ang = -0.22 + 0.06 * sin(t * 0.14);
    float ca = cos(ang), sa = sin(ang);
    vec2 q = mat2(ca, -sa, sa, ca) * p;

    // 1. Living domain-warped ambient current (clearly moving fluid backdrop).
    vec2 fp = q * 1.35 + vec2(-t * 0.11, t * 0.04);
    float w1 = fbm2(fp);
    float w2 = fbm2(fp + vec2(w1 * 1.4 - t * 0.08, -w1 * 0.9 + t * 0.06));
    float flow = smoothstep(0.24, 0.82, w2);

    vec3 nightBase = mix(bg, mix(accent, blue, 0.5), flow * 0.16);
    nightBase += mix(teal, warm, smoothstep(0.3, 0.8, w1)) * pow(flow, 2.2) * 0.10;
    vec3 dayBase = mix(bg, softTone, 0.35 + 0.35 * flow);
    dayBase = mix(dayBase, mix(bg, accent, 0.10), pow(flow, 1.8) * 0.55);
    vec3 col = mix(nightBase, dayBase, isDay);

    // 2. Ten 3D twisting silk ribbons continuously sweeping and folding across the screen.
    // Each ribbon has two wave edges (yA, yB) that cross over each other as it twists
    // in 3D, with physical optical density (brighter/denser at tight twists, gossamer wide).
    for (int i = 0; i < 10; i++) {
        float fi = float(i);
        float phase = fi * 1.13;
        float speed = 0.50 + 0.08 * sin(fi * 2.1);

        // Sweeping centerline with travelling waves + gentle vertical breath.
        float wave1 = sin(q.x * (1.35 + 0.16 * fi) - t * speed + phase);
        float wave2 = sin(q.x * (2.35 - 0.11 * fi) + t * (speed * 0.72) + phase * 1.7);
        float wave3 = cos(q.x * 0.78 - t * (speed * 0.48) - phase * 0.8);
        float center = (fi - 4.5) * 0.048
                     + wave1 * (0.14 + 0.03 * sin(t * 0.27 + fi))
                     + wave2 * 0.062
                     + wave3 * 0.075;

        // 3D twist angle along x and time: signed half-width crosses zero at twist nodes!
        float twist = sin(q.x * (1.55 + 0.12 * fi) - t * (speed * 1.15) + phase * 2.3)
                    + 0.45 * cos(q.x * 0.92 + t * (speed * 0.65) + fi);
        float halfW = (0.056 + 0.028 * sin(fi * 1.7 + t * 0.34)) * twist;

        float yA = center + halfW;
        float yB = center - halfW;
        float yLo = min(yA, yB);
        float yHi = max(yA, yB);
        float width = max(yHi - yLo, 0.0025);

        // Soft silk interior + crisp Fresnel luminous edges along both borders.
        float inside = smoothstep(yLo - 0.006, yLo + 0.008, q.y)
                     * (1.0 - smoothstep(yHi - 0.008, yHi + 0.006, q.y));
        float dEdgeA = abs(q.y - yA);
        float dEdgeB = abs(q.y - yB);
        float edgeA = exp(-dEdgeA / 0.0036);
        float edgeB = exp(-dEdgeB / 0.0036);
        float glowA = exp(-dEdgeA / 0.028);
        float glowB = exp(-dEdgeB / 0.028);

        // Optical thickness: ribbon concentrates pigment/light where it twists edge-on.
        float density = clamp(0.032 / (width + 0.022), 0.28, 1.35);
        // Subtle silk sheen along the ribbon surface.
        float gradAcross = clamp((q.y - yLo) / width, 0.0, 1.0);
        float silkSheen = 0.55 + 0.45 * sin(gradAcross * 3.14159);

        // Gentle fade near far vertical edges so composition stays balanced.
        float env = exp(-pow(q.y * 1.15, 2.0));

        vec3 rCol = ribbonPalette(i, isDay, fg, accent, crimson, pine, warm, blue, teal);

        // Night: luminous additive silk curtains with glowing edges.
        vec3 nightRibbon = rCol * (
            inside * density * silkSheen * 0.22
            + (glowA + glowB) * 0.105
            + (edgeA + edgeB) * 0.34
        ) * (0.65 + 0.35 * env);
        // Warm highlight at bright twist crossings.
        nightRibbon += mix(fg, warm, 0.45) * (edgeA * edgeB) * 0.34;

        // Day: translucent sumi/watercolor silk veils gliding over warm rice paper.
        float dayFill = inside * density * silkSheen * 0.22 * (0.65 + 0.35 * env);
        float dayEdge = (edgeA + edgeB) * 0.21 + (glowA + glowB) * 0.06;
        vec3 dayTarget = mix(rCol, mix(rCol, fg, 0.30), clamp(edgeA + edgeB, 0.0, 1.0));
        vec3 dayMix = mix(col, dayTarget, clamp(dayFill + dayEdge, 0.0, 0.66));

        col = mix(col + nightRibbon, dayMix, isDay);
    }

    // 3. Drifting luminous motes / ink spores gliding smoothly with the current.
    for (int j = 0; j < 26; j++) {
        float fj = float(j);
        float r1 = hash21(vec2(fj, 1.7));
        float r2 = hash21(vec2(fj, 9.3));
        float r3 = hash21(vec2(fj, 23.1));

        float mx = fract(r1 + t * (0.022 + 0.030 * r2)) * (aspect + 0.30) - (aspect * 0.5 + 0.15);
        float my = (r2 - 0.5) * 0.86 + 0.08 * sin(t * (0.55 + r3 * 0.6) + fj * 2.4 + mx * 1.8);
        vec2 mp = vec2(mx, my);

        float d = length(p - mp);
        float rad = mix(0.0028, 0.0095, r3 * r3);
        float pulse = 0.55 + 0.45 * sin(t * (1.1 + r1 * 1.4) + fj * 3.1);
        float core = exp(-pow(d / rad, 2.0));
        float halo = exp(-d / (rad * 3.8)) * 0.28;
        float mote = (core + halo) * pulse;

        vec3 mCol = r3 > 0.68 ? warm : (r3 > 0.34 ? accent : teal);
        vec3 nightMote = col + mix(mCol, fg, 0.35) * mote * 0.48;
        vec3 dayMote = mix(col, mix(mCol, bg, 0.45), clamp(halo * pulse * 0.38, 0.0, 0.24));
        col = mix(nightMote, dayMote, isDay);
    }

    // Soft tone-mapping in night mode so overlapping glows stay silky, never clipped.
    vec3 mappedNight = col / (1.0 + col * 0.28);
    col = mix(mappedNight, col, isDay);

    // Subtle vignette and fine grain/paper texture to prevent 8-bit banding.
    vec2 vuv = uv - 0.5;
    float vig = 1.0 - dot(vuv, vuv) * mix(0.42, 0.16, isDay);
    col *= clamp(vig, 0.0, 1.0);

    float grain = hash21(fragCoord.xy + fract(t * 17.0)) - 0.5;
    float paperFiber = (noise2(fragCoord.xy * vec2(0.08, 0.52)) - 0.5) * 0.5
                     + (noise2(fragCoord.xy * vec2(0.42, 0.08)) - 0.5) * 0.5;
    col += grain * mix(0.011, 0.012, isDay) + paperFiber * 0.015 * isDay;

    // Smooth fade-in over the first 0.8 s.
    col = mix(bg, col, smoothstep(0.0, 0.8, t));

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
