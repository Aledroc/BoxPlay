extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failed:=false
var dst:=""
var w:MissionWorld
var p:PlayerEntity
var anchor:=Vector2.INF
var cam:Camera2D
func ck(value:bool,label:String)->void:
 print("DELTA_CUE ",label," ok=",value)
 if not value:failed=true
func _ready()->void:run.call_deferred()
func capture(id:String)->void:
 for i in 3:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if img and not img.is_empty():img.save_png(dst+"/"+id+".png")
func wait_for(pred:Callable,seconds:float)->bool:
 var deadline:=Time.get_ticks_msec()+int(seconds*1000.)
 while not pred.call() and Time.get_ticks_msec()<deadline:
  await get_tree().process_frame
 return pred.call()
func cue(kind:String)->Node2D:
 for m in get_tree().get_nodes_in_group("delta_game_warning"):
  if is_instance_valid(m) and str(m.get("kind"))==kind and not bool(m.get("cancelled")):return m
 return null
func trap_node()->Node2D:
 for n in get_tree().get_nodes_in_group("delta_game_traps"):
  if is_instance_valid(n):return n
 return null
func clean()->void:
 for e in w.enemies():e.queue_free()
 for group in ["delta_game_warning","delta_game_traps"]:
  for item in get_tree().get_nodes_in_group(group):item.queue_free()
 await get_tree().process_frame
func focus(position:Vector2)->void:
 cam.position=position;cam.reset_smoothing();cam.force_update_scroll()
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://delta-cues")
 DirAccess.make_dir_recursive_absolute(dst)
 w=WORLD.instantiate() as MissionWorld
 w.mission_seed=FactionRegistry.mark_seed(777,VietnamFaction.ID);w.difficulty_index=7;get_tree().root.add_child(w);get_tree().current_scene=w
 for i in 9:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 p=w._get_local_player();p.set_physics_process(false)
 if p.airlift_active:p.finish_airlift()
 p.input_locked=false
 await clean()
 # Discover a real eligible tree point and an open neighboring position.
 var origin:=p.global_position
 var adjacent:=Vector2.INF
 var actor_at:=Vector2.INF
 var recorded:Array[Vector2]=[]
 for rec in w.current_room._tree_draw_records.values():
  var xf:Transform2D=rec.xf
  recorded.append(w.current_room.to_global(xf.origin+Vector2(0.,25.)))
 recorded.sort_custom(func(a,b):return origin.distance_squared_to(a)<origin.distance_squared_to(b))
 var terrain_ok:=0;var reachable:=0
 for ref in recorded:
  if not w.current_room.is_ground_mark_surface(ref,12.):continue
  terrain_ok+=1
  for step in [0.,12.,18.,22.]:
   for i in 12:
    var at:Vector2=ref+Vector2.from_angle(float(i)*TAU/12.)*float(step)
    if not w.is_spawn_pos_walkable(at,10.):continue
    var candidate:Vector2=w.current_room.delta_game_anchor(at)
    if not candidate.is_finite() or at.distance_to(candidate)>23.:continue
    reachable+=1
    for j in 12:
     var player_at:=candidate+Vector2.from_angle(float(j)*TAU/12.)*105.
     if not w.is_spawn_pos_walkable(player_at):continue
     anchor=candidate;actor_at=at;adjacent=player_at;break
    if anchor.is_finite():break
   if anchor.is_finite():break
  if anchor.is_finite():break
 print("DELTA_CUE_TREE_RECORDS total=",recorded.size()," terrain_ok=",terrain_ok," reachable=",reachable)
 ck(anchor.is_finite(),"actual native level tree anchor")
 if not anchor.is_finite():get_tree().quit(1);return
 cam=Camera2D.new();cam.zoom=Vector2.ONE*1.52;get_tree().root.add_child(cam);cam.make_current();focus(anchor)
 # Natural creation in the mission, same input path as the player.
 p.global_position=adjacent
 var weaver:=w.spawn_vietnam(actor_at,"vn_weaver")
 var created:bool=await wait_for(func():return is_instance_valid(trap_node()),7.)
 ck(created,"natural fictional zone")
 if not created:get_tree().quit(1);return
 weaver.set_physics_process(false)
 var active:=trap_node() as DeltaTrapEffect
 var origin2:=active.global_position
 focus(origin2)
 # Far E never changes the zone.
 ck(not w._request_delta_close(p) and not active.spent,"out of range")
 var ready:=false
 for i in 12:
  var at:=origin2+Vector2.from_angle(float(i)*TAU/12.)*49.
  if not w.is_spawn_pos_walkable(at,10.):continue
  p.global_position=at
  if w._delta_close_context(p):
   ready=true;break
 ck(ready,"native E context available")
 w._update_delta_close_prompt(p)
 ck(is_instance_valid(w._delta_close_prompt) and w._delta_close_prompt.visible,"native contextual prompt")
 await capture("delta_close_before")
 var event:=InputEventKey.new();event.keycode=KEY_E;event.pressed=true
 w._input(event)
 ck(active.closed and active.spent,"ordinary E closes only the offered digital marker")
 w._update_delta_close_prompt(p)
 ck(w._delta_close_prompt.visible and w._delta_close_prompt.text=="ЗОНА ЗАКРЫТА","offer replaced by confirmed status")
 await capture("delta_close_after")
 p.global_position=origin2
 await get_tree().create_timer(.25).timeout
 ck(not p.has_status(DamageSystem.STATUS_SLOW) and not w._request_delta_close(p),"no future status and repeated request is no-op")
 # Untouched zone retains the original effect (not an unconditional removal).
 await clean()
 p.global_position=adjacent
 var untouched:=w.spawn_delta_trap(origin2,null)
 p.global_position=origin2
 var spent:bool=await wait_for(func():return is_instance_valid(untouched) and untouched.spent,.8)
 ck(spent and not untouched.closed and p.has_status(DamageSystem.STATUS_SLOW),"existing unchanged status path")
 print("DELTA_CLOSE_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
