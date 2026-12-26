shader_type canvas_item;
#include "res://world/missions/surface_relief.gdshaderinc"
uniform sampler2D mud_tex : filter_linear_mipmap,repeat_enable;
uniform sampler2D silt_tex : filter_linear_mipmap,repeat_enable;
varying vec2 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
	// The same already-approved terrain tiles as the main ground shader.
	// Vertex alpha is retained for the feathered margin into the grass.
	vec3 mud=texture(mud_tex,world/175.).rgb;
	vec3 silt=texture(silt_tex,world/220.).rgb;
	vec3 earth=mix(mud,silt,.26)*vec3(.92,.97,.78);
	float variation=.86+.14*sin(world.x*.025+sin(world.y*.031)*1.3);
	COLOR=vec4(ground_relief(mix(COLOR.rgb,earth*.92,.48),world,0.90),COLOR.a*variation);
}
