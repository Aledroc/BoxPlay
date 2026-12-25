shader_type canvas_item;
uniform sampler2D mud_tex : filter_linear_mipmap,repeat_enable;
uniform sampler2D silt_tex : filter_linear_mipmap,repeat_enable;
varying vec2 world;
float hs(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hs(i),hs(i+vec2(1,0)),f.x),mix(hs(i+vec2(0,1)),hs(i+vec2(1,1)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
 float a=ns(world*.032);float b=ns(world*.078);
 vec3 earth=mix(texture(mud_tex,world/152.).rgb,texture(silt_tex,world/183.).rgb,.19)*vec3(.92,.93,.72);
 vec3 soil=mix(COLOR.rgb,earth,.48)*(.91+.16*smoothstep(.24,.68,a));
 soil+=smoothstep(.69,.84,b)*vec3(.022,.021,.014);
 COLOR=vec4(soil,COLOR.a*(.78+.22*smoothstep(.21,.6,a)));
}
