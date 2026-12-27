shader_type canvas_item;
instance uniform vec4 stamp;
instance uniform float spin;
instance uniform float pattern;
float dice(float k){
 vec2 v=fract(vec2(pattern,k)*vec2(.1031,.13787));
 v+=dot(v,v.yx+19.91);
 return fract((v.x+v.y)*v.x);
}
varying vec2 xy;
void vertex(){xy=VERTEX;}
float facet(vec2 p){
 p=abs(p);
 return max(max(p.x,p.y),.72*p.x+.76*p.y);
}
void fragment(){
 vec4 art=texture(TEXTURE,UV);
 float light=max(art.r,max(art.g,art.b));
 if(art.a<.32 || light<.135)discard;
 vec2 v=(xy-stamp.xy)/stamp.zw;
 vec2 p=vec2(dot(v,vec2(cos(spin),sin(spin))),dot(v,vec2(-sin(spin),cos(spin))));
 if(max(abs(p.x),abs(p.y))>2.65)discard;
 float style=dice(1.);
 float stretch=mix(.52,1.52,dice(2.));
 float width=mix(.24,.83,dice(3.));
 if(style<.26){stretch=1.52;width=.21;}
 if(style>.71){stretch=.45;width=.39;}
 float f=facet(p/vec2(stretch,width));
 for(int i=0;i<9;i++){
  float k=float(i)*6.+7.;
  if(float(i)>3.+dice(4.)*6.)break;
  float angle=dice(k)*6.28318;
  float distance_to_center=i<3?.25+dice(k+1.)*.61:.78+1.4*dice(k+1.);
  vec2 offset=vec2(cos(angle),sin(angle))*distance_to_center;
  if(style<.26)offset.y*=.46;
  if(style>.71)offset.x+=.45;
  float r=i<3?.23+dice(k+2.)*.37:.065+dice(k+2.)*.20;
  vec2 delta=p-offset;
  delta.x+=delta.y*(dice(k+3.)-.5);
  f=min(f,facet(delta/vec2(r*(.7+dice(k+4.)*1.35),r)));
 }
 if(dice(5.)>.36){
  float tail=.35+dice(6.)*1.53;
  vec2 drip=v-vec2((dice(77.)-.5)*.49,tail*.48);
  drip.x+=drip.y*(dice(78.)-.5)*.31;
  f=min(f,facet(drip/vec2(.055+.09*dice(79.),tail*.56)));
 }
 if(f>1.) discard;
 vec3 pigment=f>.82?vec3(.183,.059,.046):vec3(.47,.12,.08);
 if(f<.78 && v.y+.25*v.x<-.14) pigment=vec3(.66,.216,.118);
 if(f<.68 && facet((v+vec2(.22,.31))*vec2(4.,15.))<1.)pigment=vec3(.97,.54,.31);
 COLOR=vec4(pigment*(.83+.24*dice(82.)),art.a*.92*COLOR.a);
}
