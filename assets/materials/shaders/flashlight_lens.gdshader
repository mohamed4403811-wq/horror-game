shader_type spatial;
render_mode blend_mix;

uniform float power : hint_range(0.0, 1.0) = 1.0;
uniform vec3 lens_tint : source_color = vec3(0.84, 0.89, 1.0);

void fragment() {
    vec2 uv = UV * 2.0 - 1.0;
    float r = length(uv);
    float r_clamped = clamp(r, 0.0, 1.0);
    float circle = 1.0 - smoothstep(0.88, 1.0, r);
    float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
    float fresnel = pow(1.0 - ndotv, 3.0);
    float rings = (0.5 + 0.5 * sin(r_clamped * 15.0 + 0.5)) * smoothstep(0.30, 0.70, r_clamped) * (1.0 - smoothstep(0.70, 0.95, r_clamped));
    float center = exp(-r_clamped * r_clamped * 5.0);
    vec3 emission = lens_tint * fresnel * 0.20 * power + lens_tint * rings * 0.05 * power + vec3(1.0, 0.93, 0.80) * center * 0.22 * power;
    ALBEDO = vec3(0.03, 0.04, 0.05);
    ROUGHNESS = 0.12;
    METALLIC = 0.0;
    EMISSION = emission;
    ALPHA = circle;
}
