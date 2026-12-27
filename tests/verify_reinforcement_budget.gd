extends Node
## Real solo death, and two ENet processes with the client calling back a downed host.
const PORT:=17943
var role:="solo"
var mission:MissionWorld
var nm:Node
var started:=0
var phase:=0
var dead_seen:=false
var called:=false
var beacon_seen:=false
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
 if not ok:failures.append(msg);push_error(msg)
func finish()->void:
 print("PASS REINFORCEMENTS ",role if failures.is_empty() else "FAIL "+role+" "+str(failures))
 get_tree().quit(0 if failures.is_empty() else 1)
func _ready()->void:
 for a in OS.get_cmdline_user_args():
  if a in ["--host","--client"]:role=a.trim_prefix("--")
 for n in range(1,5):check(MissionWorld.reinforcement_budget_for_players(n)==n*5,"budget for %d"%n)
 if role=="solo":call_deferred("solo_test");return
 nm=get_node("/root/NetworkManager");nm.auto_launch_world_on_start=false
 nm.match_started.connect(func(_m,_w,_d):call_deferred("launch_mission"))
 if role=="host":check(nm.host_game(PORT)==OK,"host bind")
 else:check(nm.join_game("127.0.0.1",PORT)==OK,"client connect")
func launch_mission()->void:
 mission=load("res://world/missions/mission_world.tscn").instantiate()
 mission.mission_seed=777;mission.local_stratagems=["turret_m60","napalm_f4","m60","artillery_105"]
 get_tree().root.add_child(mission);get_tree().current_scene=mission;started=Time.get_ticks_msec()
 print(role," players ",mission.players.size()," reserve ",mission.reinforcements_left)
 check(mission.players.size()==2 and mission.reinforcements_max==10,"actual two-player start reserve 10")
func solo_test()->void:
 mission=load("res://world/missions/mission_world.tscn").instantiate();mission.mission_seed=777
 get_tree().root.add_child(mission);get_tree().current_scene=mission
 mission.set_process(false);mission.set_physics_process(false);mission._end_intro()
 var p:PlayerEntity=mission.players[0];p.set_physics_process(false)
 check(mission.players.size()==1 and mission.reinforcements_left==5 and not mission.stratagem_controller.is_stratagem_available("reinforce",mission).ok,"solo starts with five; no fallen operatives cannot consume call")
 p.die();await get_tree().process_frame
 var casualty:bool=not mission._finished and p.is_dead and mission.has_fallen_operatives() and mission.stratagem_controller.is_stratagem_available("reinforce",mission).ok
 mission.phase="station";mission._tick_reinforcements(2.6)
 # The actor touches down before the helicopter leaves. Finish the actual
 # cinematic before testing another wipe, not an arbitrary three seconds.
 mission._tick_reinforcement_flight(mission.REINFORCEMENT_FLIGHT_VISUAL.end_time(1)+.1)
 await get_tree().physics_frame;await get_tree().process_frame
 check(casualty and not mission.reinforcement_in_flight() and not p.is_dead and mission.reinforcements_left==4 and not p.collision_shape.disabled,"auto solo reserve consumed once and collider restored after completed flight")
 mission.reinforcements_left=0;p.die();mission._tick_reinforcements(.1)
 check(mission._finished and not mission.stratagem_controller.is_stratagem_available("reinforce",mission).ok,"zero reserve ends all-dead operation after arrival completes")
 finish()
func send_key(code:Key,pressed:bool)->void:
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;e.ctrl_pressed=pressed;Input.parse_input_event(e)
func _process(_dt:float)->void:
 if role=="solo":return
 if role=="host" and phase==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  phase=1;nm.start_lan_match(GameManager.GameMode.COOP,0,0)
 if not is_instance_valid(mission):return
 var t:=Time.get_ticks_msec()-started
 var host_player:=mission._get_player_by_index(1)
 if role=="host":
  if phase==1 and mission.phase=="station":
   host_player.die();phase=2
   check(not mission._finished and mission.get_alive_players().size()==1,"single death preserves active mission")
  if phase==2 and not host_player.is_dead and t>4000:
   check(mission.reinforcements_left==9 and not host_player.collision_shape.disabled,"one authoritative reserve spent, collision restored")
   print("HOST REVIVED reserve=",mission.reinforcements_left," pos=",host_player.global_position)
   phase=3;started=Time.get_ticks_msec()
  if phase==3 and t>1800 and t<3000:finish()
  elif t>18000:check(false,"host timed out waiting for real client reinforcement");finish()
 else:
  if host_player.is_dead and not dead_seen:
   dead_seen=true;check(not mission._finished and mission.reinforcements_left==10,"client sees casualty, mission continues with ten")
   check(mission.stratagem_controller.is_stratagem_available("reinforce",mission).ok,"client sees reinforcement available")
   mission.stratagem_controller.armed_stratagem_id="reinforce"
   var me:=mission._get_local_player();nm.send_client_stratagem("reinforce",me.global_position+Vector2(170,0));mission.stratagem_controller.cancel_armed();called=true
  if called and not mission.stratagem_controller.active_beacons.is_empty():
   beacon_seen=true
   check(bool(mission.stratagem_controller.active_beacons[0].get("visual_only",false)),"client only displays confirmed beacon")
  if called and not host_player.is_dead and mission.reinforcements_left==9:
   check(beacon_seen and not mission._finished,"host/client confirmed revive and same reserve")
   print("CLIENT REVIVED reserve=",mission.reinforcements_left," beacon=",beacon_seen);finish()
  elif t>16000:check(false,"client timed out waiting for revive");finish()
