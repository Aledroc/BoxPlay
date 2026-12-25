extends Node
## Ordinary game roster arrivals and the shared reserve only. The test
## deliberately uses the existing arrival function, not any combat action.
const PORT:=17997
var nm:Node
var world:MissionWorld
var host:=true
var solo:=false
var t0:=0
var step:=0
var ack:=-1
var failures:=0
var seen:=0
func check(ok:bool,label:String)->void:
 print("RESERVE ", "solo" if solo else "host" if host else "client"," ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 var args:=OS.get_cmdline_user_args()
 host=not args.has("--client");solo=args.has("--solo")
 nm=get_node("/root/NetworkManager")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 t0=Time.get_ticks_msec()
 if solo:call_deferred("start_solo")
 elif host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func start_solo()->void:
 nm.start_operation(777,1,{1:["pistol"]})
 world=get_tree().current_scene as MissionWorld
 world.set_process(false);world._end_intro();world.phase="station"
 check(world.reinforcements_max==5 and world.reinforcements_left==5,"original solo budget")
 check(float(StratagemData.get_stratagem("reinforce").cooldown)==0.,"no separate cooldown")
 world.reinforcements_left=0;world.reinforcements_regen_remaining=120.
 world._tick_reinforcements(119.5)
 check(world.reinforcements_left==0 and not world._finished and is_equal_approx(world.reinforcements_regen_remaining,.5),"live solo operation remains at zero")
 world._tick_reinforcements(.5)
 check(world.reinforcements_left==1 and not world._finished and world.reinforcements_regen_remaining==0.,"zero becomes one exactly after 120 seconds")
 world._tick_reinforcements(240.)
 check(world.reinforcements_left==1 and world.reinforcements_max==5,"no passive stockpiling above one")
 var p:=world._get_local_player();p.is_dead=true;p.health=0.
 world.reinforcements_left=0;world.reinforcements_regen_remaining=120.
 world._tick_reinforcements(.05)
 check(world._finished and world.reinforcements_left==0,"full wipe at zero keeps existing defeat rule")
 finish()

func _process(delta:float)->void:
 if solo:return
 if Time.get_ticks_msec()-t0>110000:push_error("reserve LAN timeout "+str(step));get_tree().quit(1);return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.start_operation(777,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(world):
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  world.set_process(false);world._end_intro();world.phase="station"
  if host:
   for node in world.entities.get_children():
    if node is CreatureBase and not node is PlayerEntity:node.set_physics_process(false);node.set_process(false)
   check(world.reinforcements_max==10,"unchanged initial two-player cap")
   world.reinforcements_left=2;world.reinforcements_regen_remaining=0.
  else:nm.send_client_ping(Vector2(-10000.,0.));step=1
 world._tick_reinforcement_flight(delta)
 if host:
  world._publish_mission_state(world.objectives[0])
  var other:=world._get_player_by_index(2)
  if step==1 and ack>=0:
   other.is_dead=true;other.health=0.
   check(float(StratagemData.get_stratagem("reinforce").cooldown)==0. and world.stratagem_controller.is_stratagem_available("reinforce",world).ok,"available first reserve request")
   world.stratagem_controller.active_beacons.append({"id":"reinforce","visual_only":true})
   check(not world.stratagem_controller.is_stratagem_available("reinforce",world).ok,"one pending arrival request at a time")
   world.stratagem_controller.active_beacons.clear()
   check(world.revive_dead_players_at(world.landing_pos)==1 and world.reinforcements_left==1,"first actual arrival reserves one")
   check(world.revive_dead_players_at(world.landing_pos)==0,"duplicate active request does not reserve")
   step=2
  elif step==2 and ack>=1 and not world.reinforcement_in_flight():
   check(not other.is_dead and world.reinforcements_left==1,"first arrival finished")
   other.is_dead=true;other.health=0.
   check(world.stratagem_controller.is_stratagem_available("reinforce",world).ok,"second request immediately available without cooldown")
   check(world.revive_dead_players_at(world.landing_pos)==1 and world.reinforcements_left==0 and world.reinforcements_regen_remaining==120.,"second arrival starts 120-second shared countdown")
   step=3
  elif step==3 and ack>=2 and not world.reinforcement_in_flight():
   world._tick_reinforcement_regeneration(119.5)
   check(not world._finished and world.reinforcements_left==0 and is_equal_approx(world.reinforcements_regen_remaining,.5),"119.5 seconds, not yet replenished")
   world._publish_mission_state(world.objectives[0]);world.mission_state["qa_regen_stage"]=3;step=4
  elif step==4 and ack>=3:
   world._tick_reinforcement_regeneration(.5)
   check(world.reinforcements_left==1 and world.reinforcements_regen_remaining==0.,"exactly one after 120 seconds")
   world._tick_reinforcement_regeneration(240.)
   check(world.reinforcements_left==1 and world.reinforcements_max==10,"no accumulated stock or new cap")
   world._publish_mission_state(world.objectives[0]);world.mission_state["qa_regen_stage"]=4;step=5
  elif step==5 and ack>=4:
   other.is_dead=true;other.health=0.
   check(world.revive_dead_players_at(world.landing_pos)==1 and world.reinforcements_left==0 and world.reinforcements_regen_remaining==120.,"spending regenerated token restarts timer")
   world._publish_mission_state(world.objectives[0]);world.mission_state["qa_regen_stage"]=5;step=6
  elif step==6 and not is_instance_valid(other) and world.reinforcements_left==1:
   check(world.reinforcements_regen_remaining==0. and world.players.size()==1 and "1/10" in world._hud.reinforcements_label.text and "+1" not in world._hud.reinforcements_label.text,"disconnect before landing refunds exactly one and cancels timer/HUD")
   world._tick_reinforcement_regeneration(240.)
   check(world.reinforcements_left==1,"refund cannot generate another token")
   finish()
 else:
  var stage:=int(world.mission_state.get("qa_regen_stage",0))
  var own:=world._get_local_player()
  if not is_instance_valid(own) or world.mission_state.is_empty():return
  if step==1 and world.reinforcements_left==1 and not own.is_dead and not world.reinforcement_in_flight():
   check(world.reinforcements_max==10,"first arrival and stable cap received")
   nm.send_client_ping(Vector2(-10000.,1.));step=2
  elif step==2 and world.reinforcements_left==0 and not own.is_dead and not world.reinforcement_in_flight():
   check(is_equal_approx(world.reinforcements_regen_remaining,120.) and "+1 2:00" in world._hud.reinforcements_label.text,"second arrival and 120-second HUD synchronized")
   nm.send_client_ping(Vector2(-10000.,2.));step=3
  elif step==3 and stage==3:
   check(world.reinforcements_left==0 and is_equal_approx(world.reinforcements_regen_remaining,.5),"client exact remaining countdown")
   nm.send_client_ping(Vector2(-10000.,3.));step=4
  elif step==4 and stage==4:
   check(world.reinforcements_left==1 and world.reinforcements_regen_remaining==0. and world.reinforcements_max==10,"client exact +1 and unchanged cap")
   nm.send_client_ping(Vector2(-10000.,4.));step=5
  elif step==5 and stage==5 and own.is_dead and world.reinforcement_in_flight():
   check(world.reinforcements_left==0 and world.reinforcements_regen_remaining==120.,"client sees renewed countdown and cancels before touchdown")
   nm.disconnect_network();world.set_physics_process(false);step=6
   await get_tree().create_timer(.3).timeout
   finish()

func finish()->void:
 print("RESERVE_RESULT host=",host," solo=",solo," failures=",failures)
 get_tree().quit(1 if failures else 0)
