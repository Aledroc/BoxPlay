shader_type canvas_item;

uniform float moonlight=0.0;
uniform sampler2D water_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 water_tint : source_color = vec4(0.85, 0.92, 0.88, 1.0);
uniform float ripple_speed = 0.035;
uniform float tile_size = 220.0;

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = v_world_pos / tile_size + vec2(sin(TIME * 0.7 + v_world_pos.y * 0.01) * 0.012, TIME * ripple_speed);
	vec4 tex_col = texture(water_tex, fract(uv));
	float ripple=sin(v_world_pos.y*.21 + sin(v_world_pos.x*.034+TIME*.9)*1.7+TIME*.9);
	float broken=smoothstep(.22,.80,sin(v_world_pos.x*.042+TIME*.8)+.24*sin(v_world_pos.x*.096-TIME*.44));
	tex_col.rgb += (0.018+moonlight*.14)*smoothstep(.94,.997,ripple)*broken*vec3(.76,.88,1.0);
	COLOR = tex_col * water_tint * COLOR;
}
