class_name GaitMotion
extends RefCounted

## Independent support/transfer phases; all segment lengths remain fixed.
static func sample(phase: float, amplitude: float, height: float, duty: float = 0.64) -> Vector3:
	var t := fposmod(phase, 1.0)
	if t < duty:
		# Constant opposed travel during contact, heel to toe.
		return Vector3(lerpf(amplitude, -amplitude, t / duty), 0.0, 0.0)
	var u := clampf((t - duty) / (1.0 - duty), 0.0, 1.0)
	# Cubic Hermite gives equal tangents at lift-off and landing; it removes
	# the abrupt horizontal stop on the exact boundary of the gait cycle.
	var a:=amplitude
	var m:=-2.0*a*(1.0-duty)/maxf(duty,.01)
	var u2:=u*u
	var u3:=u2*u
	var x:=(2*u3-3*u2+1)*(-a)+(u3-2*u2+u)*m+(-2*u3+3*u2)*a+(u3-u2)*m
	return Vector3(x, sin(u*PI)*sin(u*PI)*height, 1.0)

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
