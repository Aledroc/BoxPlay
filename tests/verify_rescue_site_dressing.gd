extends Node
## Existing rescue tasks in actual authored, navigable environment.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 print("RESCUE_SITE ",label," ok=",ok)
 if not ok:failures+=1
func _run()->void:
 var seed_value:=-1
 var chosen_level:=2
 for level in [2,5,8]:
  var found:=false
  for seed in range(1,81):
   if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return str(st.objective.mode)=="rescue"):continue
   var plan:=MissionGenerator.generate(seed,level)
   for st in plan.stations:
    if str(st.objective.mode)!="rescue":continue
    var site:Dictionary=plan.mission_sites.get(int(st.index),{})
    print("RESCUE_PLAN seed=",seed," level=",level," expanded=",not site.is_empty()," border=",site.get("border_count",0))
    if site.is_empty():continue
    check(site.parts.any(func(part):return part.role=="rescue_intake" and float(part.width)>=180.) and site.parts.any(func(part):return part.role=="rescue_rest" and float(part.width)>=187.),"human-scale registration and recovery rooms")
    check(site.stage_points.size()==2 and site.rescue_prep_points.size()==2 and site.parts.size()>=4 and site.border_count>=2 and site.access_path.size()>=2,"holding and recovery compound with actual work positions")
    if seed_value<0:seed_value=seed;chosen_level=level
    found=true
   if found:break
  check(found,"representative level %d contains authored rescue site"%level)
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
  if obj.mode=="rescue" and not w.plan.mission_sites.get(obj.index,{}).is_empty():task=obj;break
 if not is_instance_valid(task):get_tree().quit(1);return
 var site:Dictionary=w.plan.mission_sites[task.index]
 var p:=w._get_local_player();p.set_physics_process(false)
 p.global_position=task.zone;w._tick_station(0.)
 var nav:RID=w.current_room.nav_region.get_navigation_map()
 var points:Array=[task.zone,site.stage_points[1]]+site.rescue_prep_points
 var walkable:=true
 for point in points:
  var path:=NavigationServer2D.map_get_path(nav,w.landing_pos,point,true)
  walkable=walkable and w.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
 check(walkable and Vector2(task.rescue_prep_offer(0).pos)==site.rescue_prep_points[0] and Vector2(task.rescue_prep_offer(1).pos)==site.rescue_prep_points[1],"all three actual work points and original cage reachable")
 check(w.current_room.elevation_at(Vector2(site.anchor))>.75 and w.current_room._site_trails.has(site.access_path),"real terrain and connected approach")
 for part in site.parts:
  check(not w.is_spawn_pos_walkable(part.pos,0.),"physical prop "+str(part.role))
 for i in 2:
  p.global_position=site.rescue_prep_points[i]
  check(w._perform_rescue_prepare(p,task.index*2+i),"actual preparation E "+str(i))
 for foe in w.enemies():foe.queue_free()
 await get_tree().process_frame
 task.tick(float(task.route[0][3])+.1)
 check(task.stage==1 and task.checkpoint==site.stage_points[1],"original key phase uses authored cabinet approach")
 p.global_position=task.checkpoint
 task.tick(.1)
 p.global_position=task.zone;task.tick(2.1)
 check(bool(task.state.get("cage_opened",false)) and not task.state.get("prisoners",[]).is_empty(),"original cage opens and actual survivors released")
 w._hud.clear_messages()
 w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
 w._update_hud(1.);w._update_minimap(1.);w._update_rescue_prompt(p)
 if "--capture" in OS.get_cmdline_user_args():
  w.camera.global_position=Vector2(site.compound_bounds.get_center()).lerp(task.zone,.2)+Vector2(0,-25);w.camera.zoom=Vector2(.86,.86);w.camera.reset_smoothing();w.camera.force_update_scroll()
  w._markers.queue_redraw()
  for i in 12:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-rescue/capture.png")
 print("RESCUE_SITE_RESULT failures=",failures)
 w.queue_free();await get_tree().process_frame
 get_tree().quit(0 if failures==0 else 1)
