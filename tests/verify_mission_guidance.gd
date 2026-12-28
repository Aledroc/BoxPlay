extends Node
var failures:=0
func check(ok:bool,what:String)->void:
 print("GUIDANCE ",what," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var seed_value:=-1
 for n in range(1,81):
  if MissionGenerator.generate_summary(n,2).stations.any(func(s):return str(s.objective.mode)=="deliver"):seed_value=n;break
 if seed_value<0:get_tree().quit(1);return
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=seed_value;w.difficulty_index=2;add_child(w);await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.set_physics_process(false)
 var task:MissionObjective
 for obj in w.objectives:
  if obj.mode=="deliver":task=obj;break
 if not task:get_tree().quit(1);return
 # Actual local HUD and field console point to the same desk.
 var desk:Vector2=task.state.dispatch_base
 p.global_position=desk;w._tick_station(0.);w.station_index=task.index
 w._update_dispatch_prompt(p);w._update_station_markers();w._update_minimap(1.)
 var surf:Control=w._hud.command_surface;surf.set_reveal(1.)
 w.camera.global_position=desk+Vector2(0,-12);w.camera.force_update_scroll()
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var nav:bool=surf._navigation_title()=="Терминал · Ведомость" and surf._objective_target(p).distance_to(desk)<.1 and str(w._dispatch_prompt.text).contains("[E]")
 var clicked:bool=w._open_field_terminal(p)
 check(nav and clicked and w._field_terminal_obj==task,"actual task title, marker, hint and E panel refer to same desk")
 if clicked:w._close_field_terminal()
 if "--capture" in OS.get_cmdline_user_args():
  await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/guidance-task.png")
 # Offer for a different fictional task must supersede its former checkpoint.
 # No actual interaction effects are advanced in this scenario.
 var other:=MissionObjective.new()
 other.setup(w,0,{"mode":"nests","title":"ГНЕЗДА"},{"time":30.},desk+Vector2(180,0))
 other.route=MissionObjective.ROUTES["nests"];other.state={"started":true};other.checkpoint=other.zone+Vector2(100,80)
 var marker:Vector2=w._objective_map_data(0,other).pos
 check(marker.is_equal_approx(other.zone) and not marker.is_equal_approx(other.checkpoint),"all available field-terminal offers use their actual marker, not prior checkpoint")
 w.phase="extraction";w.extraction_state="idle";p.global_position=w.extract_pos+Vector2(200,100)
 w._update_station_markers();w._update_minimap(1.)
 w.camera.global_position=p.global_position;w.camera.force_update_scroll()
 await get_tree().process_frame;await RenderingServer.frame_post_draw
 var layout:Dictionary=surf._last_layout
 var label_ok:bool=layout.get("navigation_title","")=="Терминал эвакуации" and int(layout.get("navigation_distance",-1))==roundi(p.global_position.distance_to(w._extraction_console_position()))
 var rect:Rect2=layout.get("bearing",Rect2());var objrect:Rect2=layout.get("objective",Rect2());var header:Rect2=layout.get("radio_header",Rect2())
 check(label_ok and not rect.intersects(objrect) and not rect.intersects(header) and w._active_objective_description().to_lower().contains("терминал") and surf._display_item_name("Pistol")=="Пистолет","extraction navigation points to console and compact panels do not overlap")
 if "--capture" in OS.get_cmdline_user_args():get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/guidance.png")
 print("GUIDANCE_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
