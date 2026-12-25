extends Node
## Three real ENet peers: departing remote driver, remaining remote rider,
## no ghost operative, no extra reserve/death, preserved game loot.
const PORT:=18016
var host:=true
var departing:=false
var baseline:=false
var nm:Node
var mission:MissionWorld
var jeep:JeepM151
var initial_drops:=0
var t0:=0
var step:=0
var ack_depart:=false
var ack_survive:=false
var done_survive:=false
var errors:=0
func check(ok:bool,msg:String)->void:
 print("PASS " if ok else "FAIL ",msg)
 if not ok:errors+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;departing=OS.get_cmdline_user_args().has("--depart");host=not departing and not OS.get_cmdline_user_args().has("--client");baseline=OS.get_cmdline_user_args().has("--baseline")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(peer,id,v):
  if id=="qa_disconnect_ready":
   if nm.get_peer_slot(peer)==2:ack_depart=true
   elif nm.get_peer_slot(peer)==3:ack_survive=true
  elif id=="qa_disconnect_done" and nm.get_peer_slot(peer)==3:done_survive=true)
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>75000:push_error("disconnect timeout host="+str(host)+" departing="+str(departing)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==2 and nm.players_info.size()==3:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"],3:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:
   check(nm.get_local_player_index()==(2 if departing else 3),"expected actual assigned slot")
   step=1;nm.send_client_weapon_action("qa_disconnect_ready")
 if host:
  if step==1 and ack_depart and ack_survive:
   var p2:=mission._get_player_by_index(2);var p3:=mission._get_player_by_index(3)
   jeep=JeepM151.new();mission.entities.add_child(jeep);jeep.global_position=mission.landing_pos+Vector2(-45.,-75.)
   p2.global_position=jeep.global_position;p3.global_position=jeep.global_position;p2.input_locked=false;p3.input_locked=false
   p2.add_carried_trophy("dogtag",1);initial_drops=mission._trophy_drop_serial
   check(jeep.enter(p2) and jeep.enter(p3) and jeep.driver==p2,"actual departing driver and surviving passenger entered vehicle")
   mission.mission_state["qa_disconnect_car"]=jeep.get_instance_id();mission.mission_state["qa_disconnect_phase"]=1;step=2
  elif step==2 and nm.players_info.size()==2:
   var ghost:=is_instance_valid(mission._get_player_by_index(2));var driver:=jeep.driver.player_index if is_instance_valid(jeep.driver) else 0
   var dropped:=mission._trophy_drop_serial-initial_drops
   print("HOST_DISCONNECT ghost=",ghost," slots=",mission.players.size()," driver=",driver," drops=",dropped," reserves=",mission.reinforcements_left)
   check(not ghost and mission.players.size()==2 and driver==3 and dropped==1 and mission.reinforcements_left==15 and mission._mission_deaths==0,"removed ghost, promoted remaining rider, preserved loot/reserves without death")
   mission.mission_state["qa_disconnect_phase"]=2;step=3
  elif step==3 and done_survive:
   print("HOST_DISCONNECT_RESULT failures=",errors);get_tree().quit(0 if baseline or errors==0 else 1)
 else:
  var phase:int=mission.mission_state.get("qa_disconnect_phase",0);var car_id:int=mission.mission_state.get("qa_disconnect_car",0)
  var car:JeepM151=mission._replica_jeeps.get(car_id)
  if step==1 and phase==1 and is_instance_valid(car) and is_instance_valid(car.driver) and car.driver.player_index==2:
   if departing:
    print("DEPART real driver disconnects from mission");step=2;nm.disconnect_network();await get_tree().create_timer(.25).timeout;get_tree().quit(0);return
   step=2
  elif not departing and step in [1,2] and phase==2 and is_instance_valid(car):
   var ghost:=is_instance_valid(mission._get_player_by_index(2));var driver:=car.driver.player_index if is_instance_valid(car.driver) else 0
   var actual_drops:=0
   for obj in mission._net_objects.values():
    if is_instance_valid(obj) and obj is TrophyPickup and obj.trophy_type=="dogtag" and obj.global_position.distance_to(car.global_position)<110.:actual_drops+=1
   print("CLIENT_DISCONNECT ghost=",ghost," slots=",mission.players.size()," driver=",driver," loot=",actual_drops," own_slot=",nm.get_local_player_index())
   check(not ghost and mission.players.size()==2 and driver==3 and actual_drops>=1 and nm.get_local_player_index()==3,"surviving client sees matching vehicle, vanished slot and recoverable loot")
   step=3;nm.send_client_weapon_action("qa_disconnect_done");await get_tree().create_timer(.5).timeout;get_tree().quit(0 if baseline or errors==0 else 1)
