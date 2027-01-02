shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform float stain_seed = 1.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.85;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += vec2(dot(p, p + 45.32));
    return fract(p.x * p.y);
}

float value_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 5; i++) {
        v += a * value_noise(p);
        p = p * 2.0 + vec2(11.7, 9.2);
        a *= 0.5;
    }
    return v;
}

void fragment() {
    vec2 uv = UV;
    vec2 p = uv * 2.0 - 1.0;
    vec2 seed = vec2(stain_seed * 3.17, stain_seed * 9.41);

    float warp = fbm(p * 2.2 + seed);
    vec2 wp = p + (warp - 0.5) * 0.55;
    float n = fbm(wp * 3.8 + seed * 1.7);
    float edge = length(wp) + (n - 0.5) * 0.45;
    float mask = 1.0 - smoothstep(0.62, 0.98, edge);

    float lobe = 1.0 - smoothstep(0.25, 0.55, length((p - vec2(0.34, -0.22)) * vec2(1.2, 0.9)) + (n - 0.5) * 0.30);
    mask = max(mask, lobe * 0.65);

    vec3 dark = vec3(0.055, 0.018, 0.014);
    vec3 mid = vec3(0.105, 0.030, 0.024);
    vec3 col = mix(dark, mid, smoothstep(0.20, 0.80, n)) * 0.85;

    ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
    ROUGHNESS = 0.78;
    METALLIC = 0.0;
    ALPHA = clamp(mask * opacity, 0.0, 1.0);
}
