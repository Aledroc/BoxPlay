shader_type canvas_item;
render_mode unshaded;
uniform sampler2D beam_texture;
uniform int beam_count=0;
uniform vec4 beam_rows_x[4];
uniform vec4 beam_rows_y[4];
uniform vec2 beam_origins[4];
varying vec2 world_source;
varying vec2 world_projection;
varying vec2 world_base;
int nearest_beam(vec2 base){
 int selected=-1;float best=420.0*420.0;
 for(int i=0;i<4;i++){
  if(i>=beam_count){break;}
  float d=distance(base,beam_origins[i]);
  if(d>8.0&&d*d<best){selected=i;best=d*d;}
 }
 return selected;
}
float beam_at(vec2 p,int selected){
 if(selected<0){return 0.0;}
 vec4 a=beam_rows_x[selected], b=beam_rows_y[selected];
 vec2 uv=vec2(dot(a.xy,p)+a.z,dot(b.xy,p)+b.z);
 if(uv.x<0.0||uv.y<0.0||uv.x>=1.0||uv.y>=1.0){return 0.0;}
 return smoothstep(0.012,0.30,texture(beam_texture,uv).a*a.w);
}
void vertex(){
 world_base=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xy;
 int selected=nearest_beam(world_base);
 float source_height=abs(VERTEX.y)/(UV.y<0.5?0.91:0.09);
 float base_y=source_height*0.09;
 vec2 ground=(MODEL_MATRIX*vec4(VERTEX.x,base_y,0.0,1.0)).xy;
 float hmax=source_height*length(MODEL_MATRIX[1].xy);
 float h=max(0.0,(base_y-VERTEX.y)*length(MODEL_MATRIX[1].xy));
 float depth=mix(.52,.24,smoothstep(54.0,120.0,hmax));
 world_source=ground+vec2(0.0,-h*depth);
 vec2 origin=selected>=0?beam_origins[selected]:world_base;
 vec2 displacement=(world_source-origin)*(h/max(150.0-h,37.5));
 float bound=clamp(hmax*1.05,26.0,145.0)*h/max(1.0,hmax);
 if(length(displacement)>bound&&bound>0.0){displacement=normalize(displacement)*bound;}
 world_projection=world_source+displacement;
 VERTEX=(inverse(MODEL_MATRIX)*vec4(world_projection,0.0,1.0)).xy;
}
void fragment(){
 int selected=nearest_beam(world_base);
 float mask=min(beam_at(world_source,selected),beam_at(world_projection,selected));
 float alpha=texture(TEXTURE,UV).a;
 COLOR=vec4(0.025,0.032,0.019,alpha*mask*.30);
}
