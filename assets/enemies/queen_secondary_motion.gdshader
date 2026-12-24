shader_type canvas_item;
uniform vec4 pose_rect=vec4(0.0,0.0,256.0,256.0);
uniform vec2 chest_center=vec2(0.55,0.37);
uniform float spring_offset=0.0;
uniform float spring_offset_secondary=0.0;
uniform float cast_charge=0.0;
uniform float cast_release=0.0;
uniform float cast_side=1.0;
varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }
void fragment() {
	vec4 original = texture(TEXTURE,UV);
	vec2 texsize = 1.0/TEXTURE_PIXEL_SIZE;
	vec2 loc = (UV*texsize-pose_rect.xy)/max(pose_rect.zw,vec2(1.0));
	vec2 d1=loc-(chest_center+vec2(-.048,.0));
	vec2 d2=loc-(chest_center+vec2(.048,-.008));
	float left=exp(-dot(d1*d1,vec2(240.0,250.0)));
	float right=exp(-dot(d2*d2,vec2(240.0,250.0)));
	float weight=max(left,right);
	float displacement=(spring_offset*left+spring_offset_secondary*right)/max(1.0,left+right);
	vec2 head=loc-vec2(chest_center.x,.20);
	float head_weight=exp(-dot(head*head,vec2(75.,150.)));
	vec2 head_motion=vec2(cast_side*(cast_charge*.016-cast_release*.020),cast_charge*.007-cast_release*.005)*head_weight;
	vec2 warped=loc+vec2(0.0,displacement)+head_motion;
	vec2 uv=(pose_rect.xy+clamp(warped,vec2(0.002),vec2(0.998))*pose_rect.zw)/texsize;
	vec4 moved=texture(TEXTURE,uv);
	COLOR=vec4(mix(original.rgb,moved.rgb,max(weight,head_weight*max(cast_charge,cast_release))*step(.01,moved.a)),original.a)*sprite_tint;
}
