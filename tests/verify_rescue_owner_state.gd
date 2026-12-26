extends Node
## Ordinary scripted survivor states; no enemy damage or weapon action.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;push_error(msg)
func _ready()->void:run.call_deferred()
func make_fixture()->Array:
 var w:=SCENE.instantiate() as MissionWorld
 w.mission_seed=4242;w.difficulty_index=2;add_child(w)
 await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
 w.set_process(false);w._end_intro();w.phase="station"
 for n in w.enemies():n.queue_free()
 await get_tree().process_frame
 var obj:MissionObjective
 for o in w.objectives:
  if o.mode=="rescue":obj=o;break
 if not obj:return [w,null]
 var p:=w._get_local_player();p.global_position=obj.zone;w._tick_station(0.)
 p.global_position=obj.checkpoint;obj.tick(float(obj.route[0][3])+.1)
 p.global_position=obj.checkpoint;obj.tick(.1)
 p.global_position=obj.zone;obj.tick(2.1)
 return [w,obj]
func run()->void:
 var arr:=await make_fixture();var w:MissionWorld=arr[0];var obj:MissionObjective=arr[1]
 ck(obj!=null and obj.state.prisoners.size()==2,"actual two ordinary survivors")
 if not obj:finish();return
 var p:=w._get_local_player();var a:Dictionary=obj.state.prisoners[0];var b:Dictionary=obj.state.prisoners[1]
 var old:Vector2=a.node.global_position
 p.global_position=old+Vector2(200.,100.);obj.tick(.1)
 ck(a.node.global_position==old and int(a.owner)==0,"no proximity auto-follow")
 p.global_position=old
 var press:=InputEventKey.new();press.keycode=KEY_E;press.pressed=true
 w._input(press)
 ck(int(a.owner)==p.player_index and int(a.owner_instance)==p.get_instance_id(),"actual E claims verified actor")
 # A reused numeric slot with a mismatched runtime identity must not
 # acquire a previous player's ownership automatically.
 a.owner_instance+=1;obj.tick(.1)
 ck(int(a.owner)==0 and a.node.get_meta("rescue_owner_slot")==0,"invalid former identity releases ordinary claim")
 p.global_position=a.node.global_position;w._input(press);ck(int(a.owner)==p.player_index,"ordinary E can reclaim")
 # A neutral scripted loss flag, not a damage simulation.
 a.dead=true;b.dead=true;obj.tick(.1)
 ck(obj.failed and not obj.done and not w._finished and w.phase=="station","both unavailable only fails current task")
 var remaining:=0
 for o in w.objectives:
  if o!=obj and not o.done and not o.failed:remaining+=1
 ck(remaining>0,"other generated tasks remain")
 w.queue_free();await get_tree().process_frame
 arr=await make_fixture();w=arr[0];obj=arr[1]
 ck(obj!=null and obj.state.prisoners.size()==2,"second actual fixture")
 if not obj:finish();return
 a=obj.state.prisoners[0];b=obj.state.prisoners[1];a.rescued=true;b.dead=true
 obj.tick(.1)
 ck(obj.done and not obj.failed and obj.state.rescue_partial and int(obj.state.rescued)==1,"one delivered qualifies existing partial-success rule")
 ck(w._objective_row_status(obj.index,obj)=="Спасено 1/2" and not w._finished,"truthful partial status, operation remains")
 finish()
func finish()->void:
 print("RESCUE_OWNER_STATE_RESULT checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
