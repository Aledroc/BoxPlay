extends Node
## Verify independent game progress through the actual preparation RPC,
## host-owned actor, remote radio call and client visual replica.
const PORT:=17993
var host:=true
var nm:Node
var sd:Node
var mission:MissionWorld
var start:=0
var step:=0
var done:=false
var failures:=0
var last_diag:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");sd=get_node("/root/SaveData")
 get_tree().current_scene=null
 sd.progress["upgrades"]={}
 sd.set_upgrade_level("pistol",1 if host else 2,false)
 sd.set_upgrade_level("flare",0 if host else 3,false)
 sd.set_upgrade_level("m60",0 if host else 1,false)
 sd.set_upgrade_level("stratagem:m60",0 if host else 3,false)
 nm.client_weapon_action_received.connect(func(_peer,id,_value):
  if id=="qa_upgrade_done":done=true)
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>65000:push_error("upgrade LAN timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if now-last_diag>10000:last_diag=now;print("DIAG host=",host," step=",step," peers=",nm.get_connected_peer_count())
 if step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1
  if not host:nm.rpc_loadout_ready.rpc_id(1,1,false,["shotgun"],["flare"],{"rank":20,"upgrades":{"pistol":4}})
  nm.report_loadout_ready(1 if host else 2,true,["pistol"],["flare","m60"])
 if host and step==1 and bool(nm.operation_ready.get(2,false)):
  check(nm.get_operation_upgrade_levels(1).get("pistol",0)==1,"forged other player slot rejected")
  var second:Dictionary=nm.get_operation_upgrade_levels(2)
  check(second.get("pistol",0)==2 and second.get("m60",0)==1 and second.get("stratagem:m60",0)==3,"independent weapon and support-call levels accepted for client")
  step=2;nm.start_operation(3,1,nm.operation_loadouts)
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  step=3;mission.set_process(false);mission.phase="station"
  var mine:=mission._get_local_player();mine.input_locked=false
  var one:=mission._get_player_by_index(1);var two:=mission._get_player_by_index(2)
  if host:
   one.input_locked=false;two.input_locked=false
   check(is_equal_approx(one.active_weapon.damage,24.) and is_equal_approx(two.active_weapon.damage,30.),"host actual individual game stats 24/30")
   check(is_equal_approx(float(mission.stratagem_controller._armory_modifiers("flare").light_radius_mult),1.),"host unupgraded flare remains unchanged")
  else:
   check(is_equal_approx(mine.active_weapon.damage,30.),"client actual personal upgrade on spawn")
   check(is_equal_approx(float(mission.stratagem_controller._armory_modifiers("flare").light_radius_mult),1.15),"client local stratagem UI uses own upgrade")
   # Mid-operation attempts to overwrite preparation must not alter host profile.
   nm.rpc_loadout_ready.rpc_id(1,2,true,["pistol"],["flare"],{"rank":20,"upgrades":{"pistol":4,"flare":0}})
   nm.send_client_stratagem("flare",mine.global_position+Vector2(70,45))
 if host and step==3:
  if mission._remote_stratagem_controllers.has(2):
   var ctrl:StratagemController=mission._remote_stratagem_controllers[2]
   if not ctrl.active_beacons.is_empty():
    check(nm.get_operation_upgrade_levels(2).get("pistol",0)==2,"stale mid-operation profile overwrite refused")
    check(is_equal_approx(float(ctrl._armory_modifiers("flare").duration_mult),1.25),"host remote caller uses individual upgrades")
    ctrl.tick(10.,mission)
    var result:StrikeEffect=null
    for n in mission.entities.get_children():
     if n is StrikeEffect and n.strike_id=="flare":result=n;break
    check(is_instance_valid(result) and is_equal_approx(result.game_duration_mult,1.25) and is_equal_approx(result.game_light_radius_mult,1.15),"actual remote game call spawns upgraded flare")
    mission.mission_state["qa_upgrade_phase"]=1;step=4
 elif host and step==4 and done:
  print("HOST_UPGRADE_LAN_RESULT failures=",failures);get_tree().quit(0 if failures==0 else 1)
 elif not host and step==3 and int(mission.mission_state.get("qa_upgrade_phase",0))==1:
  var replicated:StrikeEffect=null
  for id in mission._net_objects:
   var n=mission._net_objects[id]
   if n is StrikeEffect and n.strike_id=="flare":replicated=n;break
  check(is_instance_valid(replicated) and replicated.visual_replica and is_equal_approx(replicated.game_duration_mult,1.25) and is_equal_approx(replicated.game_light_radius_mult,1.15),"actual client replica displays confirmed upgrade")
  step=4;nm.send_client_weapon_action("qa_upgrade_done")
  print("CLIENT_UPGRADE_LAN_RESULT failures=",failures)
  await get_tree().create_timer(.6).timeout
  get_tree().quit(0 if failures==0 else 1)
