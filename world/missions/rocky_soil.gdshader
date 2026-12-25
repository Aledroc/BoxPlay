shader_type canvas_item;
uniform sampler2D silt_tex : filter_linear_mipmap,repeat_enable;
uniform sampler2D mud_tex : filter_linear_mipmap,repeat_enable;
varying vec2 world;
float hs(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hs(i),hs(i+vec2(1,0)),f.x),mix(hs(i+vec2(0,1)),hs(i+vec2(1,1)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
 vec2 p=world;
 float broad=ns(p*.018);float fine=ns(p*.085);
 vec3 dirt=mix(texture(silt_tex,p/172.).rgb,texture(mud_tex,p/223.).rgb,.20)*vec3(1.05,.99,.80);
 vec3 c=mix(COLOR.rgb,dirt,.37)*(.93+.12*smoothstep(.35,.68,broad));
 // Low-amplitude stone fissures only on selected exposed facets, with a
 // few pale chips, no repeating tile seams or uniform geometric stripes.
 float fissure_mask=smoothstep(.62,.87,broad);
 if(fissure_mask>0.){
  vec2 cell=p/23.;vec2 id=floor(cell);vec2 f=fract(cell);
  float d1=9.,d2=9.;
  for(int y=-1;y<=1;y++){for(int x=-1;x<=1;x++){vec2 g=vec2(float(x),float(y));vec2 point=.2+.6*vec2(hs(id+g),hs(id+g+vec2(31.,51.)));float d=length(g+point-f);if(d<d1){d2=d1;d1=d;}else if(d<d2){d2=d;}}}
  float fissure=(1.-smoothstep(.012,.065,d2-d1))*fissure_mask;
  c-=fissure*vec3(.046,.041,.028);
 }
 c+=smoothstep(.84,.94,fine)*vec3(.04,.035,.020);
 COLOR=vec4(c,COLOR.a*(.78+.22*smoothstep(.15,.55,broad)));
}
