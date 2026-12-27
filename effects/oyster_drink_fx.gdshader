shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0,1.0) = 0.0;
uniform float sway_amp : hint_range(0.0,1.0) = 0.0;
uniform float double_vision : hint_range(0.0,1.0) = 0.0;
uniform float vignette : hint_range(0.0,1.0) = 0.0;
uniform float time_sec = 0.0;
// A single restrained overall intoxication cue. Drink-specific effects
// occur on the actual character in the room, not on the screen.
vec3 scene(vec2 uv){return texture(screen_tex,clamp(uv,vec2(.002),vec2(.998))).rgb;}
void fragment(){
	if(intensity<=.001){discard;}
	vec2 uv=SCREEN_UV;
	float t=time_sec;
	vec2 wave=vec2(sin(uv.y*8.+t*2.4)*.008,cos(uv.x*6.+t*1.9)*.005)*sway_amp*intensity*2.;
	vec2 work=uv+wave;
	vec3 col=scene(work);
	float dv=double_vision*intensity;
	if(dv>.002){vec2 off=vec2(sin(t*1.6)*.023,cos(t*1.1)*.009)*dv;col=mix(col,scene(work+off),clamp(dv*.5,0.,.36));}
	col*=1.-smoothstep(.32,.86,length(uv-.5))*vignette*intensity*.66;
	COLOR=vec4(clamp(col,vec3(0.),vec3(1.)),intensity*.96);
}
