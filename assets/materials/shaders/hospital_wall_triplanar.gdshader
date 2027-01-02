shader_type spatial;

uniform vec3 wall_tint : source_color = vec3(0.72, 0.74, 0.73);
uniform vec3 lower_band_tint : source_color = vec3(0.46, 0.50, 0.51);
uniform float damp_amount : hint_range(0.0, 1.0) = 0.35;
uniform float floor_y = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += vec2(dot(p, p + 45.32));
    return fract(p.x * p.y);
}
float value_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
    float v = 0.0; float a = 0.5;
    for (int i = 0; i < 4; i++) { v += a * value_noise(p); p = p * 2.0 + vec2(11.7, 9.2); a *= 0.5; }
    return v;
}
float triplanar_fbm(vec3 pos, vec3 n, float scale, float seed) {
    vec3 blend = pow(abs(n), vec3(4.0));
    blend /= (blend.x + blend.y + blend.z + 0.0001);
    return blend.x * fbm(pos.zy * scale + vec2(seed, 0.0)) + blend.y * fbm(pos.xz * scale + vec2(0.0, seed)) + blend.z * fbm(pos.xy * scale + vec2(seed * 2.0, seed));
}
void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
    vec3 wn = normalize(world_normal);
    float base_var = triplanar_fbm(world_pos, wn, 4.0, 1.3);
    float fine_var = triplanar_fbm(world_pos, wn, 22.0, 7.1);
    vec3 col = wall_tint * mix(0.92, 1.05, base_var) * mix(0.97, 1.03, fine_var);
    float floor_dist = max(0.0, world_pos.y - floor_y);
    float damp_band = clamp((1.0 - smoothstep(0.0, 0.65, floor_dist)) * (triplanar_fbm(world_pos, wn, 2.5, 5.5) * 0.85 + 0.15) * damp_amount * 1.5, 0.0, 1.0);
    col = mix(col, lower_band_tint * mix(0.90, 1.05, base_var), damp_band);
    float streak_mask = smoothstep(0.55, 0.75, triplanar_fbm(world_pos * vec3(1.0, 0.25, 1.0), wn, 6.0, 12.5)) * (1.0 - smoothstep(0.0, 1.5, floor_dist));
    col = mix(col, vec3(0.30, 0.32, 0.32), streak_mask * damp_amount * 0.40);
    ALBEDO = col;
    ROUGHNESS = clamp(0.78 + (fine_var - 0.5) * 0.05, 0.0, 1.0);
    METALLIC = 0.0;
    float h = triplanar_fbm(world_pos, wn, 14.0, 3.7);
    vec2 d = vec2(dFdx(h), dFdy(h));
    NORMAL_MAP = normalize(vec3(-d.x * 20.0, -d.y * 20.0, 1.0)) * 0.5 + 0.5;
    NORMAL_MAP_DEPTH = 0.25;
}
