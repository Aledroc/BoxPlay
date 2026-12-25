extends Node
## Deterministic accelerated clock test; no game actions or combat.
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;print("DAY_PHASE_FAIL ",msg)
func _ready()->void:call_deferred("run")
func run()->void:
 var m:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 m.mission_seed=777;m.difficulty_index=1;add_child(m);m.set_process(false);m.set_physics_process(false)
 var room:=m.current_room as MissionStripRoom
 m._day_elapsed=286.;m._publish_mission_state(m.objectives[0]);m._day_elapsed=286.31
 var packet:=m.get_mission_state()
 print("DAY_PHASE packet=",packet.get("day_elapsed",-1.)," live=",m._day_elapsed)
 check(is_equal_approx(float(packet.get("day_elapsed",-1.)),286.31),"fresh scene clock in every real snapshot, not throttled HUD sample")
 for t in [0.,150.,275.99,300.,450.,575.99,600.]:
  room.set_day_night(t)
  var expected:=DayNightCycle.darkness_at(t)
  check(is_equal_approx(room.get_atmosphere().darkness,expected),"operation actual darkness "+str(t))
  var color:=room.get_atmosphere()._night_layer.color
  check(color.is_equal_approx(Color.WHITE.lerp(Color(.50,.59,.80),expected)),"operation actual canvas tint "+str(t))
 check(DayNightCycle.darkness_at(0.)==0. and DayNightCycle.darkness_at(300.)==1. and DayNightCycle.darkness_at(600.)==0.,"5 and 5 minute halves")
 for t in [276.,287.,299.,576.,587.,599.]:
  check(absf(DayNightCycle.darkness_at(t+.01)-DayNightCycle.darkness_at(t))<.001,"smooth twilight "+str(t))
 room.set_day_night(599.95);room.set_rain_enabled(true);room.set_day_night(.05)
 check(room.get_shadow_cloudiness()<.15,"weather does not snap across day wrap")
 m.queue_free();await get_tree().process_frame
 var l:=load("res://world/lobby_world.tscn").instantiate() as LobbyWorld;add_child(l);l.set_physics_process(false)
 var camp:=l.current_room as LobbyVietnamRoom;camp.set_process(false)
 check(camp.get_lobby_day_elapsed()<1.,"first camp starts complete five-minute day")
 for t in [0.,150.,288.,300.,450.,588.,600.]:
  camp.set_lobby_day_elapsed(t)
  check(is_equal_approx(camp.darkness,DayNightCycle.darkness_at(t)),"camp actual darkness "+str(t))
 check(camp.get_lobby_day_elapsed()<.01,"camp phase wraps to bounded day clock")
 l.queue_free();await get_tree().process_frame
 print("DAY_PHASE_RESULT checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
