shader_type canvas_item;
uniform vec2 wind_dir = vec2(0.92, 0.39);
uniform float wind_strength : hint_range(0.0, 3.0) = 0.35;
uniform float wind_phase = 0.0;
varying vec2 tile_uv;
void vertex(){
	vec2 local_uv=UV;
	// Root stays planted, only the upper foliage sways with the biome wind.
	float sway_mask=1.-local_uv.y;
	vec2 wdir=normalize(wind_dir+vec2(0.0001,0.0));
	float bend=sin(wind_phase*0.85+INSTANCE_CUSTOM.b*6.28)*(0.55+wind_strength*1.25);
	VERTEX.x+=wdir.x*(sway_mask*sway_mask)*(bend*1.8+wind_strength*0.95)*0.95;
	VERTEX.y+=wdir.y*(sway_mask*sway_mask)*bend*0.24;
	UV=local_uv*.5+INSTANCE_CUSTOM.rg*.5;
}
