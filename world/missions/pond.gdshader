shader_type canvas_item;

uniform float moonlight=0.0;
uniform sampler2D water_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 water_tint : source_color=vec4(.75,.90,.82,1.);
uniform float ripple_speed=.035;
uniform float tile_size=220.0;
varying vec2 world;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
	vec2 p=world;
	float large=ns(p*vec2(.012,.024)+vec2(0.,TIME*ripple_speed*.55));
	float broken=ns(p*vec2(.027,.073)+vec2(TIME*.10,0.));
	vec3 c=mix(vec3(.16,.29,.26),vec3(.29,.40,.32),smoothstep(.33,.40,large)*.43+smoothstep(.56,.64,large)*.57);
	float ripple=sin(p.y*.24+sin(p.x*.033+TIME*.48)*1.25+TIME*.7);
	float line=smoothstep(.91,.995,ripple)*smoothstep(.54,.77,broken);
	float facets=smoothstep(.66,.70,large)*smoothstep(.45,.63,broken);
	c+=facets*vec3(.035,.045,.027);
	c+=line*vec3(.14,.20,.16)*(.43+moonlight*1.10);
	COLOR=vec4(c*water_tint.rgb,water_tint.a)*COLOR;
}
