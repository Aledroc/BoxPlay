extends Node
var failures:=0
func check(ok:bool,label:String)->void:
 print("RESCUE_XP ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var w:=MissionWorld.new()
 var obj:=MissionObjective.new()
 obj.mode="rescue";obj.params={"count":2};obj.state={"rescued":1};obj.done=false
 w.objectives.append(obj)
 w.difficulty_index=0
 var partial:=w.build_mission_summary(false,false)
 check(int(partial.rescued_count)==1 and int(partial.xp_breakdown.rescue_bonus)==50 and int(partial.xp_breakdown.total_xp)==50,"one delivered survivor earns XP even if main task incomplete")
 obj.state.rescued=2;obj.done=true
 var complete:=w.build_mission_summary(true,false)
 check(int(complete.completed_objectives)==1 and int(complete.xp_breakdown.objective_xp)==100 and int(complete.xp_breakdown.rescue_bonus)==100 and int(complete.xp_breakdown.total_xp)==200,"two delivered survivors plus complete objective credited")
 obj.state.rescued=0;obj.done=false
 var none:=w.build_mission_summary(false,false)
 check(int(none.xp_breakdown.rescue_bonus)==0 and int(none.xp_breakdown.total_xp)==0,"unrescued people earn no bonus")
 w.free()
 print("RESCUE_XP_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
