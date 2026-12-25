class_name DayNightCycle
extends RefCounted
const HALF_SECONDS := 300.0
const CYCLE_SECONDS := 600.0
const TWILIGHT_SECONDS := 24.0
const HOST_PHASE_TOLERANCE := .20

static func phase(elapsed:float)->float:
	return fposmod(elapsed,CYCLE_SECONDS)

## Signed shortest interval on the circular clock, including midnight.
static func difference(newer:float,older:float)->float:
	return wrapf(newer-older,-HALF_SECONDS,HALF_SECONDS)

## Five minutes per half-cycle; the last 24 seconds of each half are
## twilight. There is no abrupt difference between t=599.99 and t=0.
static func darkness_at(elapsed: float) -> float:
	var t := fposmod(elapsed,CYCLE_SECONDS)
	if t < HALF_SECONDS:
		return smoothstep(HALF_SECONDS-TWILIGHT_SECONDS,HALF_SECONDS,t)
	return 1.0-smoothstep(CYCLE_SECONDS-TWILIGHT_SECONDS,CYCLE_SECONDS,t)

## Finite ground projection for the moving sun/moon. A complete orbit over
## the operation's ten-minute loop, with longer low-angle shadows and a
## seamless transition at both twilight boundaries.
static func sky_shadow_at(elapsed:float)->Dictionary:
	var t:=fposmod(elapsed,CYCLE_SECONDS)
	var darkness:=darkness_at(t)
	var elevation:=sin(PI*fposmod(t,HALF_SECONDS)/HALF_SECONDS)
	var direction:=Vector2.from_angle(-1.11+TAU*t/CYCLE_SECONDS)
	return {"direction":direction,"length":lerpf(1.45,.45,elevation)*lerpf(1.0,.73,darkness),
		"strength":lerpf(.80,1.0,elevation)*lerpf(1.0,.31,darkness),"darkness":darkness}
