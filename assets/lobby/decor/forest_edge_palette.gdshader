shader_type canvas_item;
// Match the old outer canopy and independently placed plants to the warm
// olive colors of the new illustrated camp, without a separate teal band.
uniform float foreground : hint_range(0.0,1.0)=0.0;
void fragment(){
	vec4 base=COLOR;
	float l=dot(base.rgb,vec3(.2126,.7152,.0722));
	vec3 shadows=vec3(.055,.067,.042);
	vec3 middle=vec3(.245,.264,.147);
	vec3 high=mix(vec3(.44,.425,.228),vec3(.53,.49,.285),foreground);
	float low_t=smoothstep(.08,mix(.32,.43,foreground),l);
	float hi_t=smoothstep(mix(.32,.43,foreground),mix(.65,.97,foreground),l);
	vec3 olive=mix(mix(shadows,middle,low_t),high,hi_t);
	base.rgb=mix(base.rgb,olive,mix(.94,.88,foreground));
	COLOR=base;
}
