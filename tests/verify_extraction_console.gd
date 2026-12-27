extends Node
var failures:=0
func check(ok:bool,label:String)->void:
 print("EXTRACT_CONSOLE ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;add_child(w);w.set_process(false);w.set_physics_process(false);w.phase="extraction"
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
 print("EXTRACT_CONSOLE_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
