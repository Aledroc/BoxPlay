shader_type canvas_item;
// The transparent target stores straight RGBA. No blending with its clear
// color, no lighting: world lighting and fading are applied to the sprite.
render_mode blend_disabled, unshaded;
void fragment(){
 vec2 d=TEXTURE_PIXEL_SIZE*.78;
 vec2 center=texture(TEXTURE,UV).ba;
 vec2 dx=vec2(d.x,0.);
 vec2 dy=vec2(0.,d.y);
 vec2 sides=texture(TEXTURE,UV-dx).ba+texture(TEXTURE,UV+dx).ba
           +texture(TEXTURE,UV-dy).ba+texture(TEXTURE,UV+dy).ba;
 vec2 corners=texture(TEXTURE,UV-dx-dy).ba+texture(TEXTURE,UV+dx-dy).ba
             +texture(TEXTURE,UV-dx+dy).ba+texture(TEXTURE,UV+dx+dy).ba;
 vec2 field=(center*4.+sides*2.+corners)/16.;
 float level=mix(center.y,field.y,.65);
 float depth=field.x;
 vec3 tone=mix(vec3(.54,.137,.084),vec3(.342,.066,.052),smoothstep(.08,.55,depth));
 tone=mix(tone,vec3(.118,.023,.034),smoothstep(.36,.86,depth));
 tone=mix(vec3(.155,.065,.049),tone,smoothstep(.26,.46,level));
 COLOR=vec4(tone,smoothstep(.17,.33,level));
}
