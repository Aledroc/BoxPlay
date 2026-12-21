shader_type canvas_item;

uniform float sway_speed : hint_range(0.1, 8.0) = 1.8;
uniform float sway_strength : hint_range(0.0, 20.0) = 3.5;
uniform float phase_scale : hint_range(0.001, 0.1) = 0.015;

void vertex() {
	vec2 world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float mask = clamp(1.0 - UV.y, 0.0, 1.0);
	float wave = sin(TIME * sway_speed + world_pos.x * phase_scale + world_pos.y * phase_scale * 0.7);
	VERTEX.x += wave * sway_strength * mask * mask;
}
