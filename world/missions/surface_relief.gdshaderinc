uniform sampler2D relief_tex : filter_linear, repeat_enable;

// Sample the seamless simplex field at a separate scale for soil variation.
float soil_tone(vec2 p) {
	return texture(relief_tex, (p * 12. + vec2(91.,173.)) / vec2(textureSize(relief_tex,0))).r;
}
vec3 ground_relief(vec3 base, vec2 pos, float strength) {
	vec2 uv = (pos * .5 + .5) / vec2(textureSize(relief_tex, 0));
	vec2 light = vec2(1.6, 2.2) / vec2(textureSize(relief_tex, 0));
	float h = texture(relief_tex,uv).r - .5;
	float slope = texture(relief_tex,uv+light).r - texture(relief_tex,uv-light).r;
	float area = smoothstep(.145,.345,abs(h));
	float rim = smoothstep(.055,.245,abs(slope)) * (.09+.91*area);
	float shade = .16*rim*sign(slope) + .08*area*sign(h);
	return base * (1. + strength*shade) + vec3(.09,.074,.036)*strength*smoothstep(.11,.32,slope)*area;
}
