shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://effects/crowd_actor_flame_math.gdshaderinc"
// Eight shared phases, once per frame for the whole visible crowd.
const vec2 TILE=vec2(42.,58.);
const vec2 FRAME_SIZE=vec2(40.,56.);
const vec2 FIELD_SIZE=vec2(336.,58.);
void fragment(){
 vec2 px=UV*FIELD_SIZE;
 float phase=floor(px.x/TILE.x);
 vec2 p=vec2(mod(px.x,TILE.x),px.y);
 vec2 uv=clamp((p-vec2(1.0))/FRAME_SIZE,vec2(.5)/FRAME_SIZE,vec2(1.)-vec2(.5)/FRAME_SIZE);
 COLOR=crowd_fire_color(uv,TIME*5.0+phase*4.5,1.0);
}