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
	vec2 warp = vec2(sin(UV.y*26.0 + sin(UV.x*31.0)*1.1),sin(UV.x*24.0 + sin(UV.y*28.0)*1.2))*0.095;
	vec2 tuv = fract(UV * tile_repeat + warp);
	vec4 s = texture(splat_tex, UV);
	float wsum = max(s.r + s.g + s.b + s.a, 0.0001);
	s /= wsum;
	s = pow(s,vec4(1.7));
	s /= max(dot(s,vec4(1.0)),0.0001);

	// Secondary rotated and smaller sampling suppresses the apparent repeat.
	vec2 uv2=fract(mat2(vec2(.82,.57),vec2(-.57,.82))*(UV*tile_repeat*1.83)+warp*.68);
	vec3 col = mix(texture(tex_grass, tuv).rgb,texture(tex_grass,uv2).rgb,.39) * s.r
		+ mix(texture(tex_mud, tuv).rgb,texture(tex_mud,uv2).rgb,.39) * s.g
		+ mix(texture(tex_moss, tuv).rgb,texture(tex_moss,uv2).rgb,.39) * s.b
		+ mix(texture(tex_silt, tuv).rgb,texture(tex_silt,uv2).rgb,.39) * s.a;

	float d = texture(detail_tex, UV).r;
	col *= mix(0.94, 1.06, d);
	col *= biome_tint;

	COLOR = vec4(col, 1.0);
}
