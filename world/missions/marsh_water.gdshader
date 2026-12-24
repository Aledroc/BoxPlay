shader_type canvas_item;
uniform sampler2D mud_tex : filter_linear_mipmap,repeat_enable;
uniform float moonlight=0.;
varying vec2 world;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise21(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
 vec2 p=world;
 float broad=noise21(p*vec2(.018,.034));
 float ripple=noise21(p*vec2(.027,.071)+vec2(TIME*.028,0.));
 float facet=smoothstep(.28,.48,broad)*.48+smoothstep(.57,.74,broad)*.52;
 vec3 color=mix(COLOR.rgb*.87,COLOR.rgb*1.05,facet);
 vec3 soil=texture(mud_tex,p/160.).rgb*vec3(.69,.75,.53);
 color=mix(color,soil,.12*smoothstep(.30,.75,broad));
 float wave=sin(p.y*.19+sin(p.x*.027+TIME*.23)*1.6+TIME*.29);
 float glint=smoothstep(.95,.997,wave)*smoothstep(.69,.91,ripple);
 color+=glint*vec3(.18,.22,.15)*(.43+moonlight*.82);
 COLOR=vec4(color,COLOR.a);
}
