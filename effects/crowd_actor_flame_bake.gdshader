shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://effects/crowd_actor_flame_math.gdshaderinc"
const float PHASE_PERIOD=314.1592653589793;
const float FRAME_COUNT=1885.0;
const vec2 TILE=vec2(42.0,58.0);
const vec2 FRAME_SIZE=vec2(40.0,56.0);
const float COLUMNS=48.0;
const vec2 ATLAS_SIZE=vec2(2016.0,2320.0);

void fragment(){
 vec2 pixel=UV*ATLAS_SIZE;
 vec2 tile=floor(pixel/TILE);
 float frame=tile.x+tile.y*COLUMNS;
 vec2 inside=clamp((pixel-tile*TILE-vec2(1.0))/FRAME_SIZE,vec2(.5)/FRAME_SIZE,vec2(1.0)-vec2(.5)/FRAME_SIZE);
 if(frame>=FRAME_COUNT){COLOR=vec4(0.0);}else{COLOR=crowd_fire_color(inside,frame*PHASE_PERIOD/FRAME_COUNT,1.0);}
}
