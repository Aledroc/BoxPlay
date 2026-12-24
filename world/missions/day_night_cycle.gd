class_name DayNightCycle
extends RefCounted
const HALF_SECONDS := 300.0
const CYCLE_SECONDS := 600.0
const TWILIGHT_SECONDS := 24.0

## Five minutes per half-cycle; the last 24 seconds of each half are
## twilight. There is no abrupt difference between t=599.99 and t=0.
static func darkness_at(elapsed: float) -> float:
	var t := fposmod(elapsed,CYCLE_SECONDS)
	if t < HALF_SECONDS:
		return smoothstep(HALF_SECONDS-TWILIGHT_SECONDS,HALF_SECONDS,t)
	return 1.0-smoothstep(CYCLE_SECONDS-TWILIGHT_SECONDS,CYCLE_SECONDS,t)
