extends Node
## Real ENet peers exercising the user's E/WASD/primary/secondary controls.
const PORT:=17964
var role:="host"
var baseline:=false
var capture:=false
var drop_reliable_fx:=false
var nm:Node
var mission:MissionWorld
var mech:FurryMech
var started:=0
var stage:=0
var entered_at:=0
var spawned:=false
var ready_flag:=false
var vehicle_id:=-1
var start_pos:=Vector2.ZERO
var client_start:=Vector2.ZERO
var host_primary:=0
var host_secondary:=0
var primary_visual:=false
var secondary_visual:=false
var client_primary:=0
var client_secondary:=0
var client_explosion:=0
var exit_verified:=false
var done:=0
var last_ready:=0
var pending_press_at:=0
var last_spawn_send:=0
var expected_counts:=Vector3i.ZERO
var primary_events:=0
var secondary_events:=0
var impact_events:=0
var reliable_effects:=0
var visible_exits_at:=0
var seen_primary_input:=false
var seen_alt_input:=false
var snapshots:=0
var last_debug:=0
var last_objects:=0
var seed_value:=3
func _ready()->void:
 for a in OS.get_cmdline_user_args():
  if a=="--client":role="client"
  elif a=="--baseline":baseline=true
  elif a=="--capture":capture=true
  elif a=="--drop-reliable-fx":drop_reliable_fx=true
  elif a.begins_with("--seed="):seed_value=int(a.trim_prefix("--seed="))
 nm=get_node("/root/NetworkManager");nm.auto_launch_world_on_start=false
 get_tree().current_scene=null
 nm.world_snapshot_received.connect(func(data):snapshots+=1;last_objects=data.get("ob",[]).size())
 nm.peer_disconnected.connect(func(peer):print(role," peer disconnected ",peer))
 nm.client_weapon_action_received.connect(func(_peer,id,_value):
  if id=="qa_mech_ready":ready_flag=true
  elif id=="qa_mech_done":done=Time.get_ticks_msec())
 nm.client_input_received.connect(func(_peer,data):
  if bool(data.get("fire",false)) and not seen_primary_input:seen_primary_input=true;print("HOST received primary game input")
  if bool(data.get("alt",false)) and not seen_alt_input:seen_alt_input=true;print("HOST received secondary game input"))
 nm.world_event_received.connect(func(id,payload):
  if id=="qa_mech_spawn":vehicle_id=int(payload.id);start_pos=payload.pos
  elif id=="qa_mech_final":exit_verified=bool(payload.ok);expected_counts=Vector3i(payload.primary,payload.secondary,payload.explosion)
  elif id in ["mech_visual_feedback","mech_impact_visual"]:reliable_effects+=1)
 get_node("/root/SoundManager").sound_played.connect(func(cue,_pos):
  if cue=="Weapon.UZI.Fire.wav":client_primary+=1
  if cue=="Weapon.ShotGun.Fire.wav":client_secondary+=1
  if cue=="Effect.Explosion.wav":client_explosion+=1)
 started=Time.get_ticks_msec()
 if role=="host":assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-started>80000:push_error("mech control timeout stage=%d"%stage);get_tree().quit(1);return
 if role=="host" and stage==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  stage=1;nm.start_operation(seed_value,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);print(role," mission ready")
  if role=="client" and drop_reliable_fx:
   var handler:=Callable(mission,"_on_lobby_event_received")
   if nm.world_event_received.is_connected(handler):nm.world_event_received.disconnect(handler)
   nm.world_event_received.connect(func(id,payload):
    if id not in ["mech_visual_feedback","mech_impact_visual"]:handler.call(id,payload))
   print("CLIENT test intentionally drops the reliable FX path; snapshots unchanged")
  mission.mech_presentation_replayed.connect(func(id,payload):
   if id=="mech_visual_feedback":
    if int(payload.mount)==0:primary_events+=1
    else:secondary_events+=1
   elif id=="mech_impact_visual":impact_events+=1)
 if now-last_debug>4000:
  last_debug=now;print(role," stage=",stage," peers=",nm.get_connected_peer_count()," snapshots=",snapshots," ob=",last_objects," registry=",mission._net_objects.size()," vehicle_id=",vehicle_id," wire=",nm.snapshot_wire_bytes)
 if role=="host":
  if stage==1 and ready_flag:
   stage=2;var actor:=mission._get_player_by_index(2)
   mech=mission.spawn_equipment_drop("furry_mech",actor.global_position+Vector2(45,0)) as FurryMech
   assert(is_instance_valid(mech));mission._refresh_net_registry();start_pos=mech.global_position
   mech.primary_fired.connect(func():host_primary+=1;print("HOST confirmed primary ",host_primary))
   mech.secondary_fired.connect(func():host_secondary+=1;print("HOST confirmed secondary ",host_secondary))
   print("HOST spawned vehicle id=",mech.get_meta("net_id"))
  if stage==2 and is_instance_valid(mech) and now-last_spawn_send>700:
   last_spawn_send=now;nm.send_world_event("qa_mech_spawn",{"id":int(mech.get_meta("net_id")),"pos":start_pos})
  if stage==2 and is_instance_valid(mech) and is_instance_valid(mech.driver):
   stage=3;print("HOST remote pilot slot=",mech.driver.player_index)
  if stage==3 and is_instance_valid(mech) and not is_instance_valid(mech.driver):
   stage=4;var actor:=mission._get_player_by_index(2)
   var dist:=mech.global_position.distance_to(start_pos)
   var ok:=dist>40. and host_primary>=1 and host_secondary>=1 and actor.visible and not actor.input_locked
   nm.send_world_event("qa_mech_final",{"ok":ok,"primary":host_primary,"secondary":host_secondary,"explosion":client_explosion})
   print("HOST moved=",dist," primary=",host_primary," secondary=",host_secondary," released=",not actor.input_locked," ok=",ok)
  if done>0 and now-done>400:
   print("HOST_RESULT pilot=",mech.driver.player_index if is_instance_valid(mech) and is_instance_valid(mech.driver) else 0," raw=",nm.snapshot_raw_bytes," wire=",nm.snapshot_wire_bytes)
   get_tree().quit(0 if baseline or stage==4 else 1)
 else:
  if vehicle_id<0 and now-last_ready>800:
   last_ready=now;nm.send_client_weapon_action("qa_mech_ready")
  if vehicle_id>=0 and not is_instance_valid(mech):mech=mission._net_objects.get(vehicle_id,null) as FurryMech
  if not is_instance_valid(mech):
   for id in mission._net_objects:
    if mission._net_objects[id] is FurryMech:mech=mission._net_objects[id];vehicle_id=id;break
  if not is_instance_valid(mech):return
  var local:=mission._get_local_player()
  if stage==0 and mech.global_position.distance_to(local.global_position)<mech.interact_radius:
   stage=1;entered_at=now;print("CLIENT pressing E near ",mech.global_position.distance_to(local.global_position));press_e()
  if stage==1:
   if mech.driver==local and not local.visible and local.input_locked:
    stage=2;entered_at=now;client_start=mech.global_position
    print("CLIENT boarded slot=",local.player_index);Input.action_press("p1_move_right")
   elif now-entered_at>6000:
    print("CLIENT baseline boarding=",mech.driver==local," visible=",local.visible," locked=",local.input_locked)
    nm.send_client_weapon_action("qa_mech_done");get_tree().quit(0 if baseline else 1)
  if stage==2 and mech.global_position.distance_to(client_start)>65.:
   Input.action_release("p1_move_right");stage=3;entered_at=now
   print("CLIENT moved=",mech.global_position.distance_to(client_start)," gait=",mech._gait_blend)
   if capture:await save_frame("walk")
  if stage==3 and now-entered_at>550:
   stage=4;entered_at=now;send_mouse_button(MOUSE_BUTTON_LEFT,true);Input.action_press("p1_fire")
  if stage==4:
   if mech._primary_recoil>.05 or mech._primary_muzzle.get_child_count()>0:primary_visual=true
   if client_primary>0:
    send_mouse_button(MOUSE_BUTTON_LEFT,false);Input.action_release("p1_fire");stage=5;entered_at=now
    if capture:await save_frame("primary")
   elif now-entered_at>7000:push_error("primary effect not received events=%d audio=%d mouse=%s action=%s flags=%s/%s/%s"%[primary_events,client_primary,Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),Input.is_action_pressed("p1_fire"),local.map_open,local.stratagem_input_active,local.is_stunned()]);nm.send_client_weapon_action("qa_mech_done");get_tree().quit(1)
  if stage==5 and now-entered_at>500:
   stage=6;entered_at=now;send_mouse_button(MOUSE_BUTTON_RIGHT,true);Input.action_press("p1_fire_alt")
  if stage==6:
   if mech._secondary_recoil>.05 or mech._secondary_muzzle.get_child_count()>0:secondary_visual=true
   if client_secondary>0:
    send_mouse_button(MOUSE_BUTTON_RIGHT,false);Input.action_release("p1_fire_alt");stage=7;entered_at=now
    if capture:await save_frame("secondary")
   elif now-entered_at>7000:push_error("secondary effect not received events=%d audio=%d"%[secondary_events,client_secondary]);nm.send_client_weapon_action("qa_mech_done");get_tree().quit(1)
  if stage==7 and (client_explosion>0 or now-entered_at>8000):
   if client_explosion<=0:push_error("explosion effect not received");get_tree().quit(1);return
   stage=8;entered_at=now;press_e()
  if stage==8 and not is_instance_valid(mech.driver) and local.visible and not local.input_locked:
   if visible_exits_at==0:visible_exits_at=now
   if now-visible_exits_at<900:return
   stage=9
   var effects:=Vector3i(primary_events,secondary_events,impact_events)
   var ok:=primary_visual and secondary_visual and client_primary>=1 and client_secondary>=1 and client_explosion>=1 and effects==Vector3i(client_primary,client_secondary,client_explosion) and (not exit_verified or effects==expected_counts)
   print("CLIENT_RESULT primary=",client_primary," secondary=",client_secondary," explosion=",client_explosion," mount_visuals=",primary_visual,"/",secondary_visual," visible=",local.visible," host_counts=",expected_counts," events=",effects," reliable=",reliable_effects," deliberately_dropped=",drop_reliable_fx," ok=",ok)
   if capture:await save_frame("exit")
   nm.send_client_weapon_action("qa_mech_done");get_tree().quit(0 if ok else 1)
func send_mouse_button(button:int,pressed:bool)->void:
 var event:=InputEventMouseButton.new();event.button_index=button;event.pressed=pressed
 event.position=Vector2(640,350);event.global_position=event.position;event.button_mask=(1 << (button-1)) if pressed else 0
 Input.parse_input_event(event)
func press_e()->void:
 var event:=InputEventKey.new();event.keycode=KEY_E;event.physical_keycode=KEY_E;event.pressed=true
 Input.parse_input_event(event)
 var release:=event.duplicate() as InputEventKey;release.pressed=false;Input.parse_input_event(release)
func save_frame(name_value:String)->void:
 var camera:=mission.get_viewport().get_camera_2d()
 if camera:
  camera.position_smoothing_enabled=false;camera.global_position=mech.global_position;camera.force_update_scroll()
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/mech-control-"+name_value+".png")
