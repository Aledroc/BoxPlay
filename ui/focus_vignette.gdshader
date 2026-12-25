shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float frame_aspect = 1.0;
uniform vec2 focus_origin = vec2(0.5);
uniform vec2 visual_direction = vec2(1.0, 0.0);
uniform float near_radius = 0.14;
uniform float near_feather = 0.049;
const vec3 INK = vec3(0.030, 0.040, 0.033);

void fragment() {
	// Local decorative visibility cone; angle measured in screen space.
	// Nominal 30 degrees total at half intensity. The 11..19 degree
	// feather on each side avoids sharp triangular boundaries.
	vec2 p = (UV - focus_origin) * vec2(frame_aspect, 1.0);
	float distance_from_origin = length(p);
	float along = dot(p / max(distance_from_origin, 0.001), visual_direction);
	float forward_open = smoothstep(0.9455185756, 0.9816271834, along);
	// The immediate space around the existing visible character remains
	// clear in every direction; its radius follows the display scale.
	float apex_open = 1.0 - smoothstep(near_radius, near_radius + near_feather, distance_from_origin);
	float rim = smoothstep(0.36, 1.12, length(UV * 2.0 - 1.0));
	float shade = (0.50 + 0.075 * rim) * (1.0 - max(forward_open, apex_open));
	COLOR = vec4(INK, opacity * shade);
}
