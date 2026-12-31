shader_type canvas_item;
render_mode unshaded;
// One shared 336x58 animated field for all cheap burning actors.
// GPU instance data carries the phase bucket and ignition strength only.
uniform sampler2D flame_field : filter_linear, repeat_disable;
varying flat vec2 flame_data;
void vertex(){flame_data=INSTANCE_CUSTOM.xy;}
void fragment(){
 vec2 uv=vec2(UV.x,1.0-UV.y);
 float phase=clamp(floor(flame_data.x+.5),0.,7.);
 vec2 coord=(vec2(phase*42.,0.)+vec2(1.)+clamp(uv,vec2(0.),vec2(1.))*vec2(40.,56.))/vec2(336.,58.);
 COLOR=texture(flame_field,coord);
 COLOR.a*=flame_data.y;
}