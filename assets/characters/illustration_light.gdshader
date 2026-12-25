shader_type canvas_item;
// One continuous world-space lighting field across the individual painted
// sprite parts. Keep inks opaque and dark; only the painted planes change.
uniform vec2 art_center = vec2(0.0);
uniform vec2 art_half_extent = vec2(15.0, 20.0);
uniform vec2 sky_source = vec2(-1.0, 0.0);
uniform float sky_strength = 0.26;
uniform vec2 local_source = vec2(0.0);
uniform float local_strength = 0.0;
uniform float matte_strength = 0.0;
uniform vec2 airlift_center = vec2(0.0);
uniform float airlift_strength = 0.0;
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
void vertex(){
 world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
 float mask=clamp(1.0-UV.y,0.0,1.0);
 float breeze=airlift_strength*(1.0-smoothstep(35.0,215.0,distance(world_point,airlift_center)));
 float side=sign(world_point.x-airlift_center.x);
 float flutter=0.76+0.24*sin(TIME*9.0+world_point.y*0.08);
 VERTEX.x+=side*breeze*flutter*7.0*mask*mask/max(length(MODEL_MATRIX[0].xy),0.015);
 VERTEX.y+=breeze*flutter*2.7*mask*mask/max(length(MODEL_MATRIX[1].xy),0.015);
 world_point=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;
}
void fragment(){
 vec4 paint=COLOR;
 float peak=max(paint.r,max(paint.g,paint.b));
 paint.rgb*=1.0-matte_strength*smoothstep(0.50,0.96,peak);
 vec2 plane=clamp((world_point-art_center)/max(art_half_extent,vec2(1.0)),vec2(-1.0),vec2(1.0));
 float ink=smoothstep(0.07,0.29,peak);
 float sun=clamp(dot(plane,sky_source),-1.0,1.0);
 float lamp=clamp(dot(plane,local_source),-1.0,1.0);
 // Broad directional facets, not an outline glow or a luminous rectangle.
 float side=sun*sky_strength+lamp*local_strength*beam_at(world_point);
 paint.rgb*=1.0+ink*clamp(side,-0.52,0.39);
 COLOR=paint;
}
