shader_type canvas_item;
render_mode blend_mix;

#include "res://effects/camp_fire.gdshaderinc"
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform float sweep : hint_range(0.0, 1.0) = 1.0;
uniform float seed_offset = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * value_noise(p);
		p = p * 2.03 + vec2(13.7, 7.1);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// Soft capsule/elliptical falloff along strip length (UV.x) and width (UV.y).
	float dx = abs(uv.x - 0.5) * 2.0;
	float dy = abs(uv.y - 0.5) * 2.0;

	// Ragged animated noise to break up straight edges.
	vec2 warp_uv = vec2(uv.x * 11.0 + seed_offset, uv.y * 4.5 - t * 1.4);
	float edge_noise = fbm(warp_uv);
	float end_round = 1.0 - smoothstep(0.66, 1.0, dx + dy*dy*.32 + (edge_noise - 0.5)*.11);

	// Sweep ignition mask along UV.x with a bright leading flash.
	float sweep_edge = sweep * 1.12;
	float sweep_mask = 1.0 - smoothstep(sweep_edge - 0.14, sweep_edge, uv.x);
	float ignition_flash = (1.0 - smoothstep(0.0, 0.14, abs(uv.x - sweep_edge + 0.04))) * step(sweep, 0.995);

	float strip_y = dy + (edge_noise - 0.5) * 0.52;
	float scorch_mask = (1.0-smoothstep(0.35, 0.95, strip_y)) * end_round * sweep_mask;

	// Layer 1: dark charred scorch mark with glowing ember veins.
	float ember_noise = fbm(vec2(uv.x * 16.0 + seed_offset * 1.7, uv.y * 7.0));
	float ember_veins = smoothstep(0.56, 0.82, ember_noise) * scorch_mask;
	vec3 scorch_col = mix(vec3(0.06, 0.03, 0.02), vec3(0.95, 0.28, 0.04), ember_veins * (0.45 + 0.55 * intensity));
	float scorch_alpha = scorch_mask * mix(0.32, 0.72, intensity);

	// Overlapping campfire tongues above the existing moving scorch mask.
 float gust=camp_noise(vec2(uv.x*14.+seed_offset,t*2.));
 float x=uv.x*8.+.65*(edge_noise-.5)+.46*(gust-.5)+.65*uv.y;
 float power=intensity*sweep_mask*end_round;
 vec4 a=camp_fire(vec2(fract(x),uv.y*(1.04+.48*gust)),t,power*(.64+.36*gust),.31,seed_offset+floor(x),.58,1.12,0.,.08);
 vec4 b=camp_fire(vec2(fract(x+.5),uv.y*(1.42-.4*gust)),t+.71,power*(1.-.39*gust),.26,seed_offset+floor(x+.5)+13.,.52,1.,.12,-.1);
 vec4 fire=max(a,b);
 COLOR=vec4(mix(scorch_col,fire.rgb,fire.a),max(scorch_alpha,fire.a));
}
