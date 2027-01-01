shader_type spatial;
render_mode blend_mix, cull_back;

// Flat floors only. Mapping is world-space XZ, so adjoining meshes line up.
// Unassigned albedo/roughness read as alpha 0, which selects the procedural fallback.
uniform sampler2D albedo_tex : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float texture_scale = 0.5; // texture repeats per metre
uniform vec3 fallback_color : source_color = vec3(0.23, 0.22, 0.20);
uniform float dry_roughness : hint_range(0.3, 1.0) = 0.85;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float puddle_coverage : hint_range(0.0, 1.0) = 0.4;
uniform float puddle_scale = 0.35;
uniform float wet_roughness : hint_range(0.06, 0.10) = 0.08;
uniform float wet_darkening : hint_range(0.0, 0.6) = 0.3;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.25;
uniform float drip_rate : hint_range(0.05, 1.0) = 0.3;

varying vec3 world_pos;
varying vec3 world_face;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		value += amp * noise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		amp *= 0.5;
	}
	return value;
}

// Horizontal slope of sparse expanding drip rings.
vec2 ripples(vec2 p) {
	vec2 slope = vec2(0.0);
	vec2 cell = floor(p);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 centre = c + vec2(hash(c), hash(c + 7.7));
			float age = fract(TIME * drip_rate + hash(c + 3.1));
			vec2 d = p - centre;
			float dist = length(d);
			float offset = dist - age * 0.9;
			float ring = sin(offset * 40.0) * exp(-offset * offset * 90.0) * (1.0 - age) * (1.0 - age);
			slope += d / max(dist, 0.001) * ring;
		}
	}
	return slope;
}

void fragment() {
	vec2 uv = world_pos.xz * texture_scale;
	vec4 albedo_sample = texture(albedo_tex, uv);
	vec4 rough_sample = texture(roughness_tex, uv);

	float grit = fbm(world_pos.xz * 5.0);
	vec3 procedural = fallback_color * (0.7 + 0.6 * grit);
	vec3 base = mix(procedural, albedo_sample.rgb, albedo_sample.a);
	float rough = mix(clamp(dry_roughness + (grit - 0.5) * 0.2, 0.0, 1.0), rough_sample.r, rough_sample.a);

	float field = fbm(world_pos.xz * puddle_scale);
	float threshold = mix(0.95, 0.05, puddle_coverage);
	float puddle = smoothstep(threshold - 0.03, threshold + 0.03, field);
	float damp = smoothstep(threshold - 0.12, threshold, field);

	vec3 texel = texture(normal_tex, uv).rgb * 2.0 - 1.0;
	vec2 xy = texel.rg * normal_strength;
	// OpenGL normal map on a floor: green points toward -Z.
	vec3 dry_n = normalize(vec3(xy.x, sqrt(max(1.0 - dot(texel.rg, texel.rg), 0.05)), -xy.y));
	vec2 wave = ripples(world_pos.xz * 1.6) * ripple_strength * 0.25;
	vec3 wet_n = normalize(vec3(-wave.x, 1.0, -wave.y));
	vec3 n = normalize(mix(dry_n, wet_n, puddle));
	n = normalize(mix(world_face, n, smoothstep(0.7, 0.9, world_face.y)));

	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = base * (1.0 - wet_darkening * max(puddle, damp * 0.5));
	ROUGHNESS = mix(mix(rough, rough * 0.6, damp), wet_roughness, puddle);
	SPECULAR = 0.5;
	METALLIC = 0.0;
}
