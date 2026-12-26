shader_type canvas_item;

// Wind sway (matching foliage_sway.gdshader & vegetation_burn.gdshader)
uniform float sway_speed : hint_range(0.1, 8.0) = 1.8;
uniform float sway_strength : hint_range(0.0, 20.0) = 3.5;
uniform float phase_scale : hint_range(0.001, 0.1) = 0.015;
uniform vec2 wind_dir = vec2(0.92, 0.39);
uniform float wind_strength : hint_range(0.0, 3.0) = 0.35;
uniform float wind_phase = 0.0;
uniform vec2 airlift_center = vec2(0.0);
uniform float airlift_strength = 0.0;

// Charred skeleton revealed ONLY during Phase 2 shedding (0.60..0.88) — ZERO double-vision
uniform float burn_progress : hint_range(0.0, 1.0) = 0.0;
uniform float smolder_amount : hint_range(0.0, 1.0) = 0.0;
uniform float burn_seed = 0.0;
uniform float burn_time = 0.0;
uniform vec2 ignition_uv = vec2(0.5, 0.92);
uniform vec2 spread_bias = vec2(0.0, -0.35);
uniform int char_anim_style = 0;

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
	// Style 2: gentle tremble of brittle charred branches in wind
	if (char_anim_style == 2) {
		disp += sin(burn_time * 7.5 + burn_seed * 4.0) * 1.4 * bend_mask;
	}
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
	if (burn_progress <= 0.60) {
		discard;
	}

	vec4 base = texture(TEXTURE, UV) * COLOR;
	if (base.a < 0.02) {
		discard;
	}

	float reveal = smoothstep(0.60, 0.88, burn_progress);
	if (reveal <= 0.01) {
		discard;
	}

	vec3 col = base.rgb;
	if (smolder_amount > 0.005) {
		float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
		float inside = smoothstep(0.08, 0.16, lum);
		vec2 seed_off = vec2(burn_seed * 1.31, burn_seed * 2.17);
		float n1 = value_noise(UV * 12.0 + seed_off);
		float n2 = value_noise(UV * 22.0 - seed_off * 0.7);
		float hot = smoothstep(0.58, 0.88, n1 * 0.65 + n2 * 0.35);

		float pulse = 0.50 + 0.50 * sin(burn_time * (2.2 + n1 * 2.8) + n2 * 14.0);
		if (char_anim_style == 0) {
			// Running ember wave climbing upward with wind
			float wave = 0.5 + 0.5 * sin(UV.y * 9.0 + burn_time * 3.2 + burn_seed);
			pulse *= mix(0.45, 1.25, wave);
		} else if (char_anim_style == 3) {
			// Deep slow glowing coals
			pulse = 0.45 + 0.55 * sin(burn_time * 1.6 + n1 * 8.0);
		}

		float ember = hot * pulse * smolder_amount * inside;
		vec3 ember_col = mix(vec3(0.75, 0.18, 0.04), vec3(1.0, 0.56, 0.14), pulse);
		col += ember_col * ember * 1.25;
	}

	COLOR = vec4(col, base.a * reveal);
}
