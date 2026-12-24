shader_type canvas_item;

uniform float moonlight=0.0;
uniform sampler2D water_tex : filter_linear_mipmap,repeat_enable;
uniform sampler2D mud_tex : filter_linear_mipmap,repeat_enable;
varying vec2 world;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
	vec2 p=world;
	// Same broken broad facets and reflective bands as the approved
	// pond water, warmer and shallower with submerged soil showing through.
	float large=ns(p*vec2(.014,.025)+vec2(0.,TIME*.018));
	float broken=ns(p*vec2(.029,.069)+vec2(TIME*.10,0.));
	float facets=smoothstep(.34,.42,large)*.46+smoothstep(.59,.65,large)*.54;
	vec3 c=mix(vec3(.235,.325,.235),vec3(.30,.375,.255),facets);
	vec3 water=texture(water_tex,p/185.+vec2(TIME*.007,0.)).rgb;
	vec3 soil=texture(mud_tex,p/145.).rgb*vec3(.73,.79,.70);
	c=mix(c,water*vec3(1.14,1.00,.78),.12);
	c=mix(c,soil,smoothstep(.53,.73,large)*.34);
	float wave=sin(p.y*.24+sin(p.x*.033+TIME*.48)*1.25+TIME*.70);
	float lines=smoothstep(.955,.997,wave)*smoothstep(.75,.91,broken);
	c+=lines*vec3(.14,.17,.10)*(.16+moonlight*.90);
	c+=smoothstep(.66,.70,large)*smoothstep(.58,.73,broken)*vec3(.012,.017,.010);
	COLOR=vec4(c,1.)*COLOR;
}
