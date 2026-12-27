extends Node
var failures:=0
func check(ok:bool,label:String)->void:
 print("EXTRACT_CONSOLE ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;add_child(w);w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="extraction"
 var p:PlayerEntity=w.players[0];p.set_physics_process(false)
 if p.airlift_active:p.finish_airlift()
 p.input_locked=false;w._open_extraction()
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true
 p.global_position=w.extract_pos;w._update_extraction_terminal(p);w._input(e);w._tick_extraction(0.)
 check(w.extraction_state=="idle" and is_instance_valid(w._extract_terminal) and not w._extract_terminal_prompt.visible and w.current_room._pads_root.get_child_count()==1,"pad center does not call helicopter, console sprite exists")
 p.global_position=w._extraction_console_position()+Vector2(0.,20.);w._update_extraction_terminal(p)
 var prompt:=w._extract_terminal_prompt.visible
 if OS.get_cmdline_user_args().has("--capture"):
  w.camera.global_position=(w.extract_pos+w._extraction_console_position())*.5;w.camera.force_update_scroll()
  await get_tree().process_frame;await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-extraction-console.png")
 w._input(e);w._tick_extraction(0.);w._update_extraction_terminal(p)
 check(prompt and w.extraction_state=="holding" and w.extraction_timer>0. and not w._extract_terminal_prompt.visible,"near console E invokes existing helicopter process once")
 var before:=w.extraction_timer;w._input(e);w._tick_extraction(1.)
 check(w.extraction_state=="holding" and w.extraction_timer<before,"repeated E does not restart timer")
 var remaining:=w.extraction_timer;var wave_before:=w._extraction_wave_timer
 p.global_position=w.extract_pos+Vector2(310,0)
 w._tick_extraction(11.)
 check(is_equal_approx(w.extraction_timer,remaining) and is_equal_approx(w._extraction_wave_timer,wave_before) and w.extraction_order_text().contains("приостановлен") and not w._finished,"empty zone pauses existing countdown and local extraction pressure")
 p.global_position=w.extract_pos+Vector2(70,0)
 w._tick_extraction(.2)
 check(w.extraction_timer<remaining and w.extraction_hold_has_squad(),"return continues remaining time without restart")
 w.extraction_timer=.01;w._tick_extraction(.02)
 var boarding:=w.extraction_timer
 w._tick_extraction(.1)
 check(w.extraction_state=="landed" and not w.extraction_heli_touchdown() and not w._finished and is_equal_approx(w.extraction_timer,boarding) and w.current_task_timer()<0. and w.extraction_order_text().contains("снижается") and is_equal_approx(w._collect_objective_rings()[0].z,MissionWorld.EXTRACTION_HOLD_RADIUS),"no boarding or deadline above ground")
 if OS.get_cmdline_user_args().has("--capture"):
  w._hud.set_insertion_hud_alpha(1.)
  w.camera.global_position=w.extract_pos+Vector2(0,-55);w.camera.reset_smoothing();w.camera.force_update_scroll()
  w._markers.queue_redraw()
  p.reset_physics_interpolation()
  for i in 12:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/extraction-approach.png")
 for i in 45:
  if w.extraction_heli_touchdown():break
  w._tick_extraction(.05)
 check(w.extraction_heli_touchdown() and not w._finished and is_equal_approx(w.extraction_timer,boarding) and w.current_task_timer()>0. and is_equal_approx(w._collect_objective_rings()[0].z,MissionWorld.EXTRACTION_RADIUS),"physical touchdown starts full boarding interval")
 if OS.get_cmdline_user_args().has("--capture"):
  w.camera.global_position=w.extract_pos+Vector2(0,-55);w.camera.reset_smoothing();w.camera.force_update_scroll()
  w._markers.queue_redraw()
  for i in 12:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/extraction-touchdown.png")
 print("EXTRACT_CONSOLE_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
