shader_type canvas_item;
// The illustrated clearing remains completely opaque
// inside. Only outer jungle foliage shades gradually into the surrounding
// unique canopy, so widescreen has no rectangle and no mirrored strips.
void fragment() {
	vec4 base=COLOR;
	float jitter=0.008*sin(UV.y*91.0)+0.006*sin(UV.x*123.0+UV.y*47.0);
	float side=min(min(UV.x,1.0-UV.x),min(UV.y,1.0-UV.y));
	float fade=smoothstep(.002,.105,side+jitter);
	float edge=1.0-smoothstep(.035,.18,side+jitter);
	base.rgb=mix(base.rgb,base.rgb*vec3(.84,.84,.78),edge*.55);
	base.a*=fade;
	COLOR=base;
}
