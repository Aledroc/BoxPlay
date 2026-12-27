float camp_hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float camp_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = camp_hash(i);
	float b = camp_hash(i + vec2(1.0, 0.0));
	float c = camp_hash(i + vec2(0.0, 1.0));
	float d = camp_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float camp_fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += camp_noise(p) * amp;
		p = p * 2.04 + vec2(7.3, 19.1);
		amp *= 0.5;
	}
	return v;
}

vec4 camp_fire(vec2 st,float cf_flame_time,float cf_flame_intensity,float cf_wind_lean,float cf_fire_seed,float cf_aspect_shape,float cf_turbulence,float cf_color_shift,float cf_asymmetry) {
	if (cf_flame_intensity <= 0.01) {
		return vec4(0.);
	}

	// Soft quad boundary mask so the rectangle is never visible
	float edge_x = smoothstep(0.0, 0.18, st.x) * smoothstep(1.0, 0.82, st.x);
	float edge_y = smoothstep(0.0, 0.16, st.y) * smoothstep(1.0, 0.94, st.y);
	float quad_mask = edge_x * edge_y;

	// up: 0 at bottom base, 1 at top tip
	float up = clamp(1.0 - st.y, 0.0, 1.0);
	float bend = cf_wind_lean * pow(up, 1.45) * 0.28;

	// Primary + asymmetric secondary merging flame profiles (unique per object)
	float x1 = (st.x - 0.5 - bend) * 2.0 * cf_aspect_shape;
	float w1 = mix(0.68, 0.14, pow(up, 0.85));
	float h1 = exp(-(x1 * x1) / max(0.02, w1 * w1));

	float x2 = (st.x - 0.5 - cf_asymmetry - bend * 1.15) * 2.2 * cf_aspect_shape;
	float w2 = mix(0.42, 0.09, pow(up, 0.78));
	float h2 = exp(-(x2 * x2) / max(0.02, w2 * w2)) * (1.0 - smoothstep(0.28, 0.80, up));

	float height_scale = max(0.15, mix(0.35, 1.0, cf_flame_intensity));
	float v_mask = smoothstep(0.0, 0.16, up) * (1.0 - smoothstep(0.32, 0.98, up / height_scale));
	float base_shape = max(h1, h2 * 0.82) * v_mask;

	// Two-layer Domain Warping scaled by per-object cf_turbulence
	float t = cf_flame_time * (1.45 + 0.30 * cf_turbulence);
	vec2 seed_off = vec2(cf_fire_seed * 2.13, cf_fire_seed * 1.37);
	vec2 p_uv = vec2((st.x - 0.5 - bend) * 2.4, up * 2.1) + seed_off;

	vec2 q = vec2(
		camp_fbm(p_uv + vec2(0.0, -t * 1.3)),
		camp_fbm(p_uv + vec2(5.2, 1.3 - t * 1.1))
	);
	vec2 r = vec2(
		camp_fbm(p_uv + q * (1.35 * cf_turbulence) + vec2(1.7, 9.2 - t * 1.7)),
		camp_fbm(p_uv + q * (1.35 * cf_turbulence) + vec2(8.3, 2.8 - t * 1.4))
	);
	float warped = camp_fbm(p_uv * vec2(1.15, 0.75) + r * (0.85 * cf_turbulence) + vec2(0.0, -t * 2.1));

	float fire = base_shape * mix(0.45, 1.55, warped) * cf_flame_intensity;

	// Gentle luminous color ramp shifted per object
	float cs = cf_color_shift * 0.5 + 0.5;
	vec3 outer_col = mix(vec3(0.80, 0.16, 0.02), vec3(0.96, 0.30, 0.04), cs);
	vec3 mid_col = mix(vec3(0.98, 0.42, 0.07), vec3(1.0, 0.62, 0.12), cs);
	vec3 core_col = vec3(1.0, 0.89, 0.46);

	float t_mid = smoothstep(0.14, 0.52, fire);
	float t_core = smoothstep(0.42, 0.92, fire);

	vec3 col = outer_col * smoothstep(0.02, 0.35, fire);
	col = mix(col, mid_col, t_mid);
	col = mix(col, core_col, t_core * 0.82);
	col *= quad_mask * (0.72 + 0.28 * cf_flame_intensity);

	float alpha = clamp(smoothstep(0.04, 0.48, fire) * quad_mask * cf_flame_intensity, 0.0, 1.0);
	return vec4(col, alpha);
}
