shader_type canvas_item;
// One continuous wide painting is already composed through the sides of
// the playable clearing. Only the extreme horizontal texture edge blends
// into distant extra canopy on unusually wide displays, never the camp.
void fragment(){
	vec4 base=COLOR;
	float edge=min(UV.x,1.0-UV.x);
	base.a*=smoothstep(.0,.018,edge);
	COLOR=base;
}
