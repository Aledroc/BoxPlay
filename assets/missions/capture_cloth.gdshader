shader_type canvas_item;
// The approved banner painting is independently moved up the wooden mast.
// Interior UV motion gives its outer fabric a light, continuous wind ripple.
uniform float wind_phase = 0.0;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec2 uv = UV;
	float free_edge = smoothstep(0.365, 0.79, uv.x);
	uv.y += sin(uv.x * 17.0 - TIME * 3.8 + wind_phase) * 0.016 * free_edge;
	uv.y += sin(uv.x * 31.0 - TIME * 5.2 + wind_phase) * 0.004 * free_edge;
	COLOR = texture(TEXTURE, uv) * tint;
}
