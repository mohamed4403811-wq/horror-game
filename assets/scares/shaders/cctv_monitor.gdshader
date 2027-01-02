shader_type spatial;
render_mode unshaded;

uniform float screen_power : hint_range(0.0, 1.0) = 1.0;
uniform float static_burst : hint_range(0.0, 1.0) = 0.0;
uniform float anomaly_shift : hint_range(0.0, 1.0) = 0.0;
uniform float shadow_pass : hint_range(-0.5, 1.5) = -0.5;
uniform float shadow_opacity : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += vec2(dot(p, p + 45.32));
    return fract(p.x * p.y);
}

void fragment() {
    vec2 uv = UV;
    vec2 p = uv - 0.5;
    p.x *= 1.777;

    float wall = smoothstep(0.10, 0.42, uv.y) * (1.0 - smoothstep(0.48, 0.62, uv.y));
    float floor_mask = smoothstep(0.50, 0.64, uv.y);
    float corridor = wall * 0.085 + floor_mask * 0.035;
    float end_glow = exp(-dot(p * vec2(1.0, 1.8), p * vec2(1.0, 1.8)) * 5.5) * 0.12;
    vec3 col = vec3(corridor + end_glow);

    float chair_x = mix(0.62, 0.38, anomaly_shift);
    vec2 cp = uv - vec2(chair_x, 0.66);
    float seat = (1.0 - smoothstep(0.040, 0.070, abs(cp.x))) * (1.0 - smoothstep(0.012, 0.030, abs(cp.y)));
    float back = (1.0 - smoothstep(0.030, 0.050, abs(cp.x + 0.050))) * (1.0 - smoothstep(0.085, 0.120, abs(cp.y + 0.060)));
    float chair = max(seat, back);
    col = mix(col, vec3(0.006), clamp(chair * 0.70, 0.0, 1.0));

    float sweep_visible = smoothstep(-0.05, 0.05, shadow_pass) * (1.0 - smoothstep(0.95, 1.05, shadow_pass));
    float sx = abs(uv.x - shadow_pass);
    float body = (1.0 - smoothstep(0.000, 0.110, sx)) * smoothstep(0.34, 0.44, uv.y) * (1.0 - smoothstep(0.86, 0.96, uv.y));
    float head = 1.0 - smoothstep(0.000, 0.095, length((uv - vec2(shadow_pass, 0.30)) * vec2(1.0, 1.25)));
    float human = max(body, head) * sweep_visible;
    col = mix(col, vec3(0.0), clamp(human * shadow_opacity, 0.0, 1.0));

    float grain = hash21(uv * vec2(1920.0, 1080.0) + vec2(TIME * 37.0, TIME * 17.0));
    float noise = hash21(uv * vec2(640.0, 360.0) + vec2(TIME * 91.7, TIME * 53.3));
    float scan = 0.92 + 0.08 * sin(uv.y * 720.0 + TIME * 10.0);
    float vignette = 1.0 - smoothstep(0.25, 0.85, length(uv - 0.5));

    float noise_amt = 0.060 + static_burst * 0.65 + grain * 0.025;
    col += (noise - 0.5) * noise_amt;
    col *= scan * vignette;

    float lum = dot(col, vec3(0.299, 0.587, 0.114));
    vec3 phosphor = vec3(0.62, 0.80, 0.74);
    vec3 final = mix(vec3(lum), lum * phosphor, 0.85) * screen_power;

    ALBEDO = clamp(final, vec3(0.0), vec3(1.0));
}
