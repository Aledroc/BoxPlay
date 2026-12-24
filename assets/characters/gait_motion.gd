class_name GaitMotion
extends RefCounted

## Independent support/transfer phases and a fixed-length, two-link solution.
static func sample(phase: float, amplitude: float, height: float, duty: float = 0.60) -> Vector3:
	var t := fposmod(phase, 1.0)
	if t < duty:
		return Vector3(lerpf(amplitude, -amplitude, t / duty), 0.0, 0.0)
	var u := clampf((t - duty) / (1.0 - duty), 0.0, 1.0)
	return Vector3(lerpf(-amplitude, amplitude, u*u*(3.0-2.0*u)), sin(u*PI)*height, 1.0)

static func solve(target: Vector2, first_len: float, second_len: float, bend_side: float) -> Vector2:
	var a := maxf(first_len, 0.01)
	var b := maxf(second_len, 0.01)
	var r := clampf(target.length(), absf(a-b)+0.01, a+b-0.01)
	var d := target.normalized()*r if target.length_squared() > 0.0001 else Vector2(0, r)
	var arc := acos(clampf((r*r+a*a-b*b)/(2.0*r*a),-1.0,1.0))
	var first := d.angle()-PI*0.5+bend_side*arc
	var knee := Vector2.DOWN.rotated(first)*a
	var second := (d-knee).angle()-PI*0.5-first
	return Vector2(wrapf(first,-PI,PI),wrapf(second,-PI,PI))
