shader_type canvas_item;
render_mode unshaded;
uniform sampler2D dawn : source_color, filter_linear, repeat_disable;
uniform sampler2D wet : filter_linear, repeat_disable;
uniform sampler2D suspended_light : source_color, filter_linear, repeat_disable;
uniform float story_time = 0.0;
void fragment() {
 vec2 uv=UV;
 float t=story_time;
 // Lighting spans the playable surface, not a circle/HUD marker at the impact point.
 vec2 source=vec2(0.542+0.009*sin(t*1.6),0.122+0.091*smoothstep(0.48,4.52,t));
 float fade=smoothstep(.48,1.22,t)*(1.0-smoothstep(3.78,4.60,t));
 vec2 foot=source+vec2(.050,.289);
 vec2 p=(uv-foot)/vec2(.318,.46);
 float spread=1.0-smoothstep(.10,1.19,length(p));
 float inner=1.0-smoothstep(.04,.64,length(p));
 float intensity=clamp(fade*(.91*spread+.07*inner)*(1.0+.012*sin(t*7.7)),0.,1.);
 vec3 night=texture(TEXTURE,uv).rgb;
 vec3 day=texture(dawn,uv).rgb;
 vec3 paint=mix(night,day,intensity);
 float rip=texture(wet,uv).r*fade*(.46+.33*sin(uv.y*46.-t*3.1))*spread;
 paint+=rip*vec3(.50,.40,.19);
 // A dim distant glimmer precedes the broad, steady light. No strobe.
 vec2 core=source+vec2(0.,.068);
 float glow=length((uv-core)*vec2(2.,1.));
 paint+=vec3(.65,.39,.11)*exp(-25.*glow)*fade*.46;
 vec2 icon=(uv-source)/vec2(.083,.153)+vec2(.5,.46);
 if(all(greaterThanEqual(icon,vec2(0.))) && all(lessThanEqual(icon,vec2(1.)))) {
  vec4 cloth=texture(suspended_light,icon);
  paint=mix(paint,cloth.rgb,cloth.a*smoothstep(.55,1.20,t)*(1.-smoothstep(3.92,4.53,t)));
 }
 paint+=vec3(1.,.86,.52)*exp(-130.*glow)*fade*.7;
 COLOR=vec4(clamp(paint,vec3(0.),vec3(1.)),1.);
}
