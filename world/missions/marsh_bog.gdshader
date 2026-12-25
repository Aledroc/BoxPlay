shader_type canvas_item;
uniform sampler2D mud_tex : filter_linear_mipmap,repeat_enable;
uniform vec2 bog_center=vec2(0.);
uniform float radius=38.;
uniform float seed_offset=1.;
varying vec2 world;
float hs(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hs(i),hs(i+vec2(1,0)),f.x),mix(hs(i+vec2(0,1)),hs(i+vec2(1,1)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
 vec2 p=(world-bog_center)/radius;
 float a=atan(p.y,p.x);float d=length(p);
 float edge=1.02+.11*sin(a*3.+seed_offset)+.07*sin(a*7.-seed_offset);
 float alpha=(1.-smoothstep(edge-.25,edge,d))*.84;
 if(alpha<=0.) discard;
 vec3 mud=texture(mud_tex,world/106.).rgb;
 float mottled=ns(world*.083);
 vec3 c=mix(vec3(.135,.175,.112),mud*vec3(.60,.71,.49),.22+.22*mottled);
 c+=smoothstep(.85,.96,sin(d*19.-TIME*.75))*smoothstep(.60,.90,mottled)*vec3(.044,.056,.031);
 COLOR=vec4(c,alpha);
}
