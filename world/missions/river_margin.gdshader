shader_type canvas_item;
uniform sampler2D silt_tex : filter_linear_mipmap,repeat_enable;
uniform sampler2D mud_tex : filter_linear_mipmap,repeat_enable;
uniform float wetness=0.;
uniform float moonlight=0.;
varying vec2 world;
float hs(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hs(i),hs(i+vec2(1,0)),f.x),mix(hs(i+vec2(0,1)),hs(i+vec2(1,1)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
 float broad=ns(world*vec2(.024,.037));float grains=ns(world*.11);
 vec3 sand=texture(silt_tex,world/166.).rgb*vec3(1.12,1.04,.80);
 vec3 silt=texture(mud_tex,world/134.).rgb*vec3(.85,.89,.73);
 vec3 ground=mix(sand,silt,wetness*.68);
 vec3 c=mix(COLOR.rgb,ground,.46)*(.92+.15*smoothstep(.22,.74,broad));
 // Slight mineral streaks and a few wet reflective grains. No rectangular
 // tiles, white jagged outlines or a uniform bright border.
 float facets=smoothstep(.67,.84,grains)*smoothstep(.41,.72,broad);
 c+=facets*vec3(.042,.041,.027)*(1.-wetness*.3);
 float shimmer=smoothstep(.965,.997,sin(world.y*.24+sin(world.x*.035)*1.2+TIME*.40))*smoothstep(.77,.94,grains);
 c+=shimmer*vec3(.10,.12,.08)*wetness*(.35+moonlight*.65);
 COLOR=vec4(c,COLOR.a*(.78+.22*smoothstep(.2,.65,broad)));
}
