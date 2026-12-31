shader_type canvas_item;
render_mode unshaded;
// Single inexpensive animated silhouette for crowded actors. It retains
// warm layers and a soft smoke tail without sampling procedural FBM.
instance uniform float fire_seed = 0.0;
instance uniform float strength : hint_range(0,1) = 1.0;
void fragment() {
	float t = TIME * 5.0 + fire_seed;
	float h = 1.0 - UV.y;
	float x = UV.x - 0.5;
	float up = clamp(h * 1.55, 0.0, 1.0);
	float bend = (sin(t*0.68+up*2.7)*0.07 + 0.035) * up;
	float wiggle = sin(up*8.0-t)*0.055*up;
	float flame = 1.0-smoothstep(0.0,0.12,abs(x-bend-wiggle)-(0.24-0.18*up));
	float tongue = 0.53+0.07*sin(t*1.1)+0.05*sin(t*2.0+1.1);
	float height = (1.0-smoothstep(tongue-0.13,tongue+0.08,h))*smoothstep(0.0,0.12,h);
	float body = flame*height;
	float core = (1.0-smoothstep(0.015,0.15,abs(x-bend*0.5)))*(1.0-smoothstep(0.13,0.46,h))*body;
	vec3 color = mix(vec3(0.92,0.21,0.045),vec3(1.0,0.57,0.10),smoothstep(0.25,0.92,body));
	color = mix(color,vec3(1.0,0.90,0.54),core);
	float smoke = (1.0-smoothstep(0.0,0.23+0.10*h,abs(x-bend-sin(t*.4+h*4.0)*.05)))*smoothstep(0.38,0.59,h)*(1.0-smoothstep(.70,1.0,h))*0.32;
	float a = max(body*.88,smoke)*strength;
	COLOR = vec4(mix(vec3(.39,.34,.28),color,clamp(body*4.0,0.0,1.0)),a);
}
