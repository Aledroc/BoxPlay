shader_type canvas_item;
render_mode unshaded;

uniform float spread;
uniform vec2 observer;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float mist(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash21(cell), hash21(cell + vec2(1,0)), f.x),
		mix(hash21(cell + vec2(0,1)), hash21(cell + vec2(1,1)), f.x), f.y);
}

void fragment() {
	vec2 p = point * vec2(0.004, 0.006);
	float bank = mist(p - TIME * vec2(0.064, 0.014));
	float curl = mist(p * 2.4 + bank * 1.8 - TIME * vec2(0.21, -0.035));
	float veil = mist(p * 5.2 + curl - TIME * vec2(0.34, 0.07));
	float density = bank * 0.48 + curl * 0.36 + veil * 0.16;
	float edge = length(point) + (density - 0.5) * 145.0;
	float footprint = 1.0 - smoothstep(410.0, 600.0, edge);
	float front = mix(650.0, -135.0, spread);
	float cover = smoothstep(front - 140.0, front + 110.0, edge);
	float sight = smoothstep(85.0, 280.0, distance(observer, point) + 52.0 * (curl - 0.5));
	vec3 tint = mix(vec3(0.47, 0.59, 0.61), vec3(0.89, 0.94, 0.91), density);
	float opacity = mix(0.40, 0.95, smoothstep(0.18, 0.84, density));
	COLOR = vec4(tint, footprint * cover * opacity * mix(0.11, 1.0, sight) * smoothstep(0.0, 0.32, spread));
}
