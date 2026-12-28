shader_type canvas_item;
instance uniform float blend_step=1.;
instance uniform bool moving_surface=true;
uniform sampler2D flow_map : filter_linear, repeat_disable;
instance uniform vec2 grid_origin;
varying float tint_alpha;
vec2 current(vec4 data){
 return mix(data.rg,data.ba,blend_step)*2.-1.;
}
// Two crossfaded transport phases keep colour moving without a loop seam.
float pigment(vec2 p,vec2 v,float phase){
 vec2 q=p-v*phase*6.;
 return sin(q.x*1.17+q.y*.63+sin(q.y*1.15))*.48
       +sin(q.y*1.64-q.x*.71+sin(q.x*.68))*.34
       +sin(q.x*2.52+q.y*2.15)*.18;
}
void vertex(){
 tint_alpha=COLOR.a;
}
vec2 surface_at(vec4 field){
 return mix(field.rg,field.ba,blend_step);
}
void fragment(){
 vec2 d=TEXTURE_PIXEL_SIZE*.78;
 vec2 center=surface_at(texture(TEXTURE,UV));
 vec2 dx=vec2(d.x,0.);
 vec2 dy=vec2(0.,d.y);
 vec2 sides=surface_at(texture(TEXTURE,UV-dx))+surface_at(texture(TEXTURE,UV+dx))
           +surface_at(texture(TEXTURE,UV-dy))+surface_at(texture(TEXTURE,UV+dy));
 vec2 corners=surface_at(texture(TEXTURE,UV-dx-dy))+surface_at(texture(TEXTURE,UV+dx-dy))
             +surface_at(texture(TEXTURE,UV-dx+dy))+surface_at(texture(TEXTURE,UV+dx+dy));
 vec2 field=(center*4.+sides*2.+corners)/16.;
 float level=mix(center.y,field.y,.65);
 float depth=field.x;
 vec3 tone=mix(vec3(.54,.137,.084),vec3(.342,.066,.052),smoothstep(.08,.55,depth));
 tone=mix(tone,vec3(.118,.023,.034),smoothstep(.36,.86,depth));
 if(moving_surface && level>.34){
  // The flow map is already bilinearly filtered and temporally damped.
  // Avoid four redundant texture taps across every wet pixel.
  vec4 transport=texture(flow_map,UV);
  vec2 v=current(transport);
  float speed=length(v);
  if(speed>.015){
   vec2 world=UV/TEXTURE_PIXEL_SIZE+grid_origin;
   float t=fract(TIME*1.24);
   float t2=fract(t+.5);
   float value=mix(pigment(world,v,t2),pigment(world,v,t),1.-abs(2.*t-1.));
   float strength=smoothstep(.018,.19,speed)*smoothstep(.34,.66,level);
   tone+=vec3(.155,.047,.029)*strength*value;
  }
 }
 tone=mix(vec3(.155,.065,.049),tone,smoothstep(.26,.46,level));
 COLOR=vec4(tone,smoothstep(.17,.33,level)*tint_alpha);
}
