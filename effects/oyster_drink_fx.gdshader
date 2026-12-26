shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float sway_amp : hint_range(0.0, 1.0) = 0.0;
uniform float double_vision : hint_range(0.0, 1.0) = 0.0;
uniform float chroma : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint_color : source_color = vec3(0.95, 0.72, 0.32);
uniform float tint_strength : hint_range(0.0, 0.6) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;

void fragment() {
	if (intensity <= 0.001) {
		discard;
	}
	vec2 uv = SCREEN_UV;
	vec2 wave = vec2(
		sin(uv.y * 8.0 + time_sec * 2.4) * 0.008,
		cos(uv.x * 6.0 + time_sec * 1.9) * 0.005
	) * sway_amp * intensity;
	vec2 base_uv = clamp(uv + wave, vec2(0.001), vec2(0.999));

	float ca = chroma * intensity * 0.008;
	vec3 col;
	col.r = texture(screen_tex, clamp(base_uv + vec2(ca, 0.0), vec2(0.001), vec2(0.999))).r;
	col.g = texture(screen_tex, base_uv).g;
	col.b = texture(screen_tex, clamp(base_uv - vec2(ca, 0.0), vec2(0.001), vec2(0.999))).b;

	float dv = double_vision * intensity;
	if (dv > 0.002) {
		vec2 ghost_off = vec2(sin(time_sec * 1.6) * 0.016, cos(time_sec * 1.1) * 0.006) * dv;
		vec3 ghost = texture(screen_tex, clamp(base_uv + ghost_off, vec2(0.001), vec2(0.999))).rgb;
		col = mix(col, ghost, clamp(dv * 0.38, 0.0, 0.42));
	}

	col = mix(col, col * (0.75 + tint_color * 0.65), tint_strength * intensity);

	vec2 d = uv - vec2(0.5);
	float vig = smoothstep(0.32, 0.86, length(d));
	col *= 1.0 - vig * vignette * intensity * 0.62;

	COLOR = vec4(col, clamp(intensity * 0.96, 0.0, 1.0));
}
