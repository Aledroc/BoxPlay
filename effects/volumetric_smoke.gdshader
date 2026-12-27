shader_type canvas_item;
render_mode unshaded;

// Wispy drifting smoke & fog plume (flowing mist curtains, zero blobby circles)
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
	for (int i = 0; i < 4; i++) {
		v += value_noise(p) * amp;
		p = p * 2.08 + vec2(9.1, 17.3);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	if (smoke_density <= 0.01) {
		discard;
	}

	// up: 0 at base, 1 at top
	float up = clamp(1.0 - UV.y, 0.0, 1.0);
	float t = smoke_time * 0.62;
	float curl = sin(up * 5.5 - t * 2.1 + smoke_seed) * 0.08 * pow(up, 0.85);
	float bend = wind_lean * pow(up, 1.25) * 0.48 + curl;

	// Soft invisible quad boundaries
	float edge_x = smoothstep(0.0, 0.24, UV.x) * smoothstep(1.0, 0.76, UV.x);
	float edge_y = smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.92, UV.y);
	float quad_mask = edge_x * edge_y;

	// Broad atmospheric fog envelope widening cleanly as it rises
	float x = (UV.x - 0.5 - bend) * 2.0;
	float width = mix(0.38, 1.15, pow(up, 0.78));
	float h_mask = exp(-(x * x) / max(0.06, width * width));
	float v_mask = smoothstep(0.01, 0.18, up) * (1.0 - smoothstep(0.45, 0.98, up));

	// Layer 1: Broad anisotropic fog curtain
	vec2 seed_off = vec2(smoke_seed * 1.93, smoke_seed * 2.61);
	vec2 fog_uv = vec2((UV.x - 0.5 - bend) * 1.85, up * 1.35 - t * 0.75) + seed_off;
	vec2 q = vec2(
		fbm(fog_uv + vec2(0.0, -t * 0.35)),
		fbm(fog_uv + vec2(4.3, 1.7 - t * 0.30))
	);
	float fog_layer = fbm(fog_uv + q * 1.35);

	// Layer 2: Finer curling wispy vapor veil
	vec2 wisp_uv = vec2((UV.x - 0.5 - bend) * 3.1, up * 2.2 - t * 1.15) + seed_off * 1.4;
	float wisp_layer = fbm(wisp_uv + q * 1.9);

	float mist = mix(fog_layer, wisp_layer, 0.42) * h_mask * 1.35;
	float alpha = pow(clamp(mist, 0.0, 1.0), 1.35) * v_mask * quad_mask * smoke_density * 0.58;
	if (alpha <= 0.008) {
		discard;
	}

	// Soft smoky-mist palette
	float shade = clamp(mist * 0.85 + up * 0.25, 0.0, 1.0);
	vec3 core_col = vec3(0.26, 0.27, 0.25);
	vec3 veil_col = vec3(0.62, 0.63, 0.60);
	vec3 col = mix(core_col, veil_col, shade);

	// Gentle warm firelight underglow near the base
	float bottom_glow = (1.0 - smoothstep(0.05, 0.42, up)) * h_mask;
	col += vec3(0.95, 0.42, 0.10) * warm_glow * bottom_glow * 0.38;

	COLOR = vec4(col, alpha);
}
