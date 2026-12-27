shader_type canvas_item;
render_mode unshaded;

uniform vec4 region;
uniform float age;
uniform float seed;
uniform bool full_frame;
uniform bool sleeve;
#include "res://effects/camp_fire.gdshaderinc"
void fragment(){
 vec4 art=texture(TEXTURE,UV);
 if(art.a<.05) discard;
 vec2 p=(UV-region.xy)/region.zw;
 if(full_frame)p=(p-vec2(.365,.335))/vec2(.39,.305);
 vec4 fire=camp_fire(p,age,.82*smoothstep(0.,.2,age),.12,seed,.75,1.12,0.,.09);
 COLOR=vec4(fire.rgb,fire.a*art.a*(sleeve?.74:.92));
}
