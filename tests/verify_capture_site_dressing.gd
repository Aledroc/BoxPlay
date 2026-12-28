extends Node
## Native capture location, actual existing preparation, banner and registry.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 print("CAPTURE_SITE ",label," ok=",ok)
 if not ok:failures+=1
func _run()->void:
 var seed_value:=-1
 var chosen_level:=2
 for level in [2,5,8]:
  var found:=false
  for seed in [4,13,22,777,7,9,1,2,3,431,14,27,19,23,29,30]:
   if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return str(st.objective.mode)=="flag"):continue
   var plan:=MissionGenerator.generate(seed,level)
   for station in plan.stations:
    if str(station.objective.mode)!="flag":continue
    var site:Dictionary=plan.mission_sites.get(int(station.index),{})
    print("CAPTURE_PLAN seed=",seed," level=",level," expanded=",not site.is_empty()," border=",site.get("border_count",0))
    if site.is_empty():continue
    var count:int=plan.props.filter(func(prop):return int(prop.get("site_index",-1))==int(station.index)).size()
    check(site.parts.any(func(part):return part.role=="journal_kiosk" and float(part.width)>=180.) and site.parts.any(func(part):return part.role=="banner_store" and float(part.width)>=142.),"human-scale two work buildings")
    check(site.stage_points.size()==2 and site.border_count>=2 and site.parts.size()>=6 and count==site.parts.size()+2 and site.access_path.size()>=2,"complete signal post with actual work positions")
    check(Vector2(site.anchor).distance_to(Vector2(station.pos))<=211. and site.stage_points[0].distance_to(site.stage_points[1])>=110.,"original flag pole and separate journal/banner")
    if seed_value<0:seed_value=seed;chosen_level=level
    found=true
   if found:break
  check(found,"representative level %d contains authored capture site"%level)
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
  if obj.mode=="flag" and not w.plan.mission_sites.get(obj.index,{}).is_empty():task=obj;break
 if not is_instance_valid(task):get_tree().quit(1);return
 var site:Dictionary=w.plan.mission_sites[task.index]
 var p:=w._get_local_player();p.set_physics_process(false)
 p.global_position=task.zone;w._tick_station(0.)
 var nav:RID=w.current_room.nav_region.get_navigation_map()
 var points:Array=[task.zone,task.state.capture_site,task.cargo[0].box.global_position]
 var walkable:=true
 for point in points:
  var path:=NavigationServer2D.map_get_path(nav,w.landing_pos,point,true)
  walkable=walkable and w.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
 check(walkable and points[1]==site.stage_points[0] and points[2]==site.stage_points[1],"all three actual points accessible and use authored anchors")
 check(w.current_room.elevation_at(Vector2(site.anchor))>.6 and w.current_room._site_trails.has(site.access_path),"real slope and existing-route connection")
 for part in site.parts:
  check(not w.is_spawn_pos_walkable(part.pos,0.),"physical prop "+str(part.role))
 p.global_position=points[1]+Vector2(0,20)
 w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
 w._update_hud(1.);w._update_minimap(1.);w._update_capture_flag_visuals();w._update_dispatch_prompt(p)
 if "--capture" in OS.get_cmdline_user_args():
  w.camera.global_position=Vector2(site.anchor).lerp(task.zone,.3)+Vector2(0,-25);w.camera.zoom=Vector2(.86,.86);w.camera.reset_smoothing();w.camera.force_update_scroll()
  w._markers.queue_redraw()
  for i in 12:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-compound/capture.png")
 p.global_position=points[1]
 check(w._perform_capture_prepare(p,task.index),"actual E opens journal")
 for foe in w.enemies():foe.queue_free()
 await get_tree().process_frame
 p.global_position=points[2];task.tick(.1)
 check(p.carrying_cargo,"pickup from actual banner store")
 p.global_position=task.zone;task.tick(.1)
 for foe in w.enemies():foe.queue_free()
 await get_tree().process_frame
 task.tick(float(task.route[0][3])+.1)
 check(task.stage==2 and bool(task.state.capture_delivered) and bool(task.state.capture_site_ready) and task.field_terminal_offer().get("key","")=="capture_register","original registry enabled after independent preparation and delivery")
 print("CAPTURE_SITE_RESULT failures=",failures)
 w.queue_free();await get_tree().process_frame
 get_tree().quit(0 if failures==0 else 1)
