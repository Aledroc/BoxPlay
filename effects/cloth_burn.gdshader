shader_type canvas_item;
render_mode unshaded;

uniform vec4 region;
uniform float age;
uniform float seed;
uniform bool full_frame;
uniform bool sleeve;

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 u = smoothstep(vec2(0.), vec2(1.),fract(p));
	vec4 h = fract(sin(dot(cell,vec2(17.31,73.17))+vec4(0.,17.31,73.17,90.48))*12641.7);
	return mix(mix(h.x,h.y,u.x),mix(h.z,h.w,u.x),u.y);
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	if (art.a < .05) discard;
	vec2 p = (UV-region.xy)/region.zw;
	// The catalogue uses a flattened walk cycle. In combat each layer
	// already follows its own joint and samples just that garment.
	if (full_frame) p = (p-vec2(.365,.335))/vec2(.39,.305);
	float hem = smoothstep(.02,.25,p.y)*(1.-smoothstep(.82,1.,p.y));
	float fabric = hem*smoothstep(.04,.18,max(art.r,max(art.g,art.b)));
	vec2 q = p*vec2(5.,2.8)+seed;
	float folds = noise_at(q*.86);
	float flow = noise_at(q+vec2(folds,age*3.1));
	float spark = noise_at(q*2.15+vec2(flow*1.4,age*6.));
	float heat = .42*folds+.36*flow+.22*spark+.11*p.y;
	float patch = smoothstep(.36,.61,heat);
	vec3 col = mix(vec3(.18,.055,.018),vec3(.99,.225,.025),smoothstep(.4,.55,heat));
	col = mix(col,vec3(1.,.82,.29),smoothstep(.57,.74,heat));
	COLOR = vec4(col,art.a*fabric*patch*smoothstep(0.,.27,age)*(sleeve?.76:.91));
}
