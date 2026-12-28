extends Node
## Existing fictional warehouse inspection and record delivery on real sites.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 print("WAREHOUSE_SITE ",label," ok=",ok)
 if not ok:failures+=1
func _run()->void:
 var seed_value:=-1
 var chosen_level:=2
 for level in [2,5,8]:
  var found:=false
  for seed in range(1,81):
   if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return str(st.objective.mode)=="destroy"):continue
   var plan:=MissionGenerator.generate(seed,level)
   for st in plan.stations:
    if str(st.objective.mode)!="destroy":continue
    var site:Dictionary=plan.mission_sites.get(int(st.index),{})
    print("WAREHOUSE_PLAN seed=",seed," level=",level," expanded=",not site.is_empty()," border=",site.get("border_count",0))
    if site.is_empty():continue
    check(site.parts.any(func(part):return part.role=="warehouse_admin" and float(part.width)>=151.) and site.parts.any(func(part):return part.role=="warehouse_hall" and float(part.width)>=220.),"full-sized ledger office and loading hall")
    check(site.stage_points.size()==1 and site.inventory_points.size()==3 and site.parts.size()>=5 and site.border_count>=2 and site.access_path.size()>=2,"native warehouse facilities and four actual work positions")
    if seed_value<0:seed_value=seed;chosen_level=level
    found=true
   if found:break
  check(found,"representative level %d contains authored warehouse site"%level)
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
  if obj.mode=="destroy" and not w.plan.mission_sites.get(obj.index,{}).is_empty():task=obj;break
 if not is_instance_valid(task):get_tree().quit(1);return
 var site:Dictionary=w.plan.mission_sites[task.index]
 var p:=w._get_local_player();p.set_physics_process(false)
 p.global_position=task.zone;w._tick_station(0.)
 var nav:RID=w.current_room.nav_region.get_navigation_map()
 var points:Array=[task.zone]+site.stage_points+site.inventory_points
 var walkable:=true
 for point in points:
  var path:=NavigationServer2D.map_get_path(nav,w.landing_pos,point,true)
  walkable=walkable and w.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
 check(walkable and task.cargo[0].box.global_position==site.stage_points[0] and task.state.inventory_points==site.inventory_points,"ledger and lots at actual authored positions, accessible")
 check(w.current_room.elevation_at(Vector2(site.anchor))>.75 and w.current_room._site_trails.has(site.access_path),"real terrain and connected approach")
 for part in site.parts:
  check(not w.is_spawn_pos_walkable(part.pos,0.),"physical prop "+str(part.role))
 var safe_targets:=true
 for group in task.state.groups:
  for target in group:
   for part in site.parts:
    var rect:=Rect2(Vector2(part.pos)-Vector2(part.foot)*.5,part.foot)
    safe_targets=safe_targets and not rect.grow(1.).has_point(target.global_position)
 check(safe_targets,"existing fictional targets do not overlap architecture")
 p.global_position=task.zone
 var opened:=w._open_field_terminal(p)
 check(opened,"original stock terminal opens at central office")
 if not opened:get_tree().quit(1);return
 var panel:Control=w._field_terminal
 for i in panel.puzzle.target.size():
  panel._pack_select(i);panel._pack_assign(int(panel.puzzle.target[i]))
 panel.command("confirm")
 p.global_position=site.inventory_points[0]
 w._hud.clear_messages();w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
 w._update_hud(1.);w._update_minimap(1.)
 if "--capture" in OS.get_cmdline_user_args():
  w.camera.zoom=Vector2(.86,.86)
  var screen_half:=get_viewport().get_visible_rect().size/w.camera.zoom*.5
  var center:=Vector2(site.compound_bounds.get_center())+Vector2(0,-25)
  w.camera.global_position=center.clamp(screen_half,Vector2(w.plan.map_width,w.plan.map_height)-screen_half);w.camera.reset_smoothing();w.camera.force_update_scroll()
  w._markers.queue_redraw()
  for i in 12:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-warehouse/capture.png")
 for i in [2,0,1]:
  p.global_position=site.inventory_points[i];task.tick(5.1)
 check(int(task.state.inventory_confirmed)==3,"all actual lots can be verified independently")
 p.global_position=site.stage_points[0];task.tick(.1)
 p.global_position=task.zone;task.tick(.1);task.tick(.1)
 check(task.stage==2 and task.cargo.is_empty() and task.field_terminal_offer().get("key","")=="warehouse_register","original accounting phase remains intact")
 print("WAREHOUSE_SITE_RESULT failures=",failures)
 w.queue_free();await get_tree().process_frame
 get_tree().quit(0 if failures==0 else 1)
