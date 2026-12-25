shader_type canvas_item;
uniform vec2 cast_dir=vec2(0.86,0.43);
uniform float cast_length=0.6;
uniform float shadow_strength=1.0;
void vertex(){
 vec2 facing=normalize(cast_dir);
 vec2 perpendicular=vec2(-facing.y,facing.x);
 // The actual alpha of the plant is projected onto the ground. No
 // constant contact ellipse, no native infinite shadow ray.
 float source_height=abs(VERTEX.y)/(UV.y<0.5?0.91:0.09);
 float aspect=2.0*abs(VERTEX.x)/max(source_height,0.01);
 float projected=clamp(max(cast_length,0.32*aspect),0.20,0.85);
 vec2 ray=facing;
 if(abs(ray.y)<0.24){ray=normalize(vec2(ray.x,0.24*(ray.y>=0.0?1.0:-1.0)));}
 float base_y=source_height*0.09;
 VERTEX=vec2(VERTEX.x,base_y)+ray*(base_y-VERTEX.y)*projected;
}
void fragment(){
 float alpha=texture(TEXTURE,UV).a;
 COLOR=vec4(0.075,0.095,0.052,alpha*shadow_strength*.24);
}
