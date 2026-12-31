shader_type canvas_item;
render_mode unshaded;
#include "res://effects/crowd_actor_flame_math.gdshaderinc"
// All cheap flames keep their existing sprite and painter order. One shared
// GPU-generated atlas substitutes two filtered samples for repeated trig.
varying flat vec2 flame_data;
void vertex(){flame_data=INSTANCE_CUSTOM.xy;}
uniform sampler2D baked_flames : filter_linear, repeat_disable;
uniform bool baked_ready=false;
const float PHASE_PERIOD=314.1592653589793;
const float FRAME_COUNT=1885.0;
const vec2 TILE=vec2(42.0,58.0);
const vec2 FRAME_SIZE=vec2(40.0,56.0);
const float COLUMNS=48.0;
const vec2 ATLAS_SIZE=vec2(2016.0,2320.0);

vec2 atlas_uv(float frame,vec2 uv){
 vec2 tile=vec2(mod(frame,COLUMNS),floor(frame/COLUMNS));
 return (tile*TILE+vec2(1.0)+clamp(uv,vec2(0.0),vec2(1.0))*FRAME_SIZE)/ATLAS_SIZE;
}
void fragment(){
 float t=TIME*5.0+flame_data.x;
 float strength=flame_data.y;
 // QuadMesh's vertical UV axis is opposite ColorRect in 2D.
 vec2 local_uv=vec2(UV.x,1.0-UV.y);
 if(baked_ready){
  float phase=fract(t/PHASE_PERIOD)*FRAME_COUNT;
  float f=floor(phase);
  vec4 a=texture(baked_flames,atlas_uv(f,local_uv));
  vec4 b=texture(baked_flames,atlas_uv(mod(f+1.0,FRAME_COUNT),local_uv));
  COLOR=mix(a,b,fract(phase));
  COLOR.a*=strength;
 }else{COLOR=crowd_fire_color(local_uv,t,strength);}
}
