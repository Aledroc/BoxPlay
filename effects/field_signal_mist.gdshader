shader_type canvas_item;
render_mode unshaded;
// Illustrated fantasy game haze. All actors are rendered above the field.
uniform float fade : hint_range(0.0,1.0) = 1.0;
uniform float edge_softness : hint_range(0.1,0.6) = 0.22;
uniform float phase = 0.0;
void fragment() {
 vec2 p = (UV - vec2(0.5)) * 2.0;
 float t = TIME * 0.31 + phase;
 float drift = sin(p.y * 3.8 + t * 0.7) * 0.12;
 float r = length(vec2(p.x + drift, p.y * 1.08));
 float rim = 1.0 - smoothstep(1.0 - edge_softness, 1.0, r);
 float fold = sin(p.x * 7.0 + p.y * 3.4 - t + sin(p.y * 5.0 + t) * 1.1);
 float wisps = smoothstep(-0.65, 0.93, fold);
 float ribbon = 0.55 + 0.45 * sin(p.x * 3.1 - p.y * 5.7 + t * 0.52);
 vec3 color = mix(vec3(0.57,0.61,0.51),vec3(0.84,0.83,0.70),wisps*0.75+ribbon*0.20);
 float opacity = rim * fade * (0.26 + 0.35*wisps*ribbon);
 COLOR = vec4(color, opacity);
}
