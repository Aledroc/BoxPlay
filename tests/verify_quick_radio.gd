extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("QUICK_RADIO ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func button(w:MissionWorld,down:bool,point:Vector2)->void:
 var event:=InputEventMouseButton.new()
 event.button_index=MOUSE_BUTTON_MIDDLE;event.pressed=down;event.position=point
 w._input(event)
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;add_child(w)
 await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false)
 w._hud.set_insertion_hud_alpha(1.)
 w.camera.global_position=p.global_position;w.camera.reset_smoothing();w.camera.force_update_scroll()
 for i in 4:await get_tree().process_frame
 var anchor:=get_viewport().get_mouse_position()
 var before:=w.active_pings.size()
 button(w,true,anchor);w._tick_quick_radio(.08)
 var held:bool=w._quick_radio_held and w.active_pings.size()==before
 button(w,false,anchor)
 check(held and w.active_pings.size()==before+1 and not w._quick_radio_held,"tap uses unchanged contextual marker exactly once")
 button(w,true,anchor);w._tick_quick_radio(.32)
 var wheel:Control=w._quick_radio_wheel
 if not is_instance_valid(wheel):check(false,"radial opened");get_tree().quit(1);return
 var destination:Vector2=wheel.center+Vector2(0,-62.)
 var motion:=InputEventMouseMotion.new();motion.position=destination;w._input(motion)
 var chose:bool=wheel.visible and wheel.selected==0 and w.active_pings.size()==before+1 and not p.input_locked
 for i in 5:await get_tree().process_frame
 if OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/quick-radio.png")
 button(w,false,destination)
 var msg:=false
 for entry in w._hud._messages:
  if is_instance_valid(entry.node) and entry.node.text.contains("Сюда"):msg=true
 var sent:=w.active_pings.size()==before+2 and Vector2(w.active_pings.back().pos).distance_to(p.global_position)<1.
 check(chose and sent and msg and not wheel.visible and not p.input_locked,"hold opens compact wheel, selection confirms an actual squad phrase and marker")
 var count:=w.active_pings.size()
 button(w,true,anchor);w._tick_quick_radio(.3);button(w,false,anchor)
 var empty_cancel:=w.active_pings.size()==count
 var cooldown:=not w._confirm_quick_radio(p,0)
 button(w,true,anchor);w._tick_quick_radio(.3);p.map_open=true;w._tick_quick_radio(.1);button(w,false,anchor);p.map_open=false
 check(empty_cancel and cooldown and w.active_pings.size()==count and not wheel.visible and not w._quick_radio_held,"no movement or map opening cancels without false ping; repeated command limited")
 print("QUICK_RADIO_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
