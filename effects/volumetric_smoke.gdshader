shader_type canvas_item;
render_mode unshaded;

// Volumetric rising smoke plume via two-layer Domain Warping (no flat sprites or circles)
uniform float smoke_time = 0.0;
uniform float smoke_density : hint_range(0.0, 1.0) = 0.7;
uniform float warm_glow : hint_range(0.0, 1.0) = 0.0;
uniform float wind_lean = 0.0;
uniform float smoke_seed = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += value_noise(p) * amp;
		p = p * 2.04 + vec2(9.1, 17.3);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	if (smoke_density <= 0.01) {
		discard;
	}

	// up: 0 at bottom base, 1 at top
	float up = clamp(1.0 - UV.y, 0.0, 1.0);
	float bend = wind_lean * pow(up, 1.35) * 0.42;

	// Soft quad boundary mask so the rectangle is never visible
	float edge_x = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float edge_y = smoothstep(0.0, 0.24, UV.y) * smoothstep(1.0, 0.88, UV.y);
	float quad_mask = edge_x * edge_y;

	// Plume expands gently as it rises
	float x = (UV.x - 0.5 - bend) * 2.0;
	float width = mix(0.42, 0.92, pow(up, 0.75));
	float h_mask = exp(-(x * x) / max(0.05, width * width));
	float v_mask = smoothstep(0.02, 0.22, up) * (1.0 - smoothstep(0.55, 0.98, up));

	// Two-layer Domain Warping flowing upward
	float t = smoke_time * 0.72;
	vec2 seed_off = vec2(smoke_seed * 1.93, smoke_seed * 2.61);
	vec2 p_uv = vec2((UV.x - 0.5 - bend) * 2.2, up * 2.2 - t) + seed_off;

	vec2 q = vec2(
		fbm(p_uv + vec2(0.0, -t * 0.4)),
		fbm(p_uv + vec2(4.3, 1.7 - t * 0.35))
	);
	vec2 r = vec2(
		fbm(p_uv + q * 1.55 + vec2(1.9, 6.4 - t * 0.5)),
		fbm(p_uv + q * 1.55 + vec2(7.2, 2.5 - t * 0.42))
	);
	float cloud = fbm(p_uv + r * 0.95);

	float alpha = smoothstep(0.28, 0.78, cloud * h_mask * 1.65) * v_mask * quad_mask * smoke_density * 0.68;
	if (alpha <= 0.01) {
		discard;
	}

	// Volumetric shading: dark graphite core, soft ash-grey top highlight
	float shade = clamp(cloud * 0.78 + up * 0.35, 0.0, 1.0);
	vec3 dark_col = vec3(0.14, 0.13, 0.12);
	vec3 light_col = vec3(0.46, 0.45, 0.43);
	vec3 col = mix(dark_col, light_col, shade);

	// Warm under-glow where smoke touches the active flame
	float bottom_glow = (1.0 - smoothstep(0.08, 0.48, up)) * h_mask;
	col += vec3(0.95, 0.42, 0.10) * warm_glow * bottom_glow * 0.42;

	COLOR = vec4(col, alpha);
}
