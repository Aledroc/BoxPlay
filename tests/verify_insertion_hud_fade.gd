extends Node
## Real mission and real existing UI: hide, fade, restore and keep notices.
var mission:MissionWorld
var begin:=0
var failures:=0
var saw_hidden:=false
var saw_middle:=false
var frame_pending:=false
var captured:Dictionary={}
var last_check:=0
var capture:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;capture="--capture" in OS.get_cmdline_user_args()
 get_tree().current_scene=null;begin=Time.get_ticks_msec();call_deferred("start")
func start()->void:get_node("/root/NetworkManager").start_operation(3,1,{1:["pistol"]})
func check(ok:bool,label:String)->void:
 print("HUD_FADE ",label," ok=",ok)
 if not ok:failures+=1
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-begin>80000:push_error("HUD fade timeout");get_tree().quit(1);return
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
 var ordinary:=mission._hud._minimap_corner
 var tactical:=mission.hud.tactical_status_panel
 var map_button:Button=ordinary.get_node("MapToggleButton")
 if mission.phase=="landing" and mission._intro_elapsed>1.8 and mission._intro_elapsed<3.0 and not saw_hidden:
  saw_hidden=true
  check(ordinary.modulate.a<.01 and tactical.modulate.a<.01 and map_button.mouse_filter==Control.MOUSE_FILTER_IGNORE,"ordinary HUD invisible; hidden map cannot intercept mouse")
  check(mission._hud.message_box.modulate.a==1. and mission.hud.floating_layer.modulate.a==1.,"important notices remain readable")
  mission._hud.toggle_tactical_map();check(not mission._hud._tactical_panel.visible,"no invisible map/input lock during opening")
  if capture and not frame_pending:capture_frame("hidden")
 if mission._intro_hud_alpha>.28 and mission._intro_hud_alpha<.9 and not saw_middle:
  saw_middle=true;check(mission.phase=="station" and not is_instance_valid(mission._intro_bars) and mission._hud.station_panel.modulate.a>=tactical.modulate.a and tactical.modulate.a>=ordinary.modulate.a and ordinary.modulate.a<1.,"letterbox fully gone; objective first, status follows, map last")
  if capture and not frame_pending:capture_frame("fade")
 if mission.phase=="station" and mission._intro_hud_alpha>=.999 and not frame_pending:
  check(saw_hidden and saw_middle,"hidden and partially visible frames observed")
  check(ordinary.modulate.a==1. and tactical.modulate.a==1. and map_button.mouse_filter!=Control.MOUSE_FILTER_IGNORE,"full original opacity and map interaction restored")
  if capture and not captured.has("restored"):capture_frame("restored");return
  print("HUD_FADE_RESULT failures=",failures);get_tree().quit(0 if failures==0 else 1)
func capture_frame(name:String)->void:
 frame_pending=true
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/hud-fade-qa/"+name+".png")
 captured[name]=true;frame_pending=false
