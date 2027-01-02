shader_type spatial;

uniform float backlight_energy : hint_range(0.0, 1.5) = 0.85;
uniform float anomaly_reveal : hint_range(0.0, 1.0) = 0.0;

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
    vec2 p = uv - 0.5;
    float vignette = 1.0 - smoothstep(0.22, 0.78, length(p * vec2(1.0, 1.1)));

    float lung_l = 1.0 - smoothstep(0.10, 0.33, length((uv - vec2(0.36, 0.55)) * vec2(1.15, 0.95)));
    float lung_r = 1.0 - smoothstep(0.10, 0.33, length((uv - vec2(0.64, 0.55)) * vec2(1.15, 0.95)));
    float lungs = max(lung_l, lung_r);

    vec3 film = vec3(0.75, 0.88, 1.0);
    vec3 col = film * (0.96 - lungs * 0.30);

    float rib_band = 0.5 + 0.5 * sin(uv.y * 28.0 + sin(uv.x * 7.0) * 1.3);
    float ribs = smoothstep(0.46, 0.50, rib_band) * smoothstep(0.18, 0.28, uv.y) * (1.0 - smoothstep(0.74, 0.84, uv.y));
    col += vec3(0.085, 0.095, 0.105) * ribs;

    float spine = (1.0 - smoothstep(0.0, 0.035, abs(uv.x - 0.5))) * smoothstep(0.18, 0.25, uv.y) * (1.0 - smoothstep(0.78, 0.86, uv.y));
    col += vec3(0.10, 0.11, 0.12) * spine;

    vec2 a_uv = uv + vec2(0.035, -0.020);
    float a_noise = fbm(a_uv * 6.0 + vec2(3.1, 7.7));
    float second_lung = 1.0 - smoothstep(0.08, 0.27, length((uv - vec2(0.58, 0.58)) * vec2(1.0, 1.1)));
    float fracture = 1.0 - smoothstep(0.42, 0.62, a_noise + length((uv - 0.5) * vec2(1.4, 1.0)) * 0.50);
    float anomaly = fracture * second_lung * anomaly_reveal;
    col = mix(col, vec3(0.045, 0.060, 0.080), clamp(anomaly * 0.78, 0.0, 1.0));

    float crack = 1.0 - smoothstep(0.0, 0.035, abs(fbm(uv * 11.0 + vec2(4.0, 2.0)) - 0.5));
    crack *= second_lung * anomaly_reveal;
    col = mix(col, vec3(0.018, 0.022, 0.028), clamp(crack * 0.65, 0.0, 1.0));

    float grain = (hash21(uv * vec2(1920.0, 1080.0) + vec2(TIME * 17.0, TIME * 31.0)) - 0.5) * 0.035;
    col += grain;
    col *= vignette;

    ALBEDO = vec3(0.0);
    EMISSION = clamp(col, vec3(0.0), vec3(1.0)) * backlight_energy * 0.68;
}
