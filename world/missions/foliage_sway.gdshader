shader_type canvas_item;

uniform float sway_speed : hint_range(0.1, 8.0) = 1.8;
uniform float sway_strength : hint_range(0.0, 20.0) = 3.5;
uniform float phase_scale : hint_range(0.001, 0.1) = 0.015;
uniform vec2 wind_dir = vec2(0.92, 0.39);
uniform float wind_strength : hint_range(0.0, 3.0) = 0.35;
uniform float wind_phase = 0.0;
uniform vec2 airlift_center = vec2(0.0);
uniform float airlift_strength = 0.0;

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
	float local_wind=airlift_strength*(1.0-smoothstep(35.0,215.0,distance(world_pos,airlift_center)));
	float side=sign(world_pos.x-airlift_center.x);
	float flutter=0.76+0.24*sin(TIME*9.0+world_pos.y*0.08);
	float scale_x=max(length(MODEL_MATRIX[0].xy),0.015);
	VERTEX.x += side*local_wind*flutter*7.0*bend_mask/scale_x;
	VERTEX.y += local_wind*flutter*2.7*bend_mask/max(length(MODEL_MATRIX[1].xy),0.015);
}
