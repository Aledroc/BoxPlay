extends RefCounted
const POUR_SECONDS=preload("res://world/rooms/oyster_party_rules.gd").POUR_SECONDS
const COUNTDOWN:=3.
const FINISH_TIME:=2.8
static func start_time(count:int)->float:
	return -COUNTDOWN-POUR_SECONDS*clampi(count,1,4)
static func lift(time:float)->float:
	return smoothstep(.15,.83,time)-smoothstep(1.63,2.4,time)
static func level(time:float)->float:
	return 1.-smoothstep(.85,1.58,time)
