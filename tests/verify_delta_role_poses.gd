extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failed:=false
var dst:=""
var w:MissionWorld
var p:PlayerEntity
var cam:Camera2D
var labels:Array[Label]=[]
func ck(value:bool,label:String)->void:
 print("DELTA_POSE ",label," ok=",value)
 if not value:failed=true
func _ready()->void:run.call_deferred()
func capture(id:String)->void:
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if img and not img.is_empty():img.save_png(dst+"/"+id+".png")
func wait_for(pred:Callable,seconds:float)->bool:
 var deadline:=Time.get_ticks_msec()+int(seconds*1000.)
 while not pred.call() and Time.get_ticks_msec()<deadline:await get_tree().process_frame
 return pred.call()
func clean()->void:
 for e in w.enemies():e.queue_free()
 for group in ["delta_game_warning","delta_game_traps","delta_game_bursts"]:
  for item in get_tree().get_nodes_in_group(group):item.queue_free()
 for label in labels:
  if is_instance_valid(label):label.queue_free()
 labels.clear()
 await get_tree().process_frame
func focus(position:Vector2,zoom:float=1.5)->void:
 cam.position=position;cam.zoom=Vector2.ONE*zoom;cam.reset_smoothing();cam.force_update_scroll()
func label_at(title:String,pt:Vector2)->void:
 var label:=Label.new();label.text=title;label.position=pt;label.add_theme_font_override("font",VietnamTheme.FONT_BOLD);label.add_theme_font_size_override("font_size",12);label.add_theme_color_override("font_color",Color("#dec995"));label.add_theme_color_override("font_outline_color",Color("#20251b"));label.add_theme_constant_override("outline_size",3);label.z_index=9
 w.add_child(label);labels.append(label)
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://delta-native-poses")
 DirAccess.make_dir_recursive_absolute(dst)
 w=WORLD.instantiate() as MissionWorld
 w.mission_seed=FactionRegistry.mark_seed(777,VietnamFaction.ID);w.difficulty_index=7;get_tree().root.add_child(w);get_tree().current_scene=w
 for i in 9:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 p=w._get_local_player();p.skin_id="leon";p.use_mouse_aim=false;p.set_physics_process(false)
 if p.airlift_active:p.finish_airlift()
 await clean()
 cam=Camera2D.new();get_tree().root.add_child(cam);cam.make_current()
 # Scenario 1: genuine native game actors, identical camera, all 8
 # facing directions. Frozen simulation is an art fixture only.
 var origin:Vector2=p.global_position
 var center:=origin;var best:=-10000
 for radius in [320.,460.,650.,850.,1050.]:
  for j in 24:
   var at:=origin+Vector2.from_angle(float(j)*TAU/24.)*float(radius)
   var score:=0
   for r in 3:
    for c in 8:
     var point:=at+Vector2(-203.+58.*c,-75.+68.*r)
     if w.is_spawn_pos_walkable(point,10.):score+=1
     if not w.current_room.is_ground_mark_surface(point,12.):score-=3
   for rec in w.current_room._tree_draw_records.values():
    var canopy:Vector2=rec.xf.origin
    if Rect2(at-Vector2(268,130),Vector2(536,260)).has_point(canopy):score-=2
   if score>best:best=score;center=at
 var dirs:Array[Vector2]=[Vector2.DOWN,Vector2(.707,.707),Vector2.RIGHT,Vector2(.707,-.707),Vector2.UP,Vector2(-.707,-.707),Vector2.LEFT,Vector2(-.707,.707)]
 var base_actors:=0
 for row in 3:
  label_at(["ЗАРАЖЁННЫЙ","С-7","ДЕЛЬТА · A"][row],center+Vector2(-318.,-100.+68.*row))
  for col in dirs.size():
   var pt:=center+Vector2(-203.+58.*col,-75.+68.*row)
   var actor:CreatureBase
   if row==0:actor=w.spawn_zombie(pt,"normal",false)
   elif row==1:actor=w.spawn_soviet(pt,"sov_rifle")
   else:actor=w.spawn_vietnam(pt,"vn_bamboo")
   if not is_instance_valid(actor):continue
   actor.set_physics_process(false);actor.velocity=Vector2.ZERO;actor.facing_direction=dirs[col]
   var vr=actor.visual_root
   if row==0:
    if vr.has_method("_sync_visuals"):vr._sync_visuals(.016)
   else:
    vr._last_direction=dirs[col];vr.refresh_human_pose()
   base_actors+=1
 p.global_position=center+Vector2(-203,132);p.facing_direction=Vector2(.707,.707);p.current_aim_direction=p.facing_direction
 if p.visual_root.has_method("_sync_visuals"):p.visual_root._sync_visuals(0.)
 label_at("LEON",center+Vector2(-318,107.))
 focus(center+Vector2(0,-5),1.04)
 for i in 4:await get_tree().process_frame
 ck(base_actors==24,"same real native actors and all eight orientations")
 await capture("faction_scale")
 await clean()
 # Scenario 2: actual existing NPC game state clocks, no direct warning
 # trigger. Tree anchor selected from real generated scenery, as in
 # feedback review; use NPC-sized clearance.
 var anchor:=Vector2.INF;var actor_at:=Vector2.INF;var adjacent:=Vector2.INF
 var recorded:Array[Vector2]=[]
 for rec in w.current_room._tree_draw_records.values():
  var xf:Transform2D=rec.xf
  recorded.append(w.current_room.to_global(xf.origin+Vector2(0.,25.)))
 recorded.sort_custom(func(a,b):return origin.distance_squared_to(a)<origin.distance_squared_to(b))
 for ref in recorded:
  if not w.current_room.is_ground_mark_surface(ref,12.):continue
  for step in [0.,12.,18.,22.]:
   for i in 12:
    var at:Vector2=ref+Vector2.from_angle(float(i)*TAU/12.)*float(step)
    if not w.is_spawn_pos_walkable(at,10.):continue
    var candidate:Vector2=w.current_room.delta_game_anchor(at)
    if not candidate.is_finite() or at.distance_to(candidate)>23.:continue
    for j in 12:
     var player_at:=candidate+Vector2.from_angle(float(j)*TAU/12.)*105.
     if not w.is_spawn_pos_walkable(player_at):continue
     anchor=candidate;actor_at=at;adjacent=player_at;break
    if anchor.is_finite():break
   if anchor.is_finite():break
  if anchor.is_finite():break
 ck(anchor.is_finite(),"existing native tree anchor")
 if not anchor.is_finite():get_tree().quit(1);return
 focus(anchor+Vector2(0,-12),1.55)
 p.global_position=adjacent
 var shadow:=w.spawn_vietnam(actor_at,"vn_shadow")
 var seen:bool=await wait_for(func():return shadow.role_tree_active(),5.)
 var phases:Dictionary={}
 if seen:
  while is_instance_valid(shadow) and shadow.role_tree_active():
   var phase:String=shadow.visual_root._tree_phase
   if phase in ["up","hold","down"] and not phases.has(phase) and (phase!="down" or shadow.visual_root._lift<12.5):
    phases[phase]=shadow.visual_root._lift
    await capture("shadow_"+phase)
   await get_tree().process_frame
  await wait_for(func():return shadow.visual_root._tree_phase=="ground",.65)
 ck(seen and phases.has("up") and phases.has("hold") and phases.has("down") and float(phases.hold)>float(phases.up) and float(phases.hold)>float(phases.down) and shadow.visual_root._tree_phase=="ground","natural Shadow climb, hold, descent and returned pose")
 await clean()
 var area:=adjacent
 focus(area,1.55);p.global_position=area+Vector2(0,40.)
 var gong:=w.spawn_vietnam(area,"vn_gong")
 seen=await wait_for(func():return gong.role_visual_active(),4.)
 var beats:Dictionary={}
 if seen:
  p.global_position=area+Vector2(0,125.)
  while is_instance_valid(gong) and not gong.is_dead and gong.role_visual_active():
   var beat:int=gong.visual_root._gong_beat
   if not beats.has(beat):
    beats[beat]=gong.visual_root._role_pose;await capture("gong_"+str(beat))
   await get_tree().process_frame
 ck(seen and beats.size()==3 and gong.is_dead,"natural Gong existing warning has three visual beats")
 await clean()
 # Separate clear part of the actual native map; the previous Gong fx
 # and dense canopy must not obscure the new state on the evidence frame.
 var guard_area:=center
 var guard_score:=-INF
 for offset in [Vector2.ZERO,Vector2(75,0),Vector2(-75,0),Vector2(0,70),Vector2(0,-70),Vector2(130,100),Vector2(-130,100)]:
  var trial:Vector2=center+offset
  if not w.is_spawn_pos_walkable(trial,12.) or not w.current_room.is_ground_mark_surface(trial,18.):continue
  var tree_distance:=INF
  for rec in w.current_room._tree_draw_records.values():
   var tree_pos:Vector2=rec.xf.origin
   tree_distance=minf(tree_distance,trial.distance_to(tree_pos))
  if tree_distance>guard_score:guard_score=tree_distance;guard_area=trial
 var away:=Vector2(guard_area.x,guard_area.y+760.) if guard_area.y+760.<MissionGenerator.MAP_HEIGHT-80. else Vector2(guard_area.x,guard_area.y-760.)
 p.global_position=away
 var thunder:=w.spawn_vietnam(guard_area,"vn_thunder")
 thunder.setup_faction_patrol(PackedVector2Array([guard_area]),0,700)
 var ready:bool=await wait_for(func():return thunder.role_clock<=0.,4.)
 if ready:
  thunder.take_damage(thunder.health*.58,null,Vector2.ZERO,"qa_visual_state")
  seen=await wait_for(func():return thunder.role_guard_active() and thunder.visual_root._guard_blend>.75,.65)
  if seen:
   focus(thunder.global_position+Vector2(0,-15),1.55);await get_tree().process_frame;await capture("thunder_guard")
  var released:bool=await wait_for(func():return not thunder.role_guard_active() and thunder.visual_root._guard_release>.02,3.)
  if released:
   focus(thunder.global_position+Vector2(0,-15),1.55);await get_tree().process_frame;await capture("thunder_release")
  ck(seen and released,"natural existing Thunder damage reaction has entry and exit")
 else:ck(false,"Thunder existing reaction became available")
 await clean()
 # Scenario 3: all three presentation phases on existing replica pose fields
 # plus unchanged twelve-part sizes. No new network packet format.
 p.global_position=area+Vector2(0,250.)
 for rod in ["vn_shadow","vn_thunder","vn_gong"]:
  var actor:=w.spawn_vietnam(area,rod)
  actor.set_physics_process(false);actor.set_meta("network_visual_puppet",true)
  var rig=actor.visual_root._body_rig
  var dims:Dictionary={}
  for key in rig.ORDER:dims[key]=rig._zones[key].get_meta("dims")
  if rod=="vn_shadow":
   actor.apply_wire_pose(Vector3i(0,64,1))
   await get_tree().create_timer(.2).timeout
   ck(actor.visual_root._tree_phase=="hold" and actor.visual_root._lift>10.,"Shadow replica phase from existing field")
   actor.apply_wire_pose(Vector3i(0,0,0))
   await get_tree().create_timer(.4).timeout
   ck(actor.visual_root._tree_phase=="ground","replica leaves tree visual")
  elif rod=="vn_thunder":
   actor.apply_wire_pose(Vector3i(0,0,4))
   await get_tree().create_timer(.2).timeout
   ck(actor.visual_root._guard_blend>.75,"Thunder replica shield and pose")
   actor.apply_wire_pose(Vector3i(0,0,0))
   await get_tree().create_timer(.4).timeout
   ck(actor.visual_root._guard_blend<.05,"replica returns to idle")
  else:
   actor.apply_wire_pose(Vector3i(0,24,0))
   await get_tree().create_timer(.08).timeout
   ck(actor.visual_root._gong_beat==2 and actor.visual_root._role_pose=="gong","Gong replica phase from existing warning fraction")
  var same:bool=rig._zones.size()==12
  for key in rig.ORDER:same=same and dims[key]==rig._zones[key].get_meta("dims")
  ck(same,"unchanged 12 base part dimensions through role pose")
  actor.queue_free();await get_tree().process_frame
 print("DELTA_POSE_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
