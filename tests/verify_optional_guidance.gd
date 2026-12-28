extends Node
var failures:=0
var ordinary_pings:=0
func check(ok:bool,msg:String)->void:
 print("OPTIONAL_GUIDANCE ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;add_child(w)
 await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.set_physics_process(false)
 var idx:=-1
 for i in w.side_jobs.size():
  if w.side_jobs[i].id=="side_waypost":idx=i;break
 if idx<0:check(false,"waypost generated");get_tree().quit(1);return
 var post=w.side_jobs[idx]
 var hud=w._hud
 w._update_minimap(1.)
 hud.set_insertion_hud_alpha(1.)
 hud.command_surface.set_reveal(1.)
 hud.toggle_tactical_map()
 for i in 4:await get_tree().process_frame
 var map:Control=hud.tactical_map
 var m:=InputEventMouseButton.new();m.button_index=MOUSE_BUTTON_RIGHT;m.pressed=true
 m.position=post.pin()/map.map_size*map.size
 hud._on_map_gui_input(m)
 print("OPTIONAL_FIXTURE map visible=",hud._tactical_panel.visible," size=",map.size," clicked=",m.position," tracked=",hud.tracked_side_index," desired=",idx," records=",map.objective_data.size())
 var selected:bool=hud.tracked_side_index==idx and hud.tracked_side().get("pos",Vector2.ZERO)==post.map_pos
 hud._on_map_gui_input(m)
 var deselect:bool=hud.tracked_side_index==-1
 hud._on_map_gui_input(m)
 hud.map_ping_requested.connect(func(_point):ordinary_pings+=1)
 var ping:=InputEventMouseButton.new();ping.button_index=MOUSE_BUTTON_LEFT;ping.pressed=true;ping.position=m.position
 hud._on_map_gui_input(ping)
 check(ordinary_pings==1 and selected and deselect and hud.tracked_side_index==idx,"actual map right-click toggles route")
 hud.toggle_tactical_map()
 p.global_position=post.map_pos
 var opened:=w._open_field_terminal(p)
 if not opened:check(false,"real terminal");get_tree().quit(1);return
 var panel:Control=w._field_terminal
 for v in panel.puzzle.target:panel.cursor=int(v);panel.command("confirm")
 p.global_position=post.radio_pos;post.tick(4.)
 w._refresh_station_focus(p.global_position)
 w._update_minimap(1.);w._markers.queue_redraw()
 var live:bool=hud.tracked_side().get("pos",Vector2.ZERO)==post.radio_pos and String(hud.tracked_side().get("status","")).contains("40%") and bool(hud.tracked_side().get("background_processing",false)) and not post.done
 w.camera.global_position=post.zone+Vector2(0,20);w.camera.reset_smoothing();w.camera.force_update_scroll();p.reset_physics_interpolation()
 for i in 12:await get_tree().process_frame
 if OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/optional-guidance.png")
 var expected:Vector2=hud.command_surface._objective_target(p)
 var free_route:bool=w.station_index>=0 and int(hud.command_surface._last_layout.get("navigation_distance",-1))==roundi(p.global_position.distance_to(expected)) and hud.command_surface._last_layout.get("navigation_title","")==hud.command_surface._navigation_title() and hud.tracked_side_index==idx and post.rings().is_empty()
 check(opened and live and free_route,"background progress remains tracked but compass returns to main task")
 var trophies:Array=[]
 for t in w._trophies:
  if is_instance_valid(t) and not t.is_collected:trophies.append(t)
 if trophies.size()<2:check(false,"two existing finds");get_tree().quit(1);return
 # Place two existing uncollected records at known comparison points, only
 # in this fixture. The real map uses exactly these existing records.
 trophies[0].global_position=post.zone+Vector2(650,0)
 trophies[1].global_position=post.zone+Vector2(1000,0)
 var before:bool=not w.is_trophy_surveyed(trophies[0].global_position)
 p.global_position=post.zone+Vector2(-160,120);post.tick(6.1);w._update_minimap(1.)
 var near:bool=false;var far:bool=false
 for t in map.trophies:
  if Vector2(t.pos).is_equal_approx(trophies[0].global_position):near=bool(t.surveyed)
  if Vector2(t.pos).is_equal_approx(trophies[1].global_position):far=bool(t.surveyed)
 check(before and post.done and near and not far and hud.tracked_side_index==-1 and w._side_bonus()>=post.bonus_xp,"completion reveals only nearby existing finds and clears route")
 print("OPTIONAL_GUIDANCE_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
