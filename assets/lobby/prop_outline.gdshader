shader_type canvas_item;

// Selection outline for an interactive prop. The glow is traced along the
// silhouette of the sprite from all eight directions, and it is drawn on top
// of the anti-aliased edge, so the prop reads as outlined from every side.

uniform vec4 outline_color : source_color = vec4(1.0, 0.85, 0.30, 1.0);
uniform float outline_px : hint_range(0.0, 8.0) = 2.5;
uniform float sprite_scale : hint_range(0.001, 1.0) = 0.06;
uniform float enabled : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float peak=max(c.r,max(c.g,c.b));
	c.rgb*=1.0-.135*smoothstep(.50,.96,peak);
	vec2 texel = 1.0 / vec2(textureSize(TEXTURE, 0));
	float reach = max(1.0, outline_px / max(sprite_scale, 0.0001));
	float step_texels = reach / 8.0;
	float neighbour = 0.0;
	if (enabled > 0.001) {
	for (int i = 1; i <= 8; i++) {
		float fi = float(i);
		vec2 o = fi * step_texels * texel;
		neighbour = max(neighbour, texture(TEXTURE, UV + vec2(o.x, 0.0)).a);
		neighbour = max(neighbour, texture(TEXTURE, UV - vec2(o.x, 0.0)).a);
		neighbour = max(neighbour, texture(TEXTURE, UV + vec2(0.0, o.y)).a);
		neighbour = max(neighbour, texture(TEXTURE, UV - vec2(0.0, o.y)).a);
		neighbour = max(neighbour, texture(TEXTURE, UV + o).a);
		neighbour = max(neighbour, texture(TEXTURE, UV - o).a);
		neighbour = max(neighbour, texture(TEXTURE, UV + vec2(o.x, -o.y)).a);
		neighbour = max(neighbour, texture(TEXTURE, UV + vec2(-o.x, o.y)).a);
	}
	}
	// 0 inside the prop, positive on its edge and just outside it.
	float edge = clamp(neighbour - c.a, 0.0, 1.0);
	float m = edge * enabled;
	COLOR = vec4(mix(c.rgb, outline_color.rgb, m), max(c.a, m * outline_color.a));
}
