extends Node2D
## The actual generated search/preparation objective uses its own clock.
## No combat final, action with weapons or destructive objective is executed.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 print("OBJECTIVE_TIMEOUT ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var baseline:=OS.get_cmdline_user_args().has("--baseline")
 var world:=SCENE.instantiate() as MissionWorld
 world.mission_seed=777;world.difficulty_index=2
 add_child(world);world.set_process(false);world._end_intro();world.phase="station"
 var search:MissionObjective
 for obj in world.objectives:
  if obj.mode=="search":search=obj;break
 check(is_instance_valid(search),"generated search/document task")
 if not is_instance_valid(search):finish();return
 var prior:MissionObjective
 var following:MissionObjective
 for obj in world.objectives:
  if obj==search:continue
  if not is_instance_valid(prior):prior=obj
  elif not is_instance_valid(following):following=obj;break
 check(is_instance_valid(prior) and is_instance_valid(following),"existing earlier and remaining tasks")
 if not is_instance_valid(prior) or not is_instance_valid(following):finish();return
 prior.done=true;prior.state["started"]=true
 world.station_index=search.index
 world._status_timer=0.;world._update_hud(.1)
 if not baseline:check(not world._hud.timer_label.visible,"no operation-wide countdown in idle objective view")
 world.operation_time_remaining=.1;world._tick_operation_timer(.2)
 if baseline:
  check(world.command_recall_triggered and world.phase=="extraction","reproduced forced recall from overall clock")
  world.phase="station";world.extraction_state="idle"
 else:
  check(not world.command_recall_triggered and world.phase=="station" and not world._finished,"expired overall clock does not recall or end operation")
  check(is_zero_approx(world.operation_time_remaining),"legacy informational counter can reach zero")
 search.state["started"]=true;search.elapsed=search.time_limit-5.
 world._status_timer=0.;world._update_hud(.1)
 if not baseline:check(world._hud.timer_label.visible and world._hud.timer_label.text=="00:05","only active objective clock remains")
 # No operative near the actual benign preparation checkpoint.
 var player:=world._get_local_player()
 player.global_position=world.landing_pos
 if player.global_position.distance_to(search.checkpoint)<100.:player.global_position=search.checkpoint+Vector2(0.,-180.)
 search.elapsed=search.time_limit-.1
 if baseline:world.is_game_over=true
 world.station_modifier_states[search.index]["state"]="active"
 search.tick(.2)
 if baseline:
  check(search.failed and world._finished,"reproduced premature overall failure from an individual timeout")
 else:
  check(search.failed and not search.done and world.phase=="station" and not world._finished,"only timed-out search task fails")
  check(prior.done and not following.done and not following.failed and not following.state.get("started",false),"prior completion and future objective preserved")
  check(world.station_modifier_states[search.index].state=="failed" and world.earned_modifier_xp_bonus==0.,"expired task stops its modifiers without earning bonus")
  check(world.station_index!=search.index and world._hud.station_rows[search.index].last_state=="failed","failed row and next objective focus")
  check(world._hud.station_rows[search.index].last_status=="Время вышло","clear timed-out row text")
  world._status_timer=0.;world._update_hud(.1)
  check(not world._hud.timer_label.visible,"no stale task timer after timeout")
  # Only the ordinary next-objective activation is exercised, not any
  # of its final gameplay actions.
  player.global_position=following.zone
  world._tick_station(0.)
  check(following.state.get("started",false) and not world._finished,"next existing task actually activates")
 finish()
func finish()->void:
 print("OBJECTIVE_TIMEOUT_RESULT checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
