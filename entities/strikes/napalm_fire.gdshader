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
	float end_round = 1.0 - smoothstep(0.66, 1.0, dx + dy*dy*.32 + (edge_noise - 0.5)*.11);

	// Sweep ignition mask along UV.x with a bright leading flash.
	float sweep_edge = sweep * 1.12;
	float sweep_mask = 1.0 - smoothstep(sweep_edge - 0.14, sweep_edge, uv.x);
	float ignition_flash = (1.0 - smoothstep(0.0, 0.14, abs(uv.x - sweep_edge + 0.04))) * step(sweep, 0.995);

	float strip_y = dy + (edge_noise - 0.5) * 0.52;
	float scorch_mask = (1.0-smoothstep(0.35, 0.95, strip_y)) * end_round * sweep_mask;

	// Layer 1: dark charred scorch mark with glowing ember veins.
	float ember_noise = fbm(vec2(uv.x * 16.0 + seed_offset * 1.7, uv.y * 7.0));
	float ember_veins = smoothstep(0.56, 0.82, ember_noise) * scorch_mask;
	vec3 scorch_col = mix(vec3(0.06, 0.03, 0.02), vec3(0.95, 0.28, 0.04), ember_veins * (0.45 + 0.55 * intensity));
	float scorch_alpha = scorch_mask * mix(0.32, 0.72, intensity);

	// Layer 2: turbulent animated flames rising/flickering across the strip.
	// Rising sheets of hot gas with smaller tongues peeling upwind.
	float lift = .63 - uv.y;
	float curl = (edge_noise - .5) * (.8 + max(lift,0.) * 4.);
	vec2 flow = vec2(uv.x * 13. + seed_offset + curl - lift*2., uv.y*3. + t*2.7);
	float broad = fbm(flow);
	float detail = value_noise(flow*vec2(2.6,1.7)+vec2(0.,t*1.6));
	float flame_field = broad*.72 + detail*.28;
	float height = max(lift,0.)*1.52 + max(-lift,0.)*3.85;
	float heat = .81 - height + (flame_field-.5)*1.23 + ignition_flash*.26;
	heat *= end_round * sweep_mask * (.65 + intensity*.35);
	heat *= smoothstep(0.,.12,uv.y)*(1.-smoothstep(.85,1.,uv.y));
	heat = clamp(heat,0.,1.);

	vec3 c_dark = vec3(0.55, 0.08, 0.01);
	vec3 c_mid = vec3(1.0, 0.38, 0.04);
	vec3 c_hot = vec3(1.0, 0.82, 0.22);
	vec3 c_white = vec3(1.0, 0.96, 0.78);

	vec3 fire_col = mix(c_dark, c_mid, smoothstep(0.05, 0.38, heat));
	fire_col = mix(fire_col, c_hot, smoothstep(0.38, 0.70, heat));
	fire_col = mix(fire_col, c_white, smoothstep(0.81, 1.0, heat));

	float fire_alpha = smoothstep(0.08, 0.34, heat) * intensity;

	vec3 final_col = mix(scorch_col, fire_col, clamp(fire_alpha * 1.25, 0.0, 1.0));
	float final_alpha = clamp(max(scorch_alpha, fire_alpha), 0.0, 1.0);

	COLOR = vec4(final_col, final_alpha);
}
