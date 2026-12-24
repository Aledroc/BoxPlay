shader_type canvas_item;
uniform vec2 cast_dir=vec2(0.86,0.43);
uniform float cast_length=0.6;
uniform float shadow_strength=1.0;
varying vec4 tint;
void vertex(){
	tint=COLOR;
	vec2 facing=normalize(cast_dir);
	vec2 perpendicular=vec2(facing.y,-facing.x);
	// The mesh's lateral width remains fixed; its near-ground extension
	// follows the current sun/moon, independent of plant facing.
	VERTEX=perpendicular*VERTEX.x+facing*VERTEX.y*cast_length;
}
void fragment(){
	vec4 texel=texture(TEXTURE,UV);
	COLOR=vec4(texel.rgb*tint.rgb,tint.a*texel.a*shadow_strength);
}
