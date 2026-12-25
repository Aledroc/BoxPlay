extends Node
## The middle LAN slot disappears before deployment; a remaining player
## is still slot 3, not silently reassigned to the departed actor.
const PORT:=18017
var host:=true
var departing:=false
var nm:Node
var mission:MissionWorld
var step:=0
var t0:=0
var done_survivor:=false
var errors:=0
func check(ok:bool,msg:String)->void:
 print("PASS " if ok else "FAIL ",msg)
 if not ok:errors+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;departing=OS.get_cmdline_user_args().has("--depart");host=not departing and not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.world_event_received.connect(func(id,_payload):
  if id=="qa_roster_gap" and departing:call_deferred("leave_before_deploy"))
 nm.client_weapon_action_received.connect(func(peer,id,_v):
  if id=="qa_roster_gap_done" and nm.get_peer_slot(peer)==3:done_survivor=true)
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func leave_before_deploy()->void:
 check(nm.get_local_player_index()==2,"middle slot leaves before launch")
 nm.disconnect_network();await get_tree().create_timer(.25).timeout;get_tree().quit(0 if errors==0 else 1)
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-t0>65000:push_error("roster gap timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==2 and nm.players_info.size()==3:
  step=1;nm.send_world_event("qa_roster_gap",{})
 if host and step==1 and nm.players_info.size()==2:
  check(nm.get_sorted_roster().map(func(p):return p.slot)==[1,3],"actual noncontiguous connected roster")
  step=2;nm.start_operation(3,1,{1:["pistol"],3:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  var slots:Array=mission.players.map(func(p):return p.player_index)
  var valid:=slots==[1,3] and mission.reinforcements_max==10 and mission._get_local_player().player_index==(1 if host else 3)
  print(("HOST" if host else "CLIENT")," ROSTER_GAP slots=",slots," reserves=",mission.reinforcements_max," own=",mission._get_local_player().player_index)
  check(valid,"actual noncontiguous operative slots and 2-player reserve")
  if not host:
   nm.send_client_weapon_action("qa_roster_gap_done");await get_tree().create_timer(.5).timeout;get_tree().quit(0 if errors==0 else 1)
 if host and is_instance_valid(mission) and done_survivor:get_tree().quit(0 if errors==0 else 1)
