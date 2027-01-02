shader_type spatial;
render_mode blend_mix, cull_disabled;

uniform float shadow_progress : hint_range(-0.5, 1.5) = -0.5;
uniform float shadow_opacity : hint_range(0.0, 1.0) = 0.0;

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
    float frost = fbm(uv * vec2(30.0, 22.0));
    float fine = value_noise(uv * vec2(90.0, 70.0));

    float visible = smoothstep(-0.05, 0.05, shadow_progress) * (1.0 - smoothstep(0.95, 1.05, shadow_progress));
    float sx = abs(uv.x - shadow_progress);

    float body = (1.0 - smoothstep(0.000, 0.165, sx)) * smoothstep(0.27, 0.40, uv.y) * (1.0 - smoothstep(0.82, 0.96, uv.y));
    float head = 1.0 - smoothstep(0.000, 0.150, length((uv - vec2(shadow_progress, 0.255)) * vec2(1.0, 1.25)));
    float shadow = max(body, head) * visible * shadow_opacity;

    vec3 glass = vec3(0.48, 0.56, 0.58);
    vec3 col = mix(glass, vec3(0.018, 0.022, 0.026), clamp(shadow * 0.88, 0.0, 1.0));
    col += (frost - 0.5) * 0.030;

    ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
    ROUGHNESS = clamp(0.68 + (frost - 0.5) * 0.08 + (fine - 0.5) * 0.03, 0.58, 0.78);
    METALLIC = 0.0;
    ALPHA = mix(0.42, 0.88, clamp(shadow, 0.0, 1.0));
    EMISSION = glass * 0.02;
}
