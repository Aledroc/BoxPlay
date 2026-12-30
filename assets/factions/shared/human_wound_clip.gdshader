shader_type canvas_item;
// Pure presentation: a wound mark cannot render over transparent clothing.
uniform sampler2D part_silhouette : filter_linear, repeat_disable;
void fragment() {
	COLOR.a *= texture(part_silhouette, UV).a;
}
