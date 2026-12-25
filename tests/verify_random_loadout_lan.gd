extends Node
## Real LAN preparation + host-authorized XP. Force a completed objective at
## the end to focus the test on selection, ownership, readiness and settlement.
const PORT:=17979
var host:=true
var capture:=false
var nm:Node
var sd:Node
var lobby:LobbyWorld
var screen:LoadoutScreen
var mission:MissionWorld
var t0:=0
var step:=0
var ready_flag:=false
var mission_arrived:=false
var spoof_reported:=false
var resumed:=false
var pre_xp:=0
var last_ping:=0
var host_done_at:=0
var rolled_weapons:Array=[]
var rolled_strats:Array=[]
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 for arg in OS.get_cmdline_user_args():
  if arg=="--client":host=false
  if arg=="--capture":capture=true
 nm=get_node("/root/NetworkManager");sd=get_node("/root/SaveData")
 sd.progress["rank"]=1;sd.progress["xp"]=0;sd.save_data()
 pre_xp=sd.get_xp()
 get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,_value):
  if id=="qa_random_ready":ready_flag=true
  if id=="qa_random_spoof":spoof_reported=true
  if id=="qa_random_in_mission":mission_arrived=true
  if id=="qa_random_finished":host_done_at=Time.get_ticks_msec())
 nm.world_event_received.connect(func(id,_payload):
  if id=="qa_random_resume":resumed=true)
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>120000:push_error("RANDOM timeout step="+str(step)+" host="+str(host));get_tree().quit(1);return
 if step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;lobby=load("res://world/lobby_world.tscn").instantiate()
  get_tree().root.add_child(lobby);get_tree().current_scene=lobby
  screen=lobby._loadout_screen
 if not host and step==1 and now-last_ping>750:
  last_ping=now;nm.send_client_weapon_action("qa_random_ready")
 if host and step==1 and ready_flag:
  step=2;nm.sync_operation_options([{"name":"ОПЕРАЦИЯ QA","seed":3,"stations":3,"modifiers":[],"difficulty":1,"difficulty_title":"КАПРАЛ"}])
  lobby._selected_operation=0;nm.sync_operation_selection(0);lobby._open_loadout_phase()
 if not host and step==1 and is_instance_valid(screen) and screen.visible:
  step=2;screen._cards[1].random.pressed.emit()
 if not host and step==2 and screen.random_active:
  step=3;rolled_weapons=screen.get_weapon_loadout();rolled_strats=screen.current_stratagems.duplicate()
  for gear in screen._cards[1].weapons+screen._cards[1].stratagems:
   assert(gear.button.text=="?" and not gear.stack.visible and gear.button.disabled)
  print("CLIENT_RANDOM hidden seven selection cards")
  screen._cards[1].random.pressed.emit()
  assert(not screen.random_active and not screen.is_ready)
  # Try the original selection and a forged bonus flag after editing.
  nm.rpc_loadout_ready.rpc_id(1,2,false,rolled_weapons,rolled_strats,{"rank":1,"random":true},true)
  nm.send_client_weapon_action("qa_random_spoof")
 if host and step==2 and spoof_reported:
  step=3
  assert(not bool(nm.operation_profiles[2].get("random",false)) and not nm.operation_random_choices.has(2))
  print("HOST edit/replay rejected; bonus removed")
  nm.send_world_event("qa_random_resume",{})
 if host and step==3 and now-last_ping>1000:
  last_ping=now;nm.send_world_event("qa_random_resume",{})
 if not host and step==3 and resumed:
  step=4;screen._cards[1].random.pressed.emit()
 if not host and step==4 and screen.random_active:
  step=5
  rolled_weapons=screen.get_weapon_loadout();rolled_strats=screen.current_stratagems.duplicate()
  for gear in screen._cards[1].weapons+screen._cards[1].stratagems:
   assert(gear.button.text=="?" and not gear.stack.visible)
  if capture:await capture_previews()
  screen._ready_button.pressed.emit()
 if host and step==3 and bool(nm.operation_ready.get(2,false)):
  assert(bool(nm.operation_profiles[2].get("random",false)))
  assert(nm._valid_preparation(nm.operation_loadouts[2],nm.operation_stratagems[2],nm.operation_profiles[2]))
  assert(screen._roster[2].weapons.is_empty() and screen._roster[2].stratagems.is_empty())
  print("HOST confirmed hidden roll=",nm.operation_loadouts[2]," strats=",nm.operation_stratagems[2])
  nm.start_operation(3,1,{1:["barrel"],2:["rocket"]})
  assert(get_tree().current_scene==lobby and screen._start_button.disabled)
  screen._ready_button.pressed.emit();step=4
 if host and step==4 and is_instance_valid(screen) and not screen._start_button.disabled:
  assert(nm.all_operation_ready())
  step=5;screen._start_button.pressed.emit()
 if step==5 and get_tree().current_scene is MissionWorld:
  mission=get_tree().current_scene
  mission.set_process(false);step=6
  var local_profile:Dictionary=nm.operation_profiles[nm.get_local_player_index()]
  assert(bool(local_profile.random)==(not host))
  if not host:
   assert(mission.local_loadout==nm.operation_loadouts[2] and mission.local_stratagems==nm.operation_stratagems[2])
   print("CLIENT revealed at deployment=",mission.local_loadout," strats=",mission.local_stratagems)
   nm.send_client_weapon_action("qa_random_in_mission")
 if host and step==6 and mission_arrived and not mission._finished:
  # Only host completes gameplay, then emits final XP.
  mission.objectives[0]._finish("QA")
  mission._finish_mission(true)
 if step==6:
  var gm:=get_node("/root/GameManager")
  var summary:Dictionary=gm.last_mission_summary
  if summary.is_empty() or not summary.has("xp_breakdown"):return
  var xp:Dictionary=summary.xp_breakdown
  if int(xp.get("total_xp",0))<=0:return
  var bonus:=int(xp.get("random_bonus",0))
  var gain:int=sd.get_xp()-pre_xp
  var ok:=gain==int(xp.total_xp) and (bonus==0 if host else bonus==roundi((int(xp.subtotal)-int(xp.death_penalty))*.25))
  print("RANDOM_RESULT host=",host," gain=",gain," bonus=",bonus," completed=",summary.completed_objectives," ok=",ok)
  if not ok:get_tree().quit(1);return
  step=7
  if not host:
   nm.send_client_weapon_action("qa_random_finished")
   await get_tree().create_timer(.6).timeout
   get_tree().quit(0)
 if host and step==7 and host_done_at>0:get_tree().quit(0)
func capture_previews()->void:
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/hd1v2-random.png")
