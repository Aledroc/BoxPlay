shader_type canvas_item;
// One continuous world-space lighting field across the individual painted
// sprite parts. Keep inks opaque and dark; only the painted planes change.
// Shared sky-only material reads one exact actor field per vertex.
// Actor slots are constant on each limb; no geometry or depth changes.
uniform bool crowd_field_enabled = false;
uniform sampler2D crowd_fields : filter_nearest, repeat_disable;
instance uniform int crowd_field_slot = 0;
varying vec4 actor_field;
uniform vec2 art_center = vec2(0.0);
uniform vec2 art_half_extent = vec2(15.0, 20.0);
uniform vec2 sky_source = vec2(-1.0, 0.0);
uniform float sky_strength = 0.26;
uniform vec2 local_source = vec2(0.0);
uniform float local_strength = 0.0;
uniform float matte_strength = 0.0;
// Presentation-only world-space clipping while an infected rises out of soil.
uniform float ground_reveal = 0.0;
uniform float ground_reveal_line = 0.0;
uniform vec2 airlift_center = vec2(0.0);
uniform float airlift_strength = 0.0;
uniform sampler2D beam_texture;
uniform vec3 beam_uv_x=vec3(0.0);
uniform vec3 beam_uv_y=vec3(0.0);
uniform float beam_energy=0.0;
float beam_at(vec2 p){
 vec2 uv=vec2(dot(beam_uv_x.xy,p)+beam_uv_x.z,dot(beam_uv_y.xy,p)+beam_uv_y.z);
 if(beam_energy<=0.0||uv.x<0.0||uv.y<0.0||uv.x>=1.0||uv.y>=1.0){return 0.0;}
 return smoothstep(0.012,0.30,texture(beam_texture,uv).a*beam_energy);
}
instance uniform vec4 wound_rect = vec4(0.0);
instance uniform vec4 wound = vec4(0.0);
uniform sampler2DArray surface_pages : filter_nearest, repeat_disable;
// A cold scorch field depends only on UV and one of five authored part phases.
// This small grayscale atlas is a static precomputation, not a new mask.
uniform sampler2D scorch_field_lut : filter_linear, repeat_disable;
uniform bool scorch_lut_enabled = false;
instance uniform int surface_slot = -1;
instance uniform vec2 anatomy = vec2(0.0);
instance uniform float heat = 0.0;
instance uniform float jaw_cut = 0.0;
varying vec2 local_pixel;
varying vec2 world_point;
void vertex(){
 actor_field = vec4(art_center,art_half_extent);
 if(crowd_field_enabled) {
  actor_field=texelFetch(crowd_fields,ivec2(crowd_field_slot,0),0);
 }
 local_pixel=VERTEX;
 world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
 float mask=clamp(1.0-UV.y,0.0,1.0);
 float breeze=airlift_strength*(1.0-smoothstep(35.0,215.0,distance(world_point,airlift_center)));
 float side=sign(world_point.x-airlift_center.x);
 float flutter=0.76+0.24*sin(TIME*9.0+world_point.y*0.08);
 VERTEX.x+=side*breeze*flutter*7.0*mask*mask/max(length(MODEL_MATRIX[0].xy),0.015);
 VERTEX.y+=breeze*flutter*2.7*mask*mask/max(length(MODEL_MATRIX[1].xy),0.015);
 world_point=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;
}
vec3 render_surface_mark(vec3 rgb,vec4 mark,vec2 p,float chip,float ink){
  // Exposed bone follows each moving sprite, including detached segments.
  bool deep=false;
  if(anatomy.x>0. && (deep || mark.w>=3.)){
   bool rear=anatomy.y>=5.;
   float side=cos(anatomy.y*.785398);
   vec2 anchor=deep?clamp(mark.xy,vec2(.24),vec2(.76)):vec2(.5,.53);
   vec2 b=p-anchor;
   float bone=1.;
   float torn=1.;
   if(anatomy.x==1.){
    float axis=b.x+.14*b.y;
    torn=max(abs(axis)*3.2,abs(b.y)*3.4);
    bone=abs(axis)-.089-.045*step(.14,abs(b.y));
   }else if(anatomy.x==2.){
    torn=length(b*vec2(2.7,3.3));
    float rib=b.y-.23*abs(b.x+.14*side);
    bone=abs(mod(rib+.065,.13)-.065)-.032;
    bone=min(bone,abs(b.x+.14*side)-(rear?.045:.024));
   }else{
    if(!deep) b=vec2(p.x-.5-.17*side,p.y-.72);
    torn=length(b*vec2(4.5,7.));
    bone=abs(b.y+.16*b.x)-.055;
    if(rear){
     torn=length(b*vec2(8.,6.));
     bone=abs(b.x)-.064+.026*step(.5,fract(b.y*14.));
    }else if(fract(b.x*16.)<.13) bone=1.;
   }
   torn+=chip*.24;
   if(torn<1. && (ink>.22 || (torn<.9 && anatomy.x==2.))){
    rgb=deep?vec3(.39,.085,.057):vec3(.105,.066,.048);
    if(torn<.79) rgb=vec3(.135,.059,.044);
    if(torn<.89 && bone<0.){
     rgb=bone<-.016?vec3(.93,.84,.62):vec3(.57,.395,.235);
     if(!deep) rgb*=.87;
    }
   }
  }
 return rgb;
}
// Exact original expression. Used for all hot embers and ambiguous
// quantized LUT values close to the two cold-color boundaries.
float analytic_ash(vec2 q,float chip,float py,float stage){
 float field=.25*sin(2.4*q.x+q.y)+.22*cos(2.7*q.y-q.x)+.16*sin(4.2*(q.x+q.y))+.23*chip+.29*py;
 return field+.24*stage-.64;
}
float cold_ash(vec2 p,vec2 q,float chip,float burn){
 float stage=floor(burn);
 float phase=burn-stage;
 float index=round(phase/.17);
 // The LUT is valid only for the existing five native phase values.
 if(!scorch_lut_enabled || heat>0. || index<0. || index>4. || abs(phase-index*.17)>.001 || any(lessThan(p,vec2(0.))) || any(greaterThan(p,vec2(1.)))){
  return analytic_ash(q,chip,p.y,stage);
 }
 vec2 uv=vec2((index*128.+p.x*127.+.5)/640.,(p.y*127.+.5)/128.);
 float field=texture(scorch_field_lut,uv).r*1.26-.63;
 float ash=field+.23*chip+.29*p.y+.24*stage-.64;
 // Bilinear reconstruction + 8bit quantization is bounded below .004.
 // Extra conservative exact fallback also covers renderer sampling variance.
 if(abs(ash)<.025 || abs(ash-.31)<.025){
  return analytic_ash(q,chip,p.y,stage);
 }
 return ash;
}
void fragment(){
 vec4 paint=COLOR;
 if(ground_reveal>0.5){
  paint.a*=1.0-smoothstep(ground_reveal_line-0.65,ground_reveal_line+0.65,world_point.y);
  if(paint.a<=0.001){discard;}
 }
 float peak=max(paint.r,max(paint.g,paint.b));
 paint.rgb*=1.0-matte_strength*smoothstep(0.50,0.96,peak);
 vec2 plane=clamp((world_point-actor_field.xy)/max(actor_field.zw,vec2(1.0)),vec2(-1.0),vec2(1.0));
 float ink=smoothstep(0.07,0.29,peak);
 float sun=clamp(dot(plane,sky_source),-1.0,1.0);
 float lamp=clamp(dot(plane,local_source),-1.0,1.0);
 // Broad directional facets, not an outline glow or a luminous rectangle.
 float side=sun*sky_strength+lamp*local_strength*beam_at(world_point);
 paint.rgb*=1.0+ink*clamp(side,-0.52,0.39);
 if(wound_rect.z>0.0 && paint.a>0.0){
  vec2 p=(local_pixel-wound_rect.xy)/wound_rect.zw;
  vec2 cell=vec2(0.0);
  float chip=0.0;
  if(wound.w>0.0 || jaw_cut!=0.0){
   cell=floor(vec2(p.x+.62*p.y,p.y-.37*p.x)*vec2(9.,12.));
   chip=fract(dot(cell,vec2(.371,.693))+cell.x*cell.y*.117);
  }
  if(wound.w>0.){
   vec2 q=p*vec2(4.,5.)+vec2(wound.w-floor(wound.w),0.);
   float ash=cold_ash(p,q,chip,wound.w);
   if(ash>0.){
    vec3 coal=ash>.31?vec3(.105,.081,.078):vec3(.25,.19,.15);
    if(chip>.74) coal+=vec3(.11,.105,.10);
    paint.rgb=mix(paint.rgb,coal,ink);
    // Only live, eligible embers need the expensive crack/pulse terms.
    // Cold scorch color and every existing animated ember stay identical.
    if(heat>0. && chip>.22){
     float crack=abs(fract(q.x+.52*q.y+.16*sin(q.y*4.)+.06*chip)-.5);
     if(crack<.085 || ash<.07){
      float pulse=.65+.35*sin(TIME*5.+cell.x*5.+cell.y);
      vec3 glow=mix(vec3(.86,.17,.025),vec3(1.,.79,.24),pulse*step(crack,.047));
      paint.rgb=mix(paint.rgb,glow,heat*ink*(.65+.35*pulse));
     }
    }
   }
  }
  // Existing scorch rendering is independent. Local surface marks are
  // already painted pixels, so one texture lookup replaces all wound math.
  if(wound.w>=3.0)paint.rgb=render_surface_mark(paint.rgb,vec4(0.0,0.0,0.0,wound.w),p,chip,ink);
  if(surface_slot>=0){
   int tile=surface_slot%64;
   ivec2 origin=ivec2(tile%8,tile/8)*48;
   ivec2 cell_pos=clamp(ivec2(p*48.0),ivec2(0),ivec2(47));
   vec4 baked=texelFetch(surface_pages,ivec3(origin+cell_pos,surface_slot/64),0);
   if(baked.a>0.0)paint.rgb=baked.rgb;
  }
  if(jaw_cut!=0.0){
   float cut=p.y-.79+chip*.045-max(0.,abs(p.x-.5-jaw_cut*.13)-.10)*1.25;
   if(cut>0.) paint.rgb=cut<.05?vec3(.57,.18,.12):vec3(.12,.07,.05);
   if(cut>.1){
    if(abs(p.x-.50)<.085) paint.rgb=vec3(.18,.115,.08);
    else paint.a=0.;
   }
  }
 }
 COLOR=paint;
}
