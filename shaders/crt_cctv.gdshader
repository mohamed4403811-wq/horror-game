shader_type spatial;
render_mode blend_mix, cull_back;

// CRT glass for the CCTV monitors. Apply to a QuadMesh (UV 0..1).
uniform sampler2D screen_tex : source_color, hint_default_black, filter_linear, repeat_disable;
uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float silhouette_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float emission_strength : hint_range(0.0, 2.0) = 0.6;
uniform vec3 phosphor_tint : source_color = vec3(0.55, 1.0, 0.85);
uniform float curvature : hint_range(0.0, 0.25) = 0.08;
uniform float scanline_count : hint_range(100.0, 600.0) = 260.0;
uniform float scanline_strength : hint_range(0.0, 0.6) = 0.22;
uniform float grain_strength : hint_range(0.0, 0.3) = 0.06;
uniform float screen_aspect = 1.333;
uniform float seed = 0.0; // give each monitor its own value

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float ellipse(vec2 p, vec2 radius) {
	return length(p / radius) - 1.0;
}

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	centered *= vec2(1.0) + curvature * centered.yx * centered.yx;
	vec2 uv = centered * 0.5 + 0.5;
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);

	float tick = floor(TIME * 14.0) + seed;
	float band = floor(uv.y * 24.0);
	float torn = step(1.0 - 0.45 * glitch_intensity, hash(vec2(band, tick)));
	float shift = (hash(vec2(tick, band)) - 0.5) * 0.18 * glitch_intensity * torn;
	vec2 tuv = vec2(uv.x + shift, uv.y);

	float split = 0.012 * glitch_intensity;
	vec3 feed;
	feed.r = texture(screen_tex, tuv + vec2(split, 0.0)).r;
	feed.g = texture(screen_tex, tuv).g;
	feed.b = texture(screen_tex, tuv - vec2(split, 0.0)).b;
	// Faint idle glow so an unassigned monitor still reads as powered.
	feed = max(feed, vec3(0.035 + 0.015 * sin(uv.y * 9.0 - TIME * 0.7)));

	float luma = dot(feed, vec3(0.299, 0.587, 0.114));
	vec3 color = mix(feed, vec3(luma), 0.65) * phosphor_tint;

	// Flat head-and-shoulders shadow, torn along with the picture.
	vec2 p = (tuv - vec2(0.5, 0.5)) * vec2(screen_aspect, 1.0);
	float head = ellipse(p - vec2(0.0, -0.08), vec2(0.12, 0.16));
	float neck = ellipse(p - vec2(0.0, 0.08), vec2(0.06, 0.10));
	float shoulders = ellipse(p - vec2(0.0, 0.42), vec2(0.36, 0.30));
	float shape = 1.0 - smoothstep(-0.12, 0.18, min(min(head, neck), shoulders));
	color = mix(color, color * 0.12, shape * silhouette_alpha);

	float line = 0.5 + 0.5 * cos(uv.y * scanline_count * TAU);
	color *= 1.0 - scanline_strength * line;

	float grain = hash(floor(uv * vec2(320.0, 240.0)) + fract(floor(TIME * 24.0) * 0.137) * 97.0 + seed);
	color += (grain - 0.5) * (grain_strength + 0.2 * glitch_intensity) * phosphor_tint;

	vec2 edge = uv * (1.0 - uv);
	float vignette = pow(clamp(edge.x * edge.y * 18.0, 0.0, 1.0), 0.35);
	color = max(color * vignette * inside, vec3(0.0));

	ALBEDO = vec3(0.008);
	ROUGHNESS = 0.18;
	SPECULAR = 0.3;
	EMISSION = color * emission_strength;
}
