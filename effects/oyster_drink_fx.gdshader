shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float sway_amp : hint_range(0.0, 1.0) = 0.0;
uniform float double_vision : hint_range(0.0, 1.0) = 0.0;
uniform float chroma : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint_color : source_color = vec3(0.95, 0.72, 0.32);
uniform float tint_strength : hint_range(0.0, 0.6) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;
uniform int special_mode = 0;
uniform float special_strength : hint_range(0.0, 1.0) = 0.0;

// Original, gently animated temporary visual jokes: no rapid flashes,
// no change to the actual operative size, hitboxes, or controls.
vec2 rot(vec2 p,float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p;}
vec3 sample_scene(vec2 uv){return texture(screen_tex,clamp(uv,vec2(.002),vec2(.998))).rgb;}

void fragment() {
	if (intensity <= 0.001 && special_strength<=.001) {discard;}
	vec2 uv=SCREEN_UV;
	vec2 d=uv-.5;
	float r=length(d);
	float a=atan(d.y,d.x);
	float t=time_sec;
	float s=special_strength;
	vec2 wave=vec2(sin(uv.y*8.+t*2.4)*.008,cos(uv.x*6.+t*1.9)*.005)*sway_amp*intensity*2.0;
	vec2 work=uv+wave;
	// Each drink's eight-second signature is different from the lasting
	// cumulative intoxication layer. Keep margins, center and motion bounded.
	if(special_mode==1){work=.5+rot(d,.14*s*(1.-smoothstep(.0,.65,r))*sin(t*.72));} // lotus dream, soft petal spiral
	else if(special_mode==2){work=.5+rot(d,.055*sin(t*1.65)*s)+vec2(0.,.012*sin(t*1.8)*s);} // rolling pier
	else if(special_mode==3){work+=vec2(.013*sin(uv.y*32.+t*2.2)*s*smoothstep(.28,.65,r),.008*sin(uv.x*16.-t)*s);} // heat haze
	else if(special_mode==4){vec2 tile=fract(uv*vec2(7.,5.)+vec2(.0,t*.32))-.5;float drop=1.-smoothstep(.04,.31,length(tile));work+=tile*drop*.04*s;} // drifting rainy lenses
	else if(special_mode==5){work=.5+d*(1.-.065*s*(.5+.5*sin(t*.9)));} // coffee rush
	else if(special_mode==6){work=.5+d*(1.+.18*s*sin(r*7.5-t*1.5)*(1.-r));} // rubbery lime lens
	else if(special_mode==7){work+=vec2(sin(a*6.+t*.9),cos(a*5.-t*.8))*.009*s*smoothstep(.18,.7,r);} // foam whirl
	else if(special_mode==8){work+=vec2(sin(uv.y*12.+t*.8),cos(uv.x*10.-t*.6))*.022*s*smoothstep(.12,.7,r);} // smoke waves
	else if(special_mode==9){work=.5+d*(1.-.075*s*(.5+.5*sin(r*18.-t*.7)));} // golden halo lenses
	else if(special_mode==10){work=.5+rot(d,-.035*s*sin(t*.65))+(vec2(.005,0.)*s);} // lunar drift
	vec2 base_uv=clamp(work,vec2(.001),vec2(.999));
	float ca=chroma*intensity*.012;
	vec3 col;
	col.r=sample_scene(base_uv+vec2(ca,0.)).r;
	col.g=sample_scene(base_uv).g;
	col.b=sample_scene(base_uv-vec2(ca,0.)).b;
	float dv=double_vision*intensity;
	if(dv>.002){vec2 off=vec2(sin(t*1.6)*.023,cos(t*1.1)*.009)*dv;col=mix(col,sample_scene(base_uv+off),clamp(dv*.50,0.,.36));}
	float edge=smoothstep(.20,.70,r);
	if(special_mode==1){float petals=pow(abs(cos(a*3.+t*.5)),5.)*edge;col=mix(col,col*vec3(1.13,.91,1.02)+vec3(.11,.07,.07)*petals,s*.40);}
	else if(special_mode==2){col=mix(col,col*vec3(.86,1.06,1.15),s*.26);}
	else if(special_mode==3){col=mix(col,col*vec3(1.17,.92,.79),s*.31*edge);}
	else if(special_mode==4){float rain=pow(max(0.,sin(uv.x*77.+uv.y*9.+t*.45)),23.)*smoothstep(.35,.8,r);col+=vec3(.09,.15,.13)*rain*s;}
	else if(special_mode==5){vec3 trail=sample_scene(.5+(base_uv-.5)*.95);col=mix(col,trail,s*edge*.33);}
	else if(special_mode==6){col=mix(col,col*vec3(.94,1.11,.82),s*.31);}
	else if(special_mode==7){vec2 cell=fract(uv*vec2(9.,6.)+vec2(.05*sin(t*.4),t*.09))-.5;float bubbles=1.-smoothstep(.013,.035,abs(length(cell)-.25));col=mix(col,vec3(.97,.87,.61),bubbles*s*edge*.33);}
	else if(special_mode==8){float mist=.5+.5*sin(uv.x*8.+sin(uv.y*5.+t*.45)*2.+t*.25);col=mix(col,vec3(.42,.27,.39),mist*s*edge*.40);}
	else if(special_mode==9){float halo=1.-smoothstep(.0,.045,abs(r-.41-.025*sin(t*.7)));col=mix(col,vec3(.93,.73,.32),halo*s*.29);}
	else if(special_mode==10){float lum=dot(col,vec3(.299,.587,.114));col=mix(col,vec3(lum)*vec3(.69,.85,1.08),s*.68);}
	col=mix(col,col*(.75+tint_color*.65),tint_strength*intensity);
	col*=1.-smoothstep(.32,.86,r)*vignette*intensity*.66;
	COLOR=vec4(clamp(col,vec3(0.),vec3(1.)),clamp(max(intensity*.96,s*.70),0.,1.));
}
