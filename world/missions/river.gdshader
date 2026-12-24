shader_type canvas_item;

uniform float moonlight=0.0;
uniform sampler2D water_tex : filter_linear_mipmap, repeat_enable;
uniform float flow_speed = 0.20;
uniform float uv_scale_x = 3.0;

void fragment() {
	vec2 scrolled_uv = vec2(UV.x * uv_scale_x - TIME * flow_speed * .28, UV.y);
	vec4 col = texture(water_tex, fract(scrolled_uv));
	float edge_dist = min(UV.y, 1.0 - UV.y);
	float wobble = sin(UV.x * 22.0 + TIME * 0.4) * 0.03 + sin(UV.x * 9.0) * 0.025;
	float alpha = smoothstep(0.03 + wobble, 0.18 + wobble, edge_dist);
	float r=sin(UV.y*80.+sin(UV.x*38.+TIME*.75)*1.5+TIME*.9);
	float broken=smoothstep(.22,.80,sin(UV.x*38.+TIME*.9)+.25*sin(UV.x*107.-TIME*.44));
	col.rgb+=(.018+moonlight*.14)*smoothstep(.94,.997,r)*broken*vec3(.76,.88,1.0);
	COLOR=vec4(col.rgb,alpha);
}
