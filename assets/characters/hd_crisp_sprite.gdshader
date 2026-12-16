shader_type canvas_item;

varying vec4 v_color;

void vertex() {
	v_color = COLOR;
}

void fragment() {
	vec2 tex_size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 texel = UV * tex_size;
	vec2 fw = max(fwidth(texel), vec2(1e-5));
	vec2 tx = texel - 0.5;
	vec2 t_sharp = clamp((fract(tx) - 0.5) / fw + 0.5, vec2(0.0), vec2(1.0));
	vec2 sharp_uv = (floor(tx) + 0.5 + t_sharp) * TEXTURE_PIXEL_SIZE;
	COLOR = texture(TEXTURE, sharp_uv) * v_color;
}
