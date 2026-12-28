extends Node
## Fictional radio compound and original cargo / control-note actions.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 print("RADIO_SITE ",label," ok=",ok)
 if not ok:failures+=1
func _run()->void:
 var seed_value:=-1
 var chosen_level:=2
 for level in [2,5,8]:
  var found:=false
  for seed in range(1,81):
   if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return str(st.objective.mode)=="upload"):continue
   var plan:=MissionGenerator.generate(seed,level)
   for st in plan.stations:
    if str(st.objective.mode)!="upload":continue
    var site:Dictionary=plan.mission_sites.get(int(st.index),{})
    print("RADIO_PLAN seed=",seed," level=",level," expanded=",not site.is_empty()," border=",site.get("border_count",0))
    if site.is_empty():continue
    check(site.parts.any(func(part):return part.role=="radio_power" and float(part.width)>=153.) and site.parts.any(func(part):return part.role=="radio_record" and float(part.width)>=192.),"human-scale service bay and radio room")
    check(site.stage_points.size()==2 and site.parts.size()>=4 and site.border_count>=2 and site.access_path.size()>=2,"native radio compound with actual two work positions")
    if seed_value<0 or level==5:seed_value=seed;chosen_level=level
    found=true
   if found:break
  check(found,"representative level %d contains authored radio site"%level)
 if seed_value<0:get_tree().quit(1);return
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=seed_value;w.difficulty_index=chosen_level
 add_child(w)
 var deadline:=Time.get_ticks_msec()+30000
 while w.phase!="station" and Time.get_ticks_msec()<deadline:await get_tree().process_frame
 if w.phase!="station":get_tree().quit(1);return
 w.set_process(false);w.set_physics_process(false)
 var task:MissionObjective
 for obj in w.objectives:
  if obj.mode=="upload" and not w.plan.mission_sites.get(obj.index,{}).is_empty():task=obj;break
 if not is_instance_valid(task):get_tree().quit(1);return
 var site:Dictionary=w.plan.mission_sites[task.index]
 var p:=w._get_local_player();p.set_physics_process(false)
 p.global_position=task.zone;w._tick_station(0.)
 var nav:RID=w.current_room.nav_region.get_navigation_map()
 var points:Array=[task.zone]+site.stage_points
 for i in 2:
  var part:Dictionary=site.parts[i]
  var rel:Vector2=Vector2(site.stage_points[i])-Vector2(part.pos)
  check(rel.y>=-.1 and (rel.y>=40. or absf(rel.x)>float(part.width)*.5),"action remains outside roof projection")
 var walkable:=true
 for point in points:
  var path:=NavigationServer2D.map_get_path(nav,w.landing_pos,point,true)
  walkable=walkable and w.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
 check(walkable and task.cargo[0].box.global_position==site.stage_points[0] and task.state.upload_record_pos==site.stage_points[1],"all three actual positions use authored anchors and are reachable")
 check(w.current_room.elevation_at(Vector2(site.anchor))>.75 and w.current_room._site_trails.has(site.access_path),"real terrain and connected approach")
 for part in site.parts:
  check(not w.is_spawn_pos_walkable(part.pos,0.),"physical prop "+str(part.role))
 p.global_position=site.stage_points[1]+Vector2(0,22)
 w._hud.clear_messages()
 w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
 w._update_hud(1.);w._update_minimap(1.);w._update_dispatch_prompt(p)
 check(w._hud.command_surface._navigation_title().to_lower()=="терминал · контрольная запись","course names the actual note rather than duplicate terminal")
 if "--capture" in OS.get_cmdline_user_args():
  w.camera.zoom=Vector2(.80,.80)
  var screen_half:=get_viewport().get_visible_rect().size/w.camera.zoom*.5
  var frame:Rect2=Rect2(site.compound_bounds).merge(Rect2(p.global_position-Vector2(55,70),Vector2(110,140)))
  var center:=frame.get_center()+Vector2(0,-15)
  w.camera.global_position=center.clamp(screen_half,Vector2(w.plan.map_width,w.plan.map_height)-screen_half);w.camera.reset_smoothing();w.camera.force_update_scroll()
  w._markers.queue_redraw()
  for i in 12:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-radio/capture.png")
 p.global_position=site.stage_points[1]
 var opened:=w._open_field_terminal(p)
 check(opened,"actual fictional control note opens")
 if not opened:get_tree().quit(1);return
 var panel:Control=w._field_terminal
 for i in panel.puzzle.target.size():
  panel.cursor=i
  while int(panel.puzzle.values[i])!=int(panel.puzzle.target[i]):panel.command("up")
 panel.command("confirm")
 p.global_position=site.stage_points[0];task.tick(.1)
 p.global_position=task.zone;task.tick(.1)
 p.global_position=site.stage_points[1]+Vector2(120,120)
 task.tick(18.1)
 check(task.stage==2 and bool(task.state.upload_record_ready) and bool(task.state.upload_cargo_ready),"original independent cargo and note enable original next stage")
 print("RADIO_SITE_RESULT failures=",failures)
 w.queue_free();await get_tree().process_frame
 get_tree().quit(0 if failures==0 else 1)
