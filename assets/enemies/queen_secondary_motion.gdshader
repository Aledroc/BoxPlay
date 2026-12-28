shader_type canvas_item;
uniform vec4 pose_rect=vec4(0.0,0.0,256.0,256.0);
uniform vec2 chest_center=vec2(0.55,0.37);
uniform float spring_offset=0.0;
uniform float spring_offset_secondary=0.0;
uniform float cast_charge=0.0;
uniform float cast_release=0.0;
uniform float cast_side=1.0;
uniform vec2 art_center=vec2(0.0);
uniform vec2 art_half_extent=vec2(15.0,20.0);
uniform vec2 sky_source=vec2(-1.0,0.0);
uniform float sky_strength=0.26;
uniform vec2 local_source=vec2(0.0);
uniform float local_strength=0.0;
uniform float injury=0.;
uniform float queen_heat=0.;
uniform float scorch=0.;
uniform float ground_reveal=0.;
uniform float ground_reveal_line=0.;
varying vec4 sprite_tint;
uniform sampler2D beam_texture;
uniform vec3 beam_uv_x=vec3(0.0);
uniform vec3 beam_uv_y=vec3(0.0);
uniform float beam_energy=0.0;
float beam_at(vec2 p){
 vec2 uv=vec2(dot(beam_uv_x.xy,p)+beam_uv_x.z,dot(beam_uv_y.xy,p)+beam_uv_y.z);
 if(beam_energy<=0.0||uv.x<0.0||uv.y<0.0||uv.x>=1.0||uv.y>=1.0){return 0.0;}
 return smoothstep(0.012,0.30,texture(beam_texture,uv).a*beam_energy);
}
varying vec2 world_point;
void vertex() { sprite_tint = COLOR; world_point=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy; }
float grain(vec2 p){
 vec3 v=fract(p.xyx*vec3(.1031,.103,.0973));
 v+=dot(v,v.yzx+33.33);
 return fract((v.x+v.y)*v.z);
}
float char_field(vec2 p){
 vec2 a=floor(p),f=smoothstep(vec2(0.),vec2(1.),fract(p));
 return mix(mix(grain(a),grain(a+vec2(1,0)),f.x),mix(grain(a+vec2(0,1)),grain(a+1.),f.x),f.y);
}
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
	vec4 paint=vec4(mix(original.rgb,moved.rgb,max(weight,head_weight*max(cast_charge,cast_release))*step(.01,moved.a)),original.a)*sprite_tint;
	vec2 plane=clamp((world_point-art_center)/max(art_half_extent,vec2(1.0)),vec2(-1.0),vec2(1.0));
	float ink=smoothstep(.07,.29,max(paint.r,max(paint.g,paint.b)));
	float side=dot(plane,sky_source)*sky_strength+dot(plane,local_source)*local_strength*beam_at(world_point);
	paint.rgb*=1.0+ink*clamp(side,-.52,.39);
	if(paint.a>.01 && ink>.15){
		vec2 b=warped-chest_center;
		vec2 q=warped*12.;
		float n=char_field(q)*.6+char_field(q*2.7)*.28+char_field(q*7.)*.12;
		float ash=n+scorch*.132;
		bool gem=paint.b>paint.g*1.35 && paint.b>.28;
		if(!gem && scorch>0. && ash>.765){
			vec3 coal=mix(vec3(.062,.048,.045),vec3(.255,.193,.152),char_field(q*4.));
			paint.rgb=mix(paint.rgb,coal,.91);
			float ember=1.-smoothstep(.002,.021,abs(ash-.79));
			float pulse=.61+.34*sin(TIME*4.+q.x+q.y*2.);
			paint.rgb=mix(paint.rgb,vec3(1.,.22+.35*pulse,.035),ember*pulse*queen_heat);
		}
		if(!gem && injury>.32 && length(b*vec2(1.,1.24))<injury*.11+.08*(n-.52)){
			paint.rgb=mix(vec3(.13,.027,.02),vec3(.52,.136,.07),char_field(q*5.));
			if(injury>.58 && n>.56 && abs(b.x+.026*sin(b.y*55.))<.021)paint.rgb=vec3(.81,.69,.49);
		}
	}
	if(ground_reveal>.5){paint.a*=1.-smoothstep(ground_reveal_line-.65,ground_reveal_line+.65,world_point.y);}
	COLOR=paint;
}
