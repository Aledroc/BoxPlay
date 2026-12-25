extends Node
## One actual graphical LAN operation: coherent presentation, exact existing
## preparation and map authority. Compare both visual directions in-place.
const PORT:=18043
var host:=true
var capture:=false
var nm:Node
var mission:MissionWorld
var actor:PlayerEntity
var begin:=0
var step:=0
var failures:=0
var ack:=0
var mark_seen:=false
var task_placed:=false
var task_left:=false
var started_at:=0.
var capture_busy:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host="--client" not in OS.get_cmdline_user_args();capture="--capture" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");nm.register_player_profile("Reed" if host else "Lotus","boykisser" if host else "swat")
 get_tree().current_scene=null;begin=Time.get_ticks_msec()
 nm.loadout_phase_received.connect(func(_roster):
  if not host:nm.report_loadout_ready(2,true,["m16a1","pistol","m18_smoke"],["turret_m60","napalm_f4","m60","m79"])
 )
 nm.client_weapon_action_received.connect(func(_peer,id,v):if id=="qa_command_hud":ack=maxi(ack,int(v)))
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,label:String)->void:
 print("COMMAND_UI ",label," ok=",ok)
 if not ok:failures+=1
func key(k:Key,pressed:bool=true)->void:
 var ev:=InputEventKey.new();ev.keycode=k;ev.pressed=pressed
 if k==KEY_TAB:mission._hud._input(ev)
 else:mission._unhandled_input(ev)
func capture_frame(tag:String)->void:
 if not capture:return
 capture_busy=true
 for i in 2:await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/command-hud-"+tag+".png")
 capture_busy=false
func _process(_delta:float)->void:
 if capture_busy:return
 if Time.get_ticks_msec()-begin>120000:push_error("command HUD timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.open_loadout_phase({});nm.report_loadout_ready(1,true,["uzi","pistol","grenade"],["turret_m60","napalm_f4","m60","m79"])
 if host and step==1 and nm.all_operation_ready():
  step=2;nm.start_operation(777,1,{})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  actor=mission._get_local_player()
 var mh:=mission._hud
 var surface:Control=mh.command_surface
 if not is_instance_valid(surface):return
 if mission.phase!="station" or mission._intro_hud_alpha<.999:return
 if host:
  if ack>=1 and not mark_seen and mission.active_pings.any(func(p):return int(p.player_index)==2):
   mark_seen=true
   check(mission.active_pings.size()==1,"only one confirmed client map marker")
   mission._request_mission_ping(mission.landing_pos+Vector2(70.,90.))
  if ack>=2 and not task_placed:
   task_placed=true
   var target:PlayerEntity=mission._get_player_by_index(2)
   target.global_position=mission.objectives[mission.station_index].zone
   mission.mission_state["qa_task_location"]=1
  if ack>=3 and not task_left:
   task_left=true;mission._get_player_by_index(2).global_position=mission.landing_pos
   mission.mission_state["qa_task_location"]=2
  if ack>=4:
   print("COMMAND_UI_RESULT host=0" if failures==0 else "COMMAND_UI_RESULT host_failures="+str(failures));get_tree().quit(0 if failures==0 else 1)
  return
 if step==0 and mission._mission_elapsed>1.3:
  step=1;check(not is_instance_valid(mission._intro_bars) and mission.hud.use_command_surface and mission.players.size()==2,"live squad and normal surface after bars")
  check(actor.operation_slots_enabled and actor.operation_grenade.weapon_id=="m18_smoke" and actor.operation_loadout_ids()[2]=="","real prepared slot data")
  check(not surface._last_layout.has("objective") and not surface._last_layout.has("general_timer"),"outside task: no objective or overall clock")
  await capture_frame("approved-normal")
  nm.send_client_weapon_action("slot",2);started_at=mission._mission_elapsed
 elif step==1 and actor.operation_selected_slot==2 and surface._slot_ttl>.2:
  step=2;check(true,"confirmed secondary selection produces temporary equipment strip");await capture_frame("approved-slots")
 elif step==2 and surface._slot_ttl<=0.:
  step=3;key(KEY_CTRL);started_at=mission._mission_elapsed
 elif step==3 and mission._mission_elapsed>started_at+.3:
  step=4;check(mission.stratagem_controller.menu_open and not get_tree().paused,"Ctrl does not pause live operation")
  check(surface._last_layout.has("radio") and Rect2(surface._last_layout.radio).position.y<100.,"radio cascades from upper-left heading")
  await capture_frame("approved-radio")
  key(KEY_TAB);started_at=mission._mission_elapsed
 elif step==4 and mission._mission_elapsed>started_at+.5:
  step=5;check(actor.map_open and mh._tactical_panel.visible and not mission.stratagem_controller.menu_open and not get_tree().paused,"Tab remains live, cancels radio")
  check(surface._last_layout.has("objective") and surface._last_layout.has("general_timer"),"map alone shows full itinerary and overall clock outside task")
  print("MAP_STATE ",actor.map_open," ",mh._tactical_panel.visible," ",mission.stratagem_controller.menu_open," jammed=",mh.is_comms_jammed())
  var m:=mh.tactical_map;var ev:=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=true;ev.position=m.size*Vector2(.58,.52);m.gui_input.emit(ev)
  nm.send_client_weapon_action("qa_command_hud",1)
 elif step==5 and mission.active_pings.size()==2:
  step=6;check(mh.tactical_map.pings.size()==2,"both confirmed markers shown on map")
  await capture_frame("approved-map")
  key(KEY_TAB);key(KEY_CTRL,false)
  get_window().size=Vector2i(800,600);started_at=mission._mission_elapsed
 elif step==6 and mission._mission_elapsed>started_at+.4:
  step=7;check(not mh._tactical_panel.visible and mh._map_overview.render_target_update_mode==SubViewport.UPDATE_DISABLED,"map close releases input and viewport")
  await capture_frame("compact-normal")
  key(KEY_TAB);started_at=mission._mission_elapsed
 elif step==7 and mission._mission_elapsed>started_at+.4:
  step=8;await capture_frame("compact-map");key(KEY_TAB)
  nm.send_client_weapon_action("qa_command_hud",2)
 elif step==8 and mission.mission_state.get("qa_task_location",0)==1 and surface._near_task(actor) and bool(mission.objectives[mission.station_index].state.get("started",false)):
  step=9;await capture_frame("approved-near-task")
  check(surface._last_layout.has("objective") and not surface._last_layout.has("general_timer"),"local player inside authoritative task area: task without global clock")
  nm.send_client_weapon_action("qa_command_hud",3)
 elif step==9 and mission.mission_state.get("qa_task_location",0)==2 and not surface._near_task(actor) and not surface._last_layout.has("objective"):
  check(not surface._last_layout.has("general_timer"),"task hides again outside area")
  print("COMMAND_UI_RESULT client_failures=",failures);step=10;nm.send_client_weapon_action("qa_command_hud",4);await get_tree().create_timer(.4).timeout;get_tree().quit(0 if failures==0 else 1)
