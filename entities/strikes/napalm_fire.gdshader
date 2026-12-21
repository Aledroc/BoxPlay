shader_type canvas_item;
render_mode blend_mix;

uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform float sweep : hint_range(0.0, 1.0) = 1.0;
uniform float seed_offset = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * value_noise(p);
		p = p * 2.03 + vec2(13.7, 7.1);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// Soft capsule/elliptical falloff along strip length (UV.x) and width (UV.y).
	float dx = abs(uv.x - 0.5) * 2.0;
	float dy = abs(uv.y - 0.5) * 2.0;

	// Ragged animated noise to break up straight edges.
	vec2 warp_uv = vec2(uv.x * 11.0 + seed_offset, uv.y * 4.5 - t * 1.4);
	float edge_noise = fbm(warp_uv);
	float end_round = smoothstep(1.0, 0.72, dx + (edge_noise - 0.5) * 0.14);

	// Sweep ignition mask along UV.x with a bright leading flash.
	float sweep_edge = sweep * 1.12;
	float sweep_mask = smoothstep(sweep_edge, sweep_edge - 0.14, uv.x);
	float ignition_flash = smoothstep(0.14, 0.0, abs(uv.x - sweep_edge + 0.04)) * step(sweep, 0.995);

	float strip_y = dy + (edge_noise - 0.5) * 0.52;
	float scorch_mask = smoothstep(0.95, 0.35, strip_y) * end_round * sweep_mask;

	// Layer 1: dark charred scorch mark with glowing ember veins.
	float ember_noise = fbm(vec2(uv.x * 16.0 + seed_offset * 1.7, uv.y * 7.0));
	float ember_veins = smoothstep(0.56, 0.82, ember_noise) * scorch_mask;
	vec3 scorch_col = mix(vec3(0.06, 0.03, 0.02), vec3(0.95, 0.28, 0.04), ember_veins * (0.45 + 0.55 * intensity));
	float scorch_alpha = scorch_mask * mix(0.32, 0.72, intensity);

	// Layer 2: turbulent animated flames rising/flickering across the strip.
	vec2 flame_uv1 = vec2(uv.x * 14.0 + seed_offset, uv.y * 5.0 - t * 3.8);
	vec2 flame_uv2 = vec2(uv.x * 22.0 - seed_offset * 0.5, uv.y * 8.0 + t * 2.2);
	float n1 = fbm(flame_uv1);
	float n2 = fbm(flame_uv2);
	float flame_field = (n1 * 0.65 + n2 * 0.35);

	// Flames are hottest near the center line and ragged outward.
	float core_shape = (1.0 - smoothstep(0.0, 0.88, strip_y * mix(1.28, 0.92, intensity))) * end_round * sweep_mask;
	float heat = clamp((core_shape * 1.15 + flame_field * 0.62 - 0.36) * (0.55 + 0.65 * intensity) + ignition_flash * 0.6, 0.0, 1.0);

	vec3 c_dark = vec3(0.55, 0.08, 0.01);
	vec3 c_mid = vec3(1.0, 0.38, 0.04);
	vec3 c_hot = vec3(1.0, 0.82, 0.22);
	vec3 c_white = vec3(1.0, 0.96, 0.78);

	vec3 fire_col = mix(c_dark, c_mid, smoothstep(0.05, 0.38, heat));
	fire_col = mix(fire_col, c_hot, smoothstep(0.38, 0.70, heat));
	fire_col = mix(fire_col, c_white, smoothstep(0.75, 0.98, heat));

	float fire_alpha = smoothstep(0.08, 0.34, heat) * intensity;

	vec3 final_col = mix(scorch_col, fire_col, clamp(fire_alpha * 1.25, 0.0, 1.0));
	float final_alpha = clamp(max(scorch_alpha, fire_alpha), 0.0, 1.0);

	COLOR = vec4(final_col, final_alpha);
}
