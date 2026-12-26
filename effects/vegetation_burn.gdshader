shader_type canvas_item;

// Wind sway (matching foliage_sway.gdshader)
uniform float sway_speed : hint_range(0.1, 8.0) = 1.8;
uniform float sway_strength : hint_range(0.0, 20.0) = 3.5;
uniform float phase_scale : hint_range(0.001, 0.1) = 0.015;
uniform vec2 wind_dir = vec2(0.92, 0.39);
uniform float wind_strength : hint_range(0.0, 3.0) = 0.35;
uniform float wind_phase = 0.0;
uniform vec2 airlift_center = vec2(0.0);
uniform float airlift_strength = 0.0;

// Phase 1 (0..0.65): char in place with ZERO discard (zero double-vision with underlay)
// Phase 2 (0.65..0.96): shed the charred foliage smoothly to reveal the skeleton
uniform float burn_progress : hint_range(0.0, 1.0) = 0.0;
uniform float smolder_amount : hint_range(0.0, 1.0) = 0.0;
uniform float burn_seed = 0.0;
uniform float burn_time = 0.0;
uniform vec2 ignition_uv = vec2(0.5, 0.92);
uniform vec2 spread_bias = vec2(0.0, -0.35);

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
		p = p * 2.07 + vec2(13.1, 7.7);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	vec2 world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float mask = clamp(1.0 - UV.y, 0.0, 1.0);
	float bend_mask = pow(mask, 1.55);
	vec2 wdir = normalize(wind_dir + vec2(0.0001, 0.0));
	float gust_proj = dot(world_pos, wdir) * phase_scale;
	float wave = sin(wind_phase * sway_speed * 0.65 + gust_proj);
	float gust_wave = 0.5 + 0.5 * sin(wind_phase * 0.85 + gust_proj * 0.45);
	float flutter_w = sin(TIME * (sway_speed * 2.6) + world_pos.x * 0.055 + world_pos.y * 0.04) * clamp(wind_strength - 0.35, 0.0, 1.4) * 0.45;
	float disp = (wave * (0.9 + wind_strength * 1.35) + flutter_w) * sway_strength * bend_mask;
	float lean = sway_strength * wind_strength * (1.35 + gust_wave * 0.85) * bend_mask;
	VERTEX.x += (wdir.x * (disp + lean)) / max(length(MODEL_MATRIX[0].xy), 0.015);
	VERTEX.y += (wdir.y * (disp + lean) * 0.28 + abs(lean) * 0.08) / max(length(MODEL_MATRIX[1].xy), 0.015);
	float local_wind = airlift_strength * (1.0 - smoothstep(35.0, 215.0, distance(world_pos, airlift_center)));
	float side = sign(world_pos.x - airlift_center.x);
	float flutter = 0.76 + 0.24 * sin(TIME * 9.0 + world_pos.y * 0.08);
	float scale_x = max(length(MODEL_MATRIX[0].xy), 0.015);
	VERTEX.x += side * local_wind * flutter * 7.0 * bend_mask / scale_x;
	VERTEX.y += local_wind * flutter * 2.7 * bend_mask / max(length(MODEL_MATRIX[1].xy), 0.015);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	if (base.a < 0.02) {
		discard;
	}

	float p = clamp(burn_progress, 0.0, 1.0);
	if (p >= 0.96) {
		discard;
	}

	vec2 seed_off = vec2(burn_seed * 1.73, burn_seed * 2.41);
	float n = fbm(UV * 6.0 + seed_off + vec2(0.0, burn_time * 0.04));

	// Spread organically from ignition_uv along spread_bias
	vec2 rel = UV - ignition_uv;
	float dist_ign = length(rel * vec2(1.05, 0.82));
	float flow = dot(rel, spread_bias) * 0.22;
	float burn_map = clamp(dist_ign * 0.78 + flow + n * 0.36, 0.0, 1.0);

	// Phase 1: char in place (0..0.65)
	float char_p = clamp(p / 0.65, 0.0, 1.0);
	float cut = char_p * 1.24 - 0.08;
	float charred = 1.0 - smoothstep(cut - 0.06, cut + 0.06, burn_map);

	vec3 char_color = vec3(0.14, 0.11, 0.10);
	vec3 col = mix(base.rgb, char_color, charred * 0.92);

	if (p > 0.005) {
		// Soft warm darkening ahead of the charring front
		float scorch = 1.0 - smoothstep(0.04, 0.24, max(0.0, burn_map - cut));
		col = mix(col, base.rgb * vec3(0.45, 0.36, 0.24), scorch * (1.0 - charred) * 0.75);

		// Glowing orange-gold front edge
		if (p < 0.72) {
			float edge_t = exp(-pow((burn_map - cut) / 0.075, 2.0));
			float flicker = 0.86 + 0.14 * sin(burn_time * 10.0 + n * 14.0);
			vec3 edge_col = mix(vec3(0.90, 0.28, 0.05), vec3(1.0, 0.78, 0.34), edge_t);
			col = mix(col, edge_col * flicker, edge_t * 0.82 * (1.0 - smoothstep(0.60, 0.72, p)));
		}

		// Subtle pulsing ember veins across already charred parts
		if (charred > 0.3) {
			float n_v = fbm(UV * 11.0 - seed_off);
			float vein = smoothstep(0.66, 0.92, n_v);
			float pulse = 0.50 + 0.50 * sin(burn_time * 3.0 + n * 12.0);
			col += vec3(0.88, 0.30, 0.06) * vein * pulse * charred * 0.45 * clamp(smolder_amount + 0.35, 0.0, 1.0);
		}
	}

	// Phase 2: smoothly shed the charred foliage (0.65..0.96)
	float keep = 1.0;
	if (p > 0.65) {
		float shed_p = clamp((p - 0.65) / 0.31, 0.0, 1.0);
		float n_shed = fbm(UV * 5.2 + seed_off * 1.3);
		float shed_cut = shed_p * 1.24 - 0.10;
		keep = smoothstep(shed_cut - 0.08, shed_cut + 0.08, n_shed);
		if (keep <= 0.01) {
			discard;
		}
	}

	COLOR = vec4(col, base.a * keep);
}
