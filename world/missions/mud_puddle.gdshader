shader_type canvas_item;

uniform float seed_offset = 0.0;
uniform float edge_softness = 0.14;
uniform float ripple_speed = 0.55;
uniform float ripple_strength = 0.012;
uniform vec4 rim_tint : source_color = vec4(0.16, 0.12, 0.07, 1.0);
uniform vec4 core_tint : source_color = vec4(0.24, 0.19, 0.11, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered) * 2.0;
	float angle = atan(centered.y, centered.x);

	// Organic irregular puddle edge
	float lobe =
		0.08 * sin(angle * 3.0 + seed_offset) +
		0.05 * cos(angle * 5.0 - seed_offset * 1.7) +
		0.035 * sin(angle * 8.0 + seed_offset * 2.3);
	float edge_r = 0.86 + lobe;
	float alpha = 1.0 - smoothstep(edge_r - edge_softness, edge_r + 0.02, dist);
	if (alpha <= 0.0) {
		discard;
	}

	// Subtle slow swirl/ripple inside the puddle
	float inner_mask = 1.0 - smoothstep(0.0, edge_r, dist);
	float wave = sin(dist * 14.0 - TIME * ripple_speed * 2.4 + seed_offset) * ripple_strength * inner_mask;
	vec2 dir = dist > 0.001 ? centered / dist : vec2(0.0);
	vec2 uv = clamp(UV + dir * wave, vec2(0.0), vec2(1.0));

	vec4 tex_col = texture(TEXTURE, uv);

	// Darken inner core for depth and blend muddy rim
	float depth = smoothstep(0.15, edge_r, dist);
	vec3 base_col = mix(tex_col.rgb * vec3(0.72, 0.68, 0.60), tex_col.rgb, depth);
	base_col = mix(base_col, core_tint.rgb, (1.0 - depth) * 0.25);
	base_col = mix(base_col, rim_tint.rgb, smoothstep(edge_r - 0.18, edge_r, dist) * 0.55);

	// Subtle wet specular sheen
	float sheen_wave = sin(angle * 2.0 + dist * 9.0 - TIME * ripple_speed * 1.5 + seed_offset);
	float sheen = smoothstep(0.82, 0.99, sheen_wave) * inner_mask * 0.14;
	base_col += vec3(0.45, 0.42, 0.34) * sheen;

	COLOR = vec4(base_col, alpha * tex_col.a * 0.94);
}
