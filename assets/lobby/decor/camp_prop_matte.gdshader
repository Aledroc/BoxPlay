shader_type canvas_item;
// Slightly compress painted cream highlights; dark contours and medium
// olive/wood planes keep their existing color and shape. Local game light
// still reaches the item through the standard CanvasItem lighting path.
void fragment(){
	vec4 c=COLOR;
	float peak=max(c.r,max(c.g,c.b));
	c.rgb*=1.0-.135*smoothstep(.50,.96,peak);
	COLOR=c;
}
