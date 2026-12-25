shader_type canvas_item;
// Hide only the baked-in decorative blades while an animated illustration
// replaces them. Keep the hub, mast, cabin and all other original art.
float segment_distance(vec2 p, vec2 a, vec2 b){
 vec2 v=b-a;
 float t=clamp(dot(p-a,v)/dot(v,v),0.0,1.0);
 return length(p-a-v*t);
}
void fragment(){
 // Keep the imported sprite colour and lighting unchanged.
 vec2 p=UV*1024.0;
 float left=segment_distance(p,vec2(49.0,453.0),vec2(348.0,343.0));
 float right=segment_distance(p,vec2(455.0,300.0),vec2(728.0,216.0));
 if((left<38.0&&p.x<357.0)||(right<38.0&&p.x>447.0))COLOR.a=0.0;
}
