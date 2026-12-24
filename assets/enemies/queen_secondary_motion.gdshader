shader_type canvas_item;
uniform vec4 pose_rect=vec4(0.0,0.0,256.0,256.0);
uniform vec2 chest_center=vec2(0.55,0.37);
uniform float spring_offset=0.0;
varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }
void fragment() {
	vec4 original = texture(TEXTURE,UV);
	vec2 texsize = 1.0/TEXTURE_PIXEL_SIZE;
	vec2 loc = (UV*texsize-pose_rect.xy)/max(pose_rect.zw,vec2(1.0));
	vec2 d=loc-chest_center;
	float weight=exp(-dot(d*d,vec2(64.0,175.0)));
	vec2 warped=loc+vec2(0.0,spring_offset*weight);
	vec2 uv=(pose_rect.xy+clamp(warped,vec2(0.002),vec2(0.998))*pose_rect.zw)/texsize;
	vec4 moved=texture(TEXTURE,uv);
	COLOR=vec4(mix(original.rgb,moved.rgb,weight*step(.01,moved.a)),original.a)*sprite_tint;
}
