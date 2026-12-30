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
 # Scenario 1: actual environment roles use their existing AI clocks,
 # not manually invoked warning/complete methods.
 p.global_position=adjacent
 var shadow:=w.spawn_vietnam(actor_at,"vn_shadow")
 var seen:bool=await wait_for(func():return is_instance_valid(cue("tree")),5.)
 ck(seen,"Shadow naturally reaches real scenery cue")
 if seen:
  await capture("delta_tree")
  # Player stays outside the shown fictional event boundary.
  ck(p.global_position.distance_to(anchor)>36.,"player outside indicated area")
  var health:float=p.health
  var end:bool=await wait_for(func():return not is_instance_valid(cue("tree")),2.)
  ck(end and is_equal_approx(p.health,health),"tree cue finishes without affecting outside player")
 await clean()
 p.global_position=adjacent
 var weaver:=w.spawn_vietnam(actor_at,"vn_weaver")
 seen=await wait_for(func():return is_instance_valid(cue("trap")),5.)
 ck(seen,"Weaver naturally starts a different scenery cue")
 if seen:
  await capture("delta_trap_warning")
  var created:bool=await wait_for(func():return is_instance_valid(trap_node()),3.)
  ck(created,"persistent fictional game zone created from natural cue")
  if created:
   weaver.set_physics_process(false)
   var active:=trap_node()
   await capture("delta_trap_active")
   ck(not bool(active.get("spent")) and not p.has_status(DamageSystem.STATUS_SLOW),"zone idle while outside")
   var health:float=p.health
   p.global_position=active.global_position
   var entered:bool=await wait_for(func():return is_instance_valid(active) and bool(active.get("spent")),1.)
   ck(entered and p.has_status(DamageSystem.STATUS_SLOW) and is_equal_approx(p.health,health),"existing slow state, not HP loss")
   await capture("delta_trap_spent")
 await clean()
 p.clear_status(DamageSystem.STATUS_SLOW)
 # Scenario 2: natural group states, ordinary warning, guard. No real-life
 # combat/equipment assumption: virtual roles only.
 var area:=adjacent
 focus(area)
 p.global_position=area+Vector2(0,100.)
 var bamboo:=w.spawn_vietnam(area+Vector2(-38,30),"vn_bamboo")
 var magpie:=w.spawn_vietnam(area+Vector2(-52,-25),"vn_magpie")
 var elder:=w.spawn_vietnam(area+Vector2(40,-25),"vn_elder")
 var support_seen:=false;var command_seen:=false;var action_seen:=false;var buff_seen:=false
 var deadline:=Time.get_ticks_msec()+5000
 var captured:=false
 while Time.get_ticks_msec()<deadline and not (support_seen and command_seen and action_seen and buff_seen):
  support_seen=support_seen or is_instance_valid(cue("support"))
  command_seen=command_seen or is_instance_valid(cue("command"))
  action_seen=action_seen or is_instance_valid(cue("action"))
  buff_seen=buff_seen or bamboo.role_buff_active() or elder.role_buff_active()
  if not captured and is_instance_valid(cue("support")) and is_instance_valid(cue("command")):
   captured=true;await capture("delta_group")
  await get_tree().process_frame
 ck(support_seen and command_seen and action_seen and buff_seen,"natural support, command, ordinary cue and actual buff states")
 if not captured:await capture("delta_group")
 await clean()
 p.global_position=area+Vector2(0,40.)
 var gong:=w.spawn_vietnam(area,"vn_gong")
 seen=await wait_for(func():return is_instance_valid(cue("gong")),4.)
 ck(seen,"Gong natural distinct cue")
 if seen:
  await capture("delta_gong")
  p.global_position=area+Vector2(0,125.)
  var outside_hp:float=p.health
  var ended:bool=await wait_for(func():return not is_instance_valid(gong) or gong.is_dead,3.)
  ck(ended and is_equal_approx(p.health,outside_hp),"gong event ends, outside player unaffected")
 await clean()
 # Scenario 3: presentation cancellation and replica visual state. Existing
 # event transport shape, no remote health/status mutations.
 p.global_position=area+Vector2(0,55.)
 var ordinary:=w.spawn_vietnam(area,"vn_bamboo")
 seen=await wait_for(func():return is_instance_valid(cue("action")),4.)
 ck(seen,"ordinary game action has footprint")
 if seen:
  var mark:=cue("action")
  var token:int=int(mark.get("cue_token"))
  ordinary.apply_status(DamageSystem.STATUS_STUN,1.)
  var canceled:bool=await wait_for(func():return not is_instance_valid(mark) or bool(mark.get("cancelled")),.6)
  ck(canceled,"existing stun cancels purely visual cue")
  ordinary.set_physics_process(false)
  var replica:=w.present_delta_warning(area+Vector2(50,0),1.,"command",true,token+1)
  ck(is_instance_valid(replica) and int(replica.get("cue_token"))==token+1,"replica warning token accepted by presentation")
  w._cancel_delta_warning_token(token+1)
  ck(bool(replica.get("cancelled")),"replica cancel path")
 var replica_trap:=DeltaTrapEffect.new();replica_trap.visual_replica=true;w.entities.add_child(replica_trap);replica_trap.global_position=p.global_position
 var hp:float=p.health
 await get_tree().create_timer(.2).timeout
 ck(is_equal_approx(p.health,hp) and not p.has_status(DamageSystem.STATUS_SLOW),"visual trap replica cannot write gameplay state")
 print("DELTA_CUE_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
