shader_type canvas_item;
uniform vec3 road_tint=vec3(1.,1.,1.);
varying vec2 world;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
	float n=ns(world*.045);float coarse=ns(world*.015);
	float edge=min(UV.y,1.-UV.y);
	float ragged=.028+(n-.5)*.11;
	float alpha=smoothstep(ragged,ragged+.12,edge);
	vec3 mud=vec3(.44,.33,.20);vec3 dry=vec3(.58,.47,.29);
	float patch=smoothstep(.31,.36,coarse)*.4+smoothstep(.59,.64,coarse)*.6;
	vec3 col=mix(mud,dry,patch);
	float shift=(ns(world*.017+19.)-.5)*.11;
	float ruts=(1.-smoothstep(.035,.115,abs(UV.y-.27-shift)))+(1.-smoothstep(.035,.115,abs(UV.y-.73-shift)));
	float damp=ns(world*.032+9.);
	col=mix(col,vec3(.37,.29,.19),clamp(ruts*.58*(.60+damp*.40),0.,1.));
	float center=(1.-smoothstep(.05,.18,abs(UV.y-.5+shift)))*smoothstep(.59,.77,n);
	col=mix(col,vec3(.38,.40,.22),center*.65);
	float border=(1.-smoothstep(.075,.20,edge))*smoothstep(.35,.68,n);
	col=mix(col,vec3(.33,.36,.19),border*.50);
	vec2 cell=floor(world/17.);vec2 rnd=vec2(hash21(cell+4.),hash21(cell-9.));
	vec2 q=world-cell*17.-(vec2(3.)+rnd*11.);
	float stone=1.-smoothstep(1.0,2.4,length(q*vec2(.65,1.3)));float bits=step(.73,hash21(cell+21.));
	col=mix(col,vec3(.72,.60,.38),stone*bits*.38);
	COLOR=vec4(col*road_tint,alpha);
}
