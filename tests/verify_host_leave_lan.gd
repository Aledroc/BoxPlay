extends Node
## Real ENet peers, an actual in-game Quit button or abrupt host process loss.
var role:="host"
var abrupt:=false
var baseline:=false
var capture:=false
var port:=17967
var nm:Node
var mission:MissionWorld
var stage:=0
var started:=0
var ready_flag:=false
var ready_sent:=0
var snapshot_at:=0
var quit_at:=0
var lost_at:=0
var lobby_at:=0
var initial_skin:=""
var notification:=""
var retry_removed:=false
var intact_controls:=false
var capture_pending:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 for a in OS.get_cmdline_user_args():
  if a=="--client":role="client"
  elif a=="--abrupt":abrupt=true
  elif a=="--baseline":baseline=true
  elif a=="--capture":capture=true
  elif a.begins_with("--port="):port=int(a.trim_prefix("--port="))
 nm=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 initial_skin=nm.local_player_skin
 nm.client_weapon_action_received.connect(func(_peer,id,_value):
  if id=="qa_leave_ready":ready_flag=true)
 nm.world_snapshot_received.connect(func(_data):snapshot_at=Time.get_ticks_msec())
 nm.server_disconnected.connect(func():lost_at=Time.get_ticks_msec();notification=nm.disconnect_reason;print(role," actual server_disconnected: ",notification))
 started=Time.get_ticks_msec()
 if role=="host":assert(nm.host_game(port)==OK)
 else:assert(nm.join_game("127.0.0.1",port)==OK)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-started>90000:push_error("host-leave timeout stage=%d"%stage);get_tree().quit(1);return
 var current:=get_tree().current_scene
 if role=="host" and stage==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  stage=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if current is MissionWorld and not is_instance_valid(mission):
  mission=current;mission.set_process(false)
  retry_removed=mission.hud.get_node_or_null("RootControl/GameOverOverlay/Card/VBox/ButtonsMargin/ButtonsRow/RetryButton")==null
  var debrief:=load("res://screens/screen_debrief.tscn").instantiate() as Control
  retry_removed=retry_removed and debrief.get_node_or_null("ButtonsContainer/RetryButton")==null
  intact_controls=is_instance_valid(mission.hud.resume_button) and is_instance_valid(mission.hud.settings_button) and is_instance_valid(mission.hud.quit_button) and is_instance_valid(mission.hud.game_over_menu_button) and debrief.get_node_or_null("ButtonsContainer/MenuButton")!=null
  debrief.free()
  print(role," mission ready retry_removed=",retry_removed," other_buttons=",intact_controls)
  if role=="client":
   if capture:
    capture_pending=true
    mission.hud.show_game_over(0,0,1,true)
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/host-leave-no-retry.png")
    mission.hud.hide_game_over()
    capture_pending=false
   mission.hud.set_paused(true) # A paused overlay must not trap a client.
 if capture_pending:return
 if role=="host":
  if stage==1 and is_instance_valid(mission) and ready_flag:
   stage=2;quit_at=now
   if abrupt:
    print("HOST abruptly terminates this QA process");OS.kill(OS.get_process_id());return
   print("HOST presses actual Quit button")
   mission.hud.set_paused(true);mission.hud.quit_button.pressed.emit()
  if stage==2 and current is LobbyWorld:
   print("HOST_RESULT lobby=true");get_tree().quit()
 else:
  if is_instance_valid(mission) and stage==0 and snapshot_at>0 and now-ready_sent>700:
   ready_sent=now;nm.send_client_weapon_action("qa_leave_ready")
  if current is LobbyWorld and stage==0:
   if lobby_at==0:lobby_at=now
   if now-lobby_at<200.:return
   var ok:bool=not nm.is_client() and not get_tree().paused and nm.local_player_skin==initial_skin and not is_instance_valid(mission) and retry_removed and intact_controls
   print("CLIENT_RESULT lobby=true elapsed_since_snapshot=",now-snapshot_at," client=",nm.is_client()," paused=",get_tree().paused," skin_preserved=",nm.local_player_skin==initial_skin," notice=",notification," no_restart=",retry_removed," other_buttons=",intact_controls," ok=",ok)
   stage=1
   if capture:
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/host-leave-"+("abrupt" if abrupt else "normal")+".png")
   get_tree().quit(0 if ok else 1);stage=1
  elif baseline and ((lost_at>0 and now-lost_at>2800) or (snapshot_at>0 and now-snapshot_at>6500)):
   print("CLIENT_BASELINE lobby=false current=",current.scene_file_path if current else "null"," network=",nm.is_network_active()," pause=",get_tree().paused)
   get_tree().quit(0)
