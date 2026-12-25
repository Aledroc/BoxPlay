shader_type canvas_item;

uniform float moonlight=0.0;
uniform sampler2D water_tex : filter_linear_mipmap, repeat_enable;
uniform float flow_speed=.20;
uniform float uv_scale_x=3.0;
varying vec2 world;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
	float edge=min(UV.y,1.-UV.y);
	float n=ns(world*.037);float coast=.035+(n-.5)*.045;
	float alpha=smoothstep(coast,coast+.045,edge);
	if(alpha<=0.) discard;
	float deep=smoothstep(.045,.31,edge+(n-.5)*.07);
	vec3 shallow=vec3(.36,.43,.31);vec3 water=vec3(.17,.33,.31);
	float broad=ns(world*vec2(.012,.021)+vec2(-TIME*flow_speed*.49,0.));
	vec3 c=mix(shallow,water,deep)+vec3(.044,.059,.046)*((smoothstep(.34,.41,broad)*.45+smoothstep(.58,.65,broad)*.55)-.47)*deep;
	float current=sin(UV.y*38.+sin(world.x*.025+world.y*.022-TIME*.55)*1.35);
	float gap=ns(world*vec2(.056,.067)+vec2(TIME*.12,0));
	float glint=smoothstep(.94,.998,current)*smoothstep(.48,.76,gap);
	c+=glint*vec3(.14,.20,.16)*(.39+moonlight*1.25);
	float wetline=(1.-smoothstep(.009,.025,abs(edge-coast-.055)))*smoothstep(.4,.79,n);c=mix(c,vec3(.64,.62,.40),wetline*.34);
	COLOR=vec4(c,alpha);
}
