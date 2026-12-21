shader_type canvas_item;

uniform sampler2D splat_tex : filter_linear, repeat_disable;
uniform sampler2D detail_tex : filter_linear, repeat_disable;
uniform sampler2D tex_grass : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_mud : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_moss : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_silt : filter_linear_mipmap, repeat_enable;
uniform vec2 tile_repeat = vec2(12.0, 12.0);
uniform vec3 biome_tint = vec3(1.0, 1.0, 1.0);

void fragment() {
	vec2 tuv = fract(UV * tile_repeat);
	vec4 s = texture(splat_tex, UV);
	float wsum = max(s.r + s.g + s.b + s.a, 0.0001);
	s /= wsum;

	vec3 col = texture(tex_grass, tuv).rgb * s.r
		+ texture(tex_mud, tuv).rgb * s.g
		+ texture(tex_moss, tuv).rgb * s.b
		+ texture(tex_silt, tuv).rgb * s.a;

	float d = texture(detail_tex, UV).r;
	col *= mix(0.88, 1.12, d);
	col *= biome_tint;

	COLOR = vec4(col, 1.0);
}
