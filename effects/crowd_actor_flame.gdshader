shader_type canvas_item;
render_mode unshaded;
#include "res://effects/crowd_actor_flame_math.gdshaderinc"
instance uniform float fire_seed=0.0;
instance uniform float strength : hint_range(0,1)=1.0;
uniform sampler2D flame_field : filter_linear, repeat_disable;
uniform bool field_ready=false;
void fragment(){
 if(field_ready){
  float phase=clamp(floor(fire_seed/4.5+.5),0.,7.);
  vec2 coord=(vec2(phase*42.,0.)+vec2(1.)+clamp(UV,vec2(0.),vec2(1.))*vec2(40.,56.))/vec2(336.,58.);
  COLOR=texture(flame_field,coord);
  COLOR.a*=strength;
 }else{COLOR=crowd_fire_color(UV,TIME*5.0+fire_seed,strength);}
}