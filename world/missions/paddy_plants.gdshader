shader_type canvas_item;
varying vec2 tile_uv;
void vertex(){
	vec2 local_uv=UV;
	// Root stays planted, only the upper foliage sways slightly.
	float sway_mask=1.-local_uv.y;
	VERTEX.x+=sin(TIME*1.35+INSTANCE_CUSTOM.b*6.28)*(sway_mask*sway_mask)*.40;
	UV=local_uv*.5+INSTANCE_CUSTOM.rg*.5;
}
