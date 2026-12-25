shader_type canvas_item;

uniform float sway_speed : hint_range(0.1, 8.0) = 1.8;
uniform float sway_strength : hint_range(0.0, 20.0) = 3.5;
uniform float phase_scale : hint_range(0.001, 0.1) = 0.015;
uniform vec2 airlift_center = vec2(0.0);
uniform float airlift_strength = 0.0;

void vertex() {
	vec2 world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float mask = clamp(1.0 - UV.y, 0.0, 1.0);
	float wave = sin(TIME * sway_speed + world_pos.x * phase_scale + world_pos.y * phase_scale * 0.7);
	VERTEX.x += wave * sway_strength * mask * mask;
	float local_wind=airlift_strength*(1.0-smoothstep(35.0,215.0,distance(world_pos,airlift_center)));
	float side=sign(world_pos.x-airlift_center.x);
	float flutter=0.76+0.24*sin(TIME*9.0+world_pos.y*0.08);
	float scale_x=max(length(MODEL_MATRIX[0].xy),0.015);
	VERTEX.x += side*local_wind*flutter*7.0*mask*mask/scale_x;
	VERTEX.y += local_wind*flutter*2.7*mask*mask/max(length(MODEL_MATRIX[1].xy),0.015);
}
