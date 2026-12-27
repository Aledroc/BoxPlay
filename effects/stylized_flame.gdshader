shader_type canvas_item;
render_mode blend_add, unshaded;

// Smooth organic 2D flame via two-layer Domain Warping with per-object variety
uniform float flame_time = 0.0;
uniform float flame_intensity : hint_range(0.0, 1.0) = 1.0;
uniform float wind_lean = 0.0;
uniform float fire_seed = 1.0;
uniform float aspect_shape : hint_range(0.5, 1.8) = 1.0;
uniform float turbulence : hint_range(0.6, 1.8) = 1.0;
uniform float color_shift : hint_range(-1.0, 1.0) = 0.0;
uniform float asymmetry : hint_range(-0.35, 0.35) = 0.0;

#include "res://effects/camp_fire.gdshaderinc"
void fragment(){
 COLOR=camp_fire(UV,flame_time,flame_intensity,wind_lean,fire_seed,aspect_shape,turbulence,color_shift,asymmetry);
}
