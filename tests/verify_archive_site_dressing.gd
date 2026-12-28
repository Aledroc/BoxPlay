extends Node
## Three representative generated plans and actual archive actions in Godot.
const WORLD:=preload("res://world/missions/mission_world.tscn")
const INSPECT:=preload("res://tests/inspect_puzzle_driver.gd")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 print("ARCHIVE_SITE ",label," ok=",ok)
 if not ok:failures+=1
func _run()->void:
 var seed_value:=-1
 var chosen_level:=2
 for level in [2,5,8]:
  var found:=false
  for seed in range(1,81):
   if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return str(st.objective.mode)=="boss"):continue
   var plan:=MissionGenerator.generate(seed,level)
   for station in plan.stations:
    if str(station.objective.mode)!="boss":continue
    var site:Dictionary=plan.mission_sites.get(int(station.index),{})
    print("ARCHIVE_PLAN seed=",seed," level=",level," expanded=",not site.is_empty()," border=",site.get("border_count",0))
    if site.is_empty():continue
    var count:int=plan.props.filter(func(prop):return int(prop.get("site_index",-1))==int(station.index)).size()
    check(site.parts.any(func(part):return part.role=="archive_hall" and float(part.width)>=199.) and site.parts.any(func(part):return part.role=="journal_chest" and float(part.width)>=149.),"real archive hall and receiving porch")
    check(site.stage_points.size()==2 and site.archive_points.size()==3 and site.parts.size()>=5 and site.border_count>=2 and count==site.parts.size()+2 and site.access_path.size()>=2,"archive courtyard and actual five work points")
    if seed_value<0:seed_value=seed;chosen_level=level
    found=true
   if found:break
  check(found,"representative level %d contains authored archive"%level)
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
  if obj.mode=="boss" and not w.plan.mission_sites.get(obj.index,{}).is_empty():task=obj;break
 if not is_instance_valid(task):get_tree().quit(1);return
 var site:Dictionary=w.plan.mission_sites[task.index]
 var p:=w._get_local_player();p.set_physics_process(false)
 p.global_position=task.zone;w._tick_station(0.)
 var nav:RID=w.current_room.nav_region.get_navigation_map()
 var points:Array=[task.zone]+site.stage_points+site.archive_points
 var walkable:=true
 for point in points:
  var path:=NavigationServer2D.map_get_path(nav,w.landing_pos,point,true)
  walkable=walkable and w.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
 check(walkable and task.checkpoint==site.stage_points[0],"walkable archive and actual inspection position")
 check(w.current_room.elevation_at(Vector2(site.anchor))>.75 and w.current_room._site_trails.has(site.access_path),"real terrain and connected approach")
 for part in site.parts:
  check(not w.is_spawn_pos_walkable(part.pos,0.),"physical prop "+str(part.role))
 p.global_position=task.checkpoint
 var opened:=w._open_field_terminal(p)
 check(opened and INSPECT.solve(w._field_terminal),"actual inspection at office")
 if not opened:get_tree().quit(1);return
 for foe in w.enemies():foe.queue_free()
 await get_tree().process_frame
 task.tick(float(task.route[0][3])+.1)
 if task.cargo.is_empty():get_tree().quit(1);return
 var pickup:Vector2=task.cargo[0].box.global_position
 check(pickup==site.stage_points[1],"journal sits by actual chest")
 p.global_position=pickup;task.tick(.1)
 p.global_position=task.zone;task.tick(.1)
 check(task.stage==2 and task.state.archive_points==site.archive_points,"actual archive roles bind to three record stations")
 p.global_position=site.archive_points[0]
 # Controlled time jumps skip ordinary notice TTL; discard only past-step notices in the capture.
 w._hud.clear_messages()
 w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
 w._update_hud(1.);w._update_minimap(1.);w._update_dispatch_prompt(p)
 if "--capture" in OS.get_cmdline_user_args():
  w.camera.global_position=Vector2(site.compound_bounds.get_center())+Vector2(0,-25);w.camera.zoom=Vector2(.86,.86);w.camera.reset_smoothing();w.camera.force_update_scroll()
  w._markers.queue_redraw()
  for i in 12:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-archive/capture.png")
 for foe in w.enemies():foe.queue_free()
 await get_tree().process_frame
 for i in [2,0,1]:
  p.global_position=task.state.archive_points[i]
  task.tick(float(task.route[2][3])/3.+.01)
 check(task.stage==2 and task.state.archive_step==3 and task.field_terminal_offer().get("key","")=="commander_chronicle","original chronology unlocked after real separate records")
 print("ARCHIVE_SITE_RESULT failures=",failures)
 w.queue_free();await get_tree().process_frame
 get_tree().quit(0 if failures==0 else 1)
