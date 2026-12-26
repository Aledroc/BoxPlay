shader_type canvas_item;

// Organic scorched earth patch with soft feathered edges and pulsing ember veins
uniform float patch_seed = 0.0;
uniform float appear : hint_range(0.0, 1.0) = 1.0;
uniform float ember_heat : hint_range(0.0, 1.0) = 0.0;
uniform float burn_time = 0.0;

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
		p = p * 2.06 + vec2(11.3, 5.7);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	if (appear <= 0.005) {
		discard;
	}

	vec2 seed_off = vec2(patch_seed * 1.91, patch_seed * 2.73);
	float n = fbm(UV * 4.2 + seed_off);

	// Soft warped oval distance (isometric squash)
	float d = length((UV - 0.5) * vec2(2.0, 2.6)) + (n - 0.5) * 0.42;
	float mask = smoothstep(0.95, 0.25, d);
	if (mask <= 0.01) {
		discard;
	}

	vec3 col = vec3(0.11, 0.09, 0.08);
	float alpha = mask * 0.62 * appear;

	// Subtle pulsing ember veins concentrated toward the warm center
	if (ember_heat > 0.01) {
		float n_vein = fbm(UV * 6.5 - seed_off * 0.7);
		float ridge = pow(1.0 - abs(n_vein * 2.0 - 1.0), 4.0);
		float pulse = 0.58 + 0.42 * sin(burn_time * (2.2 + n * 2.0) + patch_seed * 3.1);
		float center_heat = smoothstep(0.82, 0.12, d);
		float glow = ridge * center_heat * pulse * ember_heat;
		vec3 ember_col = mix(vec3(0.75, 0.18, 0.03), vec3(1.0, 0.56, 0.14), pulse * center_heat);
		col += ember_col * glow * 1.65;
		alpha = max(alpha, glow * 0.75 * appear);
	}

	COLOR = vec4(col, alpha);
}
