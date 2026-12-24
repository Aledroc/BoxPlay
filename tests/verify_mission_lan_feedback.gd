extends Node
## Real two-process ENet regression; launch host first, then -- --client.
## Same scene/seed, local input, confirmed shot audio from both slots, Ctrl gating.
const PORT:=17942
var role:="host"
var mission:MissionWorld
var nm:Node
var phase:=0
var tick:=0
var local:PlayerEntity
var started:=0
var moved_ms:=-1
var initial_pos:Vector2
var shot_sounds:=0
var flashes:=0
var saw_projectile:=false
var host_shot:=false
var host_remote_moved:=false
var host_remote_firing:=false
var host_received_aim:=Vector2.ZERO
var remote_initial:Vector2
var local_ctrl_rect:=Rect2()
var snap_count:=0
var snap_bytes:=0
var client_input_time:=0
var ctrl_pos:Vector2
var ctrl_move:float=0.
var seen_slots:Dictionary={}
var captured:=false
var ctrl_layout_ok:=false
var ctrl_zero_input:=false
var host_radio_received:=false
var host_seen_fire_time:=0

func _ready()->void:
 for a in OS.get_cmdline_user_args():
  if a=="--client":role="client"
 nm=get_node("/root/NetworkManager");nm.auto_launch_world_on_start=false
 get_node("/root/SoundManager").sound_played.connect(func(cue:String,_p:Vector2):
  if cue.contains("Fire") or cue.to_lower().contains("fire"):shot_sounds+=1;print(role," sound ",cue," time=",Time.get_ticks_msec()))
 nm.match_started.connect(func(_m,_w,_d):call_deferred("launch_mission"))
 if role=="host":
  nm.client_input_received.connect(func(_peer,data):
   if data.get("fire",false):host_remote_firing=true;host_received_aim=data.get("aim",Vector2.ZERO)
   if data.get("radio",false) and Vector2(data.get("move",Vector2.ONE)).is_zero_approx() and not data.get("fire",true):host_radio_received=true)
  assert(nm.host_game(PORT)==OK)
 else:
  nm.world_snapshot_received.connect(func(data):
   if data is Dictionary and data.get("k","")=="mission":snap_count+=1;snap_bytes+=var_to_bytes(data).size())
  assert(nm.join_game("127.0.0.1",PORT)==OK)
 print(role," ready ")
func launch_mission()->void:
 if is_instance_valid(mission):return
 mission=load("res://world/missions/mission_world.tscn").instantiate()
 mission.mission_seed=777;mission.local_stratagems=["turret_m60","napalm_f4","m60","artillery_105"]
 get_tree().root.add_child(mission);get_tree().current_scene=mission
 local=mission._get_local_player();remote_initial=mission.players[1].global_position
 print(role," actual mission slot=",local.player_index," peers=",mission.players.size())
func receive_key(code:Key,pressed:bool)->void:
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;e.ctrl_pressed=code==KEY_CTRL and pressed;Input.parse_input_event(e)
func count_fx()->int:
 var count:=0
 for n in mission.get_children():
  if n is MuzzleFlashEffect:
   count+=1
   var slot:=int(n.get_meta("net_shot_slot",0))
   if slot>0:seen_slots[slot]=true
 return count
func _physics_process(_dt:float)->void:
 tick+=1
 if role=="host" and phase==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  phase=1;nm.start_lan_match(GameManager.GameMode.COOP,0,0)
 if not is_instance_valid(mission):
  if tick>900:get_tree().quit(2)
  return
 if started==0:
  started=Time.get_ticks_msec();return
 var elapsed:=Time.get_ticks_msec()-started
 if elapsed<2100:return
 if role=="client":
  if phase==0:
   phase=1;initial_pos=local.global_position;client_input_time=Time.get_ticks_msec();Input.action_press("p1_move_right")
   print("client MOVE start=",client_input_time," pos=",initial_pos)
  elif phase==1:
   if moved_ms<0 and local.global_position.distance_to(initial_pos)>.3:
    moved_ms=Time.get_ticks_msec()-client_input_time;print("client FIRST_MOVE_MS=",moved_ms)
   if Time.get_ticks_msec()-client_input_time>290:
    Input.action_release("p1_move_right");phase=2
    var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;e.position=get_viewport().get_visible_rect().size*.5+Vector2(120,0);Input.parse_input_event(e)
    Input.action_press("p1_fire");print("client FIRE press time=",Time.get_ticks_msec())
  elif phase==2 and Time.get_ticks_msec()-client_input_time>750:
   var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=false;Input.parse_input_event(e);Input.action_release("p1_fire")
   phase=3;ctrl_pos=local.global_position;receive_key(KEY_CTRL,true);Input.action_press("p1_move_right")
  elif phase==3 and Time.get_ticks_msec()-client_input_time>1200:
   ctrl_move=local.global_position.distance_to(ctrl_pos)
   ctrl_zero_input=local._prediction_move.is_zero_approx()
   var rect:=mission._hud._stratagem_panel.get_rect()
   var status:Control=mission.hud.tactical_status_panel
   ctrl_layout_ok=mission.stratagem_controller.menu_open and rect.end.y<=status.get_global_rect().position.y-4.
   print("client CTRL movement=",ctrl_move," layout=",ctrl_layout_ok," menu=",mission.stratagem_controller.menu_open," hud=",mission._hud._last_stratagem_ui_key," rect=",mission._hud._stratagem_panel.get_rect()," pos=",local.global_position)
   receive_key(KEY_CTRL,false);Input.action_release("p1_move_right");phase=4
  if count_fx()>0:
   flashes+=1
   if not captured and DisplayServer.get_name()!="headless":
    captured=true;call_deferred("capture_network_fx")
  for n in mission.projectiles.get_children():
   if n.get_child_count()>0:saw_projectile=true
  if phase>=4 and Time.get_ticks_msec()-client_input_time>3000:
   print("CLIENT_RESULT first_move_ms=",moved_ms," sound_events=",shot_sounds," flashes_frames=",flashes," visible_projectile=",saw_projectile," shot_slots=",seen_slots.keys()," ctrl_correction=",ctrl_move," ctrl_zero_input=",ctrl_zero_input," ctrl_layout=",ctrl_layout_ok," snap_count=",snap_count," snap_avg_bytes=",float(snap_bytes)/maxi(1,snap_count))
   var passed:=moved_ms>=0 and (DisplayServer.get_name()!="headless" or moved_ms<150) and shot_sounds>=2 and flashes>0 and saw_projectile and seen_slots.has(1) and seen_slots.has(2) and ctrl_zero_input and ctrl_layout_ok and mission._hud._last_stratagem_ui_key=="collapsed"
   print("PASS CLIENT LAN" if passed else "FAIL CLIENT LAN")
   get_tree().quit(0 if passed else 1)
 else:
  if mission.players[1].global_position.distance_to(remote_initial)>3:host_remote_moved=true
  if host_remote_firing and not host_shot:
   host_seen_fire_time=Time.get_ticks_msec();host_shot=true;local.current_aim_direction=Vector2.RIGHT;local.fire_active_weapon()
  if (host_seen_fire_time>0 and Time.get_ticks_msec()-host_seen_fire_time>5000) or elapsed>20000:
   print("HOST_RESULT remote_moved=",host_remote_moved," radio_input_zero=",host_radio_received," remote_fire_input=",host_remote_firing," aim=",host_received_aim," sound_events=",shot_sounds," host_shot=",host_shot," wire=",nm.snapshot_wire_bytes," max_wire=",nm.snapshot_max_wire_bytes," raw=",nm.snapshot_raw_bytes," encode_usec=",nm.snapshot_encode_usec)
   get_tree().quit(0 if host_remote_moved and host_remote_firing and host_shot and host_radio_received and shot_sounds>=2 else 1)

func capture_network_fx()->void:
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scratch/lan-review"))
 get_viewport().get_texture().get_image().save_png("res://scratch/lan-review/client-shot.png")
