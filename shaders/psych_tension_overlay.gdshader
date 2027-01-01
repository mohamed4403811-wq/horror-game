shader_type canvas_item;
render_mode unshaded;

// Full-screen ColorRect, Mouse Filter = Ignore, on a CanvasLayer BELOW the UI and subtitles.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float tension_level : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.45;
uniform float aberration_pixels : hint_range(0.0, 4.0) = 2.0;
uniform float grain_strength : hint_range(0.0, 0.08) = 0.025;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	if (tension_level <= 0.001) {
		discard;
	}
	float amount = smoothstep(0.0, 0.7, tension_level);
	vec2 from_centre = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.3, 0.72, length(from_centre));
	// Keep the bottom-centre subtitle band clean.
	float subtitle = smoothstep(0.72, 0.8, SCREEN_UV.y) * (1.0 - smoothstep(0.3, 0.45, abs(from_centre.x)));
	float effect = amount * (1.0 - subtitle);

	vec2 offset = normalize(from_centre + vec2(1e-5)) * SCREEN_PIXEL_SIZE * aberration_pixels * edge * effect;
	vec3 color;
	color.r = texture(screen_tex, SCREEN_UV + offset).r;
	color.g = texture(screen_tex, SCREEN_UV).g;
	color.b = texture(screen_tex, SCREEN_UV - offset).b;
	color *= 1.0 - vignette_strength * edge * effect;

	float grain = hash(FRAGCOORD.xy + fract(floor(TIME * 24.0) * 0.137) * 311.0);
	color += (grain - 0.5) * grain_strength * effect;
	COLOR = vec4(color, 1.0);
}
