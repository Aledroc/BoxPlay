shader_type canvas_item;
render_mode unshaded;
uniform float age;
uniform float duration = 20.0;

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
	// Domain-warped layers travel at different speeds through one soft bank.
	vec2 p = (UV - .5) * 2.6;
	vec2 wind = vec2(.15, -.025) * age;
	vec2 q = p * vec2(1.7, 2.35) - wind;
	float bank = mist(q + 7.31);
	float billow = mist(q.yx * 1.94 + vec2(bank, -bank) * 1.45 - wind.yx * .74);
	vec2 curl = vec2(bank - .5, billow - .5);
	float veil = mist(q * 4.2 + curl * 2.6 - wind * 1.7);
	float wisps = mist(q * vec2(7.,11.) + curl * 4. + veil * 1.8 - wind * 4.);
	float depth = .38*bank + .35*billow + .2*veil + .07*wisps;
	float drift = smoothstep(0., 1.6, age);
	float radius = mix(.19, 1., smoothstep(0., min(2.2, duration*.42), age));
	float d = length(p - vec2(.052,-.028)*drift + curl*.13) / radius;
	float edge = 1. - smoothstep(.49, 1.17, d + (.5-depth)*.54);
	float opacity = mix(.22,.85,smoothstep(.15,.83,depth));
	float sun = smoothstep(.23,.82,depth+.14*(veil-.5)-.12*p.y);
	vec3 fog = mix(vec3(.78,.28,.045),vec3(1.,.57,.14),sun);
	fog = mix(fog,vec3(1.,.81,.49),sun*sun*.62);
	float life = smoothstep(0.,.32,age)*(1.-smoothstep(duration*.81,duration,age));
	COLOR = vec4(fog, edge*opacity*life);
}
