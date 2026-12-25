shader_type canvas_item;
uniform vec3 road_tint=vec3(1.,1.,1.);
varying vec2 world;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
	float n=ns(world*.047);float coarse=ns(world*.015);
	float edge=min(UV.y,1.-UV.y);
	float ragged=.04+(n-.5)*.24+(ns(world*.018+12.)-.5)*.12;
	float alpha=smoothstep(ragged,ragged+.23,edge);
	// Mud comes and goes below grass cover. The same path is still usable
	// but visually dissolves at overgrown stretches, rather than a ribbon.
	float clearing=ns(world*.009+5.)*.7+ns(world*.024-11.)*.3;
	float worn=smoothstep(.29,.57,clearing);
	alpha*=mix(.04,.88,worn)*mix(.73,1.,smoothstep(.19,.62,n));
	if(alpha<=0.) discard;
	vec3 mud=vec3(.43,.34,.21);vec3 dry=vec3(.55,.45,.28);
	float patch=smoothstep(.31,.36,coarse)*.4+smoothstep(.59,.64,coarse)*.6;
	vec3 col=mix(mud,dry,patch);
	float shift=(ns(world*.017+19.)-.5)*.13;
	float left_dist=abs(UV.y-.28-shift);float right_dist=abs(UV.y-.72-shift);
	float ruts=(1.-smoothstep(.025,.105,left_dist))+(1.-smoothstep(.025,.105,right_dist));
	float damp=ns(world*.034+9.);
	float track_presence=smoothstep(.38,.62,ns(world*.019+33.));
	col=mix(col,vec3(.34,.28,.18),clamp(ruts*.54*track_presence,0.,1.));
	// Individual diagonal tyre blocks in two tracks, only on occasional
	// surviving patches. Non-repeating world-noise gates break each run.
	float tread_phase=fract(UV.x*18.+abs(UV.y-.5)*3.2);
	float tread_stamp=(1.-smoothstep(.105,.18,abs(tread_phase-.5))) * max(1.-smoothstep(.035,.075,left_dist),1.-smoothstep(.035,.075,right_dist));
	float imprint=smoothstep(.51,.68,ns(world*.019-55.))*smoothstep(.24,.57,worn);
	col=mix(col,vec3(.255,.217,.132),tread_stamp*imprint*.72);
	float lip=(1.-smoothstep(.045,.085,abs(tread_phase-.69)))*max(1.-smoothstep(.043,.079,left_dist),1.-smoothstep(.043,.079,right_dist));
	col=mix(col,vec3(.63,.53,.32),lip*imprint*.29);
	// Sporadic grass pushes through the centre and the eroded edges.
	float center=(1.-smoothstep(.04,.17,abs(UV.y-.5+shift)))*smoothstep(.39,.66,n);
	alpha*=1.-center*.83;
	float verge=(1.-smoothstep(.075,.25,edge))*smoothstep(.27,.75,n);
	alpha*=1.-verge*.55;
	vec2 cell=floor(world/17.);vec2 rnd=vec2(hash21(cell+4.),hash21(cell-9.));
	vec2 q=world-cell*17.-(vec2(3.)+rnd*11.);
	float stone=1.-smoothstep(1.0,2.4,length(q*vec2(.65,1.3)));float bits=step(.73,hash21(cell+21.));
	col=mix(col,vec3(.67,.58,.35),stone*bits*.38);
	COLOR=vec4(col*road_tint,alpha);
}
