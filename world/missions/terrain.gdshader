shader_type canvas_item;

uniform sampler2D splat_tex : filter_linear, repeat_disable;
uniform sampler2D detail_tex : filter_linear, repeat_disable;
uniform sampler2D tex_grass : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_mud : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_moss : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_silt : filter_linear_mipmap, repeat_enable;
uniform vec2 tile_repeat = vec2(12.0,12.0);
uniform vec3 biome_tint = vec3(1.0,1.0,1.0);
varying vec2 world;

float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise21(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
float ink_stroke(vec2 q,float x){float d=abs(q.x-x+q.y*.63);return (1.-smoothstep(.85,1.8,d))*(1.-smoothstep(4.0,8.0,abs(q.y)));}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
	vec2 warp=vec2(noise21(world*.008+17.),noise21(world*.008-21.))-.5;
	vec2 uv=clamp(UV+warp*.016,vec2(0),vec2(1));
	vec4 s=texture(splat_tex,uv);s=pow(max(s,vec4(.001)),vec4(1.45));s/=max(dot(s,vec4(1)),.001);
	vec3 grass=vec3(.39,.42,.23);vec3 mud=vec3(.42,.32,.20);vec3 moss=vec3(.25,.34,.19);vec3 silt=vec3(.48,.43,.27);
	vec3 col=grass*s.r+mud*s.g+moss*s.b+silt*s.a;
	float macro=noise21(world*.008+warp*2.7)*.65+noise21(world*.022+warp*3.)*.25+noise21(world*.048)*.10;
	float facets=smoothstep(.30,.34,macro)*.055+smoothstep(.48,.52,macro)*.042+smoothstep(.66,.69,macro)*.040;
	col+=vec3(.78,.70,.37)*(facets-.066);
	// Subtle faceted ground patches without continuous contour lines.
	float edge=abs(macro-.48);col-=vec3(.025,.029,.015)*(1.-smoothstep(.003,.012,edge))*smoothstep(.55,.78,noise21(world*.018));
	float d=texture(detail_tex,UV).r;col*=mix(.91,1.09,d);
	// Sparse illustrated scuffs and short hatch marks: random size and centre in
	// each large cell, never hard repeating square tiles or broad bright lines.
	vec2 cell=floor(world/53.);vec2 rnd=vec2(hash21(cell+4.),hash21(cell-9.));
	vec2 q=world-cell*53.-(vec2(12.)+rnd*29.);
	float mark=(ink_stroke(q,-4.)+ink_stroke(q,0.)+ink_stroke(q,4.))*step(.73,hash21(cell+81.));
	col=mix(col,col*vec3(.71,.74,.66),min(.18,mark*.12));
	float gravel=1.-smoothstep(1.2,2.4,length(q*vec2(.78,1.18)));col+=gravel*.035*step(.55,hash21(cell+16.));
	col*=biome_tint;
	COLOR=vec4(col,1.);
}
