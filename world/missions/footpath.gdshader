shader_type canvas_item;
#include "res://world/missions/surface_relief.gdshaderinc"
uniform vec3 road_tint=vec3(1.);
varying vec2 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
 float fine=soil_tone(world*.091);
 float broad=soil_tone(world*.023);
 float edge=min(UV.y,1.-UV.y);
 float rag=.025+(fine-.5)*.15+(broad-.5)*.12;
 float alpha=smoothstep(rag,rag+.19,edge)*mix(.64,.98,smoothstep(.15,.83,broad));
 vec3 earth=mix(vec3(.39,.30,.18),vec3(.61,.48,.28),smoothstep(.20,.75,broad));
 earth=mix(earth,vec3(.58,.47,.29),fine*.16);
 COLOR=vec4(ground_relief(earth*road_tint,world,1.03),alpha);
}
