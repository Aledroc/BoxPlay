shader_type canvas_item;
render_mode unshaded;
uniform sampler2D beam_texture;
uniform vec3 beam_uv_x=vec3(0.0);
uniform vec3 beam_uv_y=vec3(0.0);
uniform float beam_energy=0.0;
uniform vec2 source_min=vec2(0.0);
uniform vec2 source_extent=vec2(1.0);
uniform float shadow_opacity=0.34;
varying vec2 world_point;
void vertex(){world_point=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;}
float beam_at(vec2 p){
 vec2 uv=vec2(dot(beam_uv_x.xy,p)+beam_uv_x.z,dot(beam_uv_y.xy,p)+beam_uv_y.z);
 if(beam_energy<=0.0||uv.x<0.0||uv.y<0.0||uv.x>=1.0||uv.y>=1.0){return 0.0;}
 return smoothstep(.012,.30,texture(beam_texture,uv).a*beam_energy);
}
void fragment(){
 vec4 encoded=texture(TEXTURE,UV);
 vec2 ground_column=source_min+clamp(encoded.rg/max(encoded.a,.001),vec2(0.0),vec2(1.0))*source_extent;
 float mask=min(beam_at(ground_column),beam_at(world_point));
 COLOR=vec4(.025,.032,.019,encoded.a*mask*shadow_opacity);
}
