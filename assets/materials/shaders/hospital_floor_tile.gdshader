shader_type spatial;

uniform vec2 tile_scale = vec2(1.667, 1.667);
uniform vec3 base_tint : source_color = vec3(0.72, 0.74, 0.73);
uniform float grime_amount : hint_range(0.0, 1.0) = 0.35;
uniform float grout_width : hint_range(0.001, 0.02) = 0.005;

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
float height_at(vec2 tile_uv) {
    vec2 tile_id = floor(tile_uv);
    vec2 tl = fract(tile_uv);
    vec2 ed = min(tl, 1.0 - tl);
    float em = min(ed.x, ed.y);
    float grout = 1.0 - smoothstep(grout_width, grout_width * 1.4, em);
    float scuff = smoothstep(0.58, 0.78, fbm(tile_uv * 40.0 + tile_id * 7.3));
    return (1.0 - grout * 0.65) + (scuff - 0.5) * 0.04;
}
void fragment() {
    vec2 tile_uv = UV * tile_scale;
    vec2 tile_id = floor(tile_uv);
    vec2 tl = fract(tile_uv);
    vec2 ed = min(tl, 1.0 - tl);
    float em = min(ed.x, ed.y);
    float grout_mask = 1.0 - smoothstep(grout_width, grout_width * 1.4, em);
    vec3 col = base_tint * mix(0.93, 1.05, hash21(tile_id));
    float scuff_mask = smoothstep(0.58, 0.78, fbm(tile_uv * 40.0 + tile_id * 7.3));
    col *= 1.0 - scuff_mask * 0.10;
    float grime_band = (1.0 - smoothstep(0.0, 0.08, em)) * fbm(tile_uv * 6.0 + vec2(3.3, 7.1)) * grime_amount;
    col = mix(col, vec3(0.20, 0.19, 0.18), grime_band * 0.55);
    col = mix(col, vec3(0.28, 0.27, 0.26), grout_mask);
    ALBEDO = col;
    ROUGHNESS = clamp(mix(0.75 - scuff_mask * 0.10, 0.92, grout_mask), 0.0, 1.0);
    METALLIC = 0.0;
    float h = height_at(tile_uv);
    vec2 d = vec2(dFdx(h), dFdy(h));
    NORMAL_MAP = normalize(vec3(-d.x * 3.0, -d.y * 3.0, 1.0)) * 0.5 + 0.5;
    NORMAL_MAP_DEPTH = 0.30;
}
