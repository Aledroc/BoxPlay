shader_type canvas_item;
// The unmodified source alpha retains openings between stilts and leaves.
// This material draws a ground projection; it never redraws opaque floor art.
uniform vec3 shadow_ink=vec3(0.075,0.095,0.052);
void fragment(){
 COLOR=vec4(shadow_ink,COLOR.a);
}
