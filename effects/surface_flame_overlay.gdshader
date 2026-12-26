shader_type canvas_item;
render_mode blend_add, unshaded;

// Wind sway (matching foliage_sway.gdshader & vegetation_burn.gdshader)
uniform float sway_speed : hint_range(0.1, 8.0) = 1.8;
uniform float sway_strength : hint_range(0.0, 20.0) = 3.5;
uniform float phase_scale : hint_range(0.001, 0.1) = 0.015;
uniform vec2 wind_dir = vec2(0.92, 0.39);
uniform float wind_strength : hint_range(0.0, 3.0) = 0.35;
uniform float wind_phase = 0.0;
uniform vec2 airlift_center = vec2(0.0);
uniform float airlift_strength = 0.0;

// Soft luminous flame tongues crawling along the trunk and sprite texture
uniform float burn_progress : hint_range(0.0, 1.0) = 0.0;
uniform float flame_intensity : hint_range(0.0, 1.0) = 1.0;
uniform vec2 ignition_uv = vec2(0.5, 0.92);
uniform vec2 spread_bias = vec2(0.0, -0.35);
uniform float burn_seed = 0.0;
uniform float burn_time = 0.0;
uniform float wind_lean = 0.0;
uniform float color_shift : hint_range(-1.0, 1.0) = 0.0;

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
		p = p * 2.05 + vec2(7.3, 19.1);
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
	if (flame_intensity <= 0.01) {
		discard;
	}

	// Sample silhouette at UV and slightly below so flames lick upward off branches/trunk
	float a0 = texture(TEXTURE, UV).a;
	float a1 = texture(TEXTURE, clamp(UV + vec2(-wind_lean * 0.03, 0.045), vec2(0.0), vec2(1.0))).a;
	float a2 = texture(TEXTURE, clamp(UV + vec2(-wind_lean * 0.06, 0.090), vec2(0.0), vec2(1.0))).a;
	float tex_mask = clamp(max(a0, max(a1 * 0.78, a2 * 0.50)), 0.0, 1.0);
	if (tex_mask <= 0.02) {
		discard;
	}

	// Matching burn_map so flames hug the advancing front
	vec2 seed_off = vec2(burn_seed * 1.73, burn_seed * 2.41);
	float n_map = fbm(UV * 6.0 + seed_off + vec2(0.0, burn_time * 0.04));
	vec2 rel = UV - ignition_uv;
	float dist_ign = length(rel * vec2(1.05, 0.82));
	float flow = dot(rel, spread_bias) * 0.22;
	float burn_map = clamp(dist_ign * 0.78 + flow + n_map * 0.36, 0.0, 1.0);

	float cut = clamp(burn_progress, 0.0, 1.0) * 1.24 - 0.08;
	float band = exp(-pow((burn_map - (cut + 0.02)) / 0.16, 2.0));
	if (band <= 0.02) {
		discard;
	}

	// Upward domain-warped flame texture crawling along the surface
	vec2 fuv = UV * 4.5 + seed_off + vec2(-wind_lean * 0.35 * (1.0 - UV.y), -burn_time * 2.4);
	vec2 warp = vec2(fbm(fuv), fbm(fuv + vec2(3.7, 1.9)));
	float fire = fbm(fuv * 1.15 + warp * 0.95 + vec2(0.0, -burn_time * 1.6));
	float intensity = fire * band * tex_mask * flame_intensity * 1.35;
	if (intensity <= 0.02) {
		discard;
	}

	vec3 red_col = mix(vec3(0.88, 0.18, 0.03), vec3(0.98, 0.34, 0.04), color_shift * 0.5 + 0.5);
	vec3 mid_col = mix(vec3(1.0, 0.44, 0.08), vec3(1.0, 0.64, 0.14), color_shift * 0.5 + 0.5);
	vec3 core_col = vec3(1.0, 0.90, 0.48);

	vec3 col = mix(red_col, mid_col, smoothstep(0.18, 0.58, intensity));
	col = mix(col, core_col, smoothstep(0.55, 0.95, intensity) * 0.75);

	float alpha = clamp(intensity * 0.92, 0.0, 1.0);
	COLOR = vec4(col * alpha, alpha);
}
