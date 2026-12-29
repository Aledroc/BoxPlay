shader_type canvas_item;

uniform float sway_speed : hint_range(0.1, 8.0) = 1.8;
uniform float sway_strength : hint_range(0.0, 20.0) = 3.5;
uniform float phase_scale : hint_range(0.001, 0.1) = 0.015;
uniform vec2 wind_dir = vec2(0.92, 0.39);
uniform float wind_strength : hint_range(0.0, 3.0) = 0.35;
uniform float wind_phase = 0.0;
uniform float uv_height = 1.0;
uniform vec2 airlift_center = vec2(0.0);
uniform float airlift_strength = 0.0;

float plant_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	// One persistent phase per actual plant, not per vertex. Coherent slow
	// waves travel downwind, while the crown has its own softer oscillation.
	vec2 anchor = MODEL_MATRIX[3].xy;
	float seed = plant_hash(floor(anchor * 0.25));
	float flex = mix(0.75, 1.25, plant_hash(floor(anchor * 0.25) + vec2(19.0, 37.0)));
	float mask = clamp(1.0 - UV.y / max(uv_height, 0.001), 0.0, 1.0);
	float bend = pow(mask, 1.75);
	vec2 wdir = normalize(wind_dir + vec2(0.0001, 0.0));
	vec2 crosswind = vec2(-wdir.y, wdir.x);
	float travel = dot(anchor, wdir) * phase_scale;
	float cross_phase = dot(anchor, crosswind) * phase_scale;
	float clock = TIME;
	float slow = sin(clock * 0.43 + wind_phase * 0.015 - travel * 0.34 + 0.8 * sin(cross_phase * 0.31));
	float secondary = sin(clock * 0.69 - travel * 0.19 + cross_phase * 0.22);
	float gust = smoothstep(-0.75, 0.80, slow * 0.72 + secondary * 0.28);
	float local_strength = wind_strength * mix(0.68, 1.30, gust);
	float phase = clock * sway_speed * mix(0.76, 1.15, seed) - travel * 0.56 + seed * 6.2831853;
	float wave = sin(phase) * 0.57 + sin(phase * 1.57 + seed * 3.4) * 0.19;
	float lean = sway_strength * flex * local_strength * (0.66 + gust * 0.52);
	float oscillation = sway_strength * flex * local_strength * wave * 0.62;
	float flutter = sin(clock * 3.6 + seed * 11.9 + travel) * clamp(local_strength - 0.40, 0.0, 1.1) * sway_strength * 0.10;
	vec2 displacement = wdir * (lean + oscillation + flutter) + crosswind * (oscillation * 0.13);
	displacement.y *= 0.44;
	displacement.y += lean * 0.06;
	// Rotor wash remains local and smooth through its centre.
	vec2 radial = anchor - airlift_center;
	float dist = length(radial);
	float rotor = airlift_strength * (1.0 - smoothstep(35.0, 215.0, dist));
	vec2 away = radial / max(dist, 24.0);
	float ripple = 0.80 + 0.20 * sin(clock * 6.1 + seed * 6.28);
	displacement += away * rotor * ripple * 7.0;
	displacement.y += rotor * ripple * 2.7;
	// Convert the world-space bend into local coordinates, including
	// horizontally mirrored plants. Avoid degeneracy on removed instances.
	vec2 bx = MODEL_MATRIX[0].xy;
	vec2 by = MODEL_MATRIX[1].xy;
	float det = bx.x * by.y - bx.y * by.x;
	if (abs(det) > 0.0002) {
		VERTEX += vec2(by.y * displacement.x - by.x * displacement.y,
			-bx.y * displacement.x + bx.x * displacement.y) * bend / det;
	}
}
