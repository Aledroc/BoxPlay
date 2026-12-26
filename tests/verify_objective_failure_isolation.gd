extends Node
## A controlled ordinary objective-state event: no combat or injury action.
var failures:=0
var checks:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;push_error(msg)
func _ready()->void:run.call_deferred()
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;w.difficulty_index=2;add_child(w);await get_tree().process_frame;await get_tree().process_frame
 w.set_process(false);w._end_intro();w.phase="station"
 for n in w.entities.get_children():
  if n is CreatureBase and not n is PlayerEntity:n.set_process(false);n.set_physics_process(false)
 ck(w.objectives.size()>=2,"real generated multiple tasks")
 if w.objectives.size()<2:finish();return
 var first:MissionObjective=w.objectives[0];var next:MissionObjective=w.objectives[1]
 first.state["started"]=true;w.station_index=0
 w.station_modifier_states[0]["state"]="active"
 first.fail("ТЕСТОВОЕ СОБЫТИЕ")
 ck(first.failed and not first.done and not bool(first.state.get("timed_out",true)),"ordinary failure not timeout")
 ck(w.phase=="station" and not w._finished and not next.failed and not next.done,"operation remains, next task intact")
 ck(w.station_modifier_states[0].state=="failed" and w.earned_modifier_xp_bonus==0.,"no failed modifier reward")
 ck(w.station_index==1,"advance active task selection")
 var p:=w._get_local_player();p.global_position=next.zone;w._tick_station(0.)
 ck(bool(next.state.get("started",false)) and not w._finished,"next task actually activates")
 # A second ordinary failure still resolves just the selected task.
 next.fail("ВТОРОЕ ТЕСТОВОЕ СОБЫТИЕ")
 ck(next.failed and not w._finished,"second ordinary failure non-global")
 # Resolve remaining tasks as abstract test state, not their finales.
 for i in range(2,w.objectives.size()):w.objectives[i].done=true
 w._complete_station()
 ck(w.phase=="extraction" and not w._finished,"operation proceeds to ordinary extraction")
 finish()
func finish()->void:
 print("FAILURE_ISOLATION_RESULT checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
