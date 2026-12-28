extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("MISSION_BEARING ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func refresh(w:MissionWorld,p:PlayerEntity)->Dictionary:
 w._update_minimap(1.);w._update_station_markers()
 w.camera.global_position=p.global_position;w.camera.reset_smoothing();w.camera.force_update_scroll();p.reset_physics_interpolation()
 for i in 12:await get_tree().process_frame
 return w._hud.command_surface._last_layout.duplicate()
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;add_child(w)
 await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false)
 w._hud.set_insertion_hud_alpha(1.)
 w._hud.command_surface.set_reveal(1.)
 w._update_minimap(1.)
 var surf:Control=w._hud.command_surface
 var target:Vector2=surf._objective_target(p)
 p.facing_direction=Vector2.RIGHT
 p.global_position=target+Vector2(0,200.)
 var north:=await refresh(w,p)
 p.global_position=target-Vector2(0,200.)
 var south:=await refresh(w,p)
 check(int(north.get("navigation_bearing",-1))==0 and int(south.get("navigation_bearing",-1))==180 and Vector2(north.navigation_direction).is_equal_approx(Vector2.UP) and Vector2(south.navigation_direction).is_equal_approx(Vector2.DOWN),"north and south distinct with unchanged operative facing")
 if OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/compass-south.png")
 if w.side_jobs.is_empty():check(false,"generated optional job");get_tree().quit(1);return
 var job=w.side_jobs[0]
 w._hud.set_tracked_side(0)
 p.global_position=job.pin()-Vector2(120.,0.)
 var optional:=await refresh(w,p)
 check(int(optional.get("navigation_bearing",-1))==90 and int(optional.navigation_distance)==120 and Vector2(optional.navigation_direction).is_equal_approx(Vector2.RIGHT) and String(optional.navigation_title)==("Терминал · "+str(w._hud.tracked_side().get("terminal_caption","")).capitalize() if bool(w._hud.tracked_side().get("terminal_ready",false)) else String(job.map_label()).capitalize()),"selected optional points east to actual job")
 w.phase="extraction";w.extraction_state="holding"
 p.global_position=w.extract_pos+Vector2(120.,0.)
 var evac:=await refresh(w,p)
 p.global_position=w.extract_pos
 var arrived:=await refresh(w,p)
 check(w._hud.tracked_side_index==-1 and int(evac.get("navigation_bearing",-1))==270 and Vector2(evac.navigation_direction).is_equal_approx(Vector2.LEFT) and bool(arrived.get("navigation_at_target",false)) and int(arrived.navigation_distance)==0 and int(arrived.navigation_bearing)==-1,"evac overrides optional and arrival has no false direction")
 print("MISSION_BEARING_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
