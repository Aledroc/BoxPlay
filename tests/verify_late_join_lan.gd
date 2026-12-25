extends Node
## Real ENet peers, frozen benign scenario. Actual join handshake, authoritative
## mission snapshot, roster, reserve and existing entrance animation.
const PORT:=17993
const SEED_VALUE:=777
const TIME_VALUE:=817.25
var nm:Node
var world:MissionWorld
var host:=true
var zero:=false
var start_ms:=0
var step:=0
var failures:=0
var left_at:=0
var ack:=0
var reserved_seen:=false
var flight_seen:=false
var prep_seen:=false
var return_started:=false
var attempt:=1
var next_join_at:=0
var first_player_id:=0
var first_host_id:=0
var first_host_position:=Vector2.ZERO
var rejection:=""
var expected_host_medkits:=1

func check(ok:bool,label:String)->void:
 print("LATE_JOIN ", "host" if host else "client"," #",attempt," ",label," ok=",ok)
 if not ok:failures+=1

func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 host=not OS.get_cmdline_user_args().has("--client")
 zero=OS.get_cmdline_user_args().has("--zero")
 get_tree().current_scene=null
 nm=get_node("/root/NetworkManager")
 nm.register_player_profile("QA-HOST" if host else "QA-LATE","gijoe" if host else "swat")
 nm.client_ping_requested.connect(func(_pid,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 nm.join_rejected.connect(func(reason):rejection=reason)
 start_ms=Time.get_ticks_msec()
 if host:
  assert(nm.host_game(PORT+1 if zero else PORT)==OK)
  call_deferred("start_host")
 else:assert(nm.join_game("127.0.0.1",PORT+1 if zero else PORT)==OK)

func start_host()->void:
 nm.start_operation(SEED_VALUE,1,{1:["pistol"]})
 world=get_tree().current_scene as MissionWorld
 world.set_process(false);world._end_intro();world.phase="station"
 world.operation_time_remaining=TIME_VALUE
 world.objectives[0].done=true;world.objectives[0].state["started"]=true
 var p:=world._get_player_by_index(1)
 p.medkits=expected_host_medkits;p.grant_spawn_invulnerability(999.)
 p.global_position=world.landing_pos
 first_host_position=p.global_position
 first_host_id=p.get_instance_id()
 # Only ordinary visuals/lifecycle are under test. Avoid unrelated AI tick.
 for node in world.entities.get_children():
  if node is CreatureBase and not node is PlayerEntity:node.set_physics_process(false);node.set_process(false)
 if zero:world.reinforcements_left=0
 check(world.players.size()==1 and world.reinforcements_max==5 and world.reinforcements_left==(0 if zero else 5),"initial solo budget")
 print("HOST_LATE_JOIN_READY")

func _process(delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start_ms>150000:
  push_error("late join timeout host=%s step=%d attempt=%d"%[host,step,attempt]);get_tree().quit(1);return
 if host:
  if not is_instance_valid(world):return
  world._tick_reinforcement_flight(delta)
  world._publish_mission_state(world.objectives[0])
  if zero:
   if nm._late_join_serial==0 and nm.get_connected_peer_count()==0 and now-start_ms>10000:
    check(world.players.size()==1 and world.reinforcements_left==0 and nm._late_join_pending.is_empty(),"zero budget refused without roster or token")
    finish()
   return
  var pending:Dictionary=nm._late_join_pending
  var p:=world._get_player_by_index(2)
  if not pending.is_empty() and not reserved_seen:
   reserved_seen=true
   check(world.players.size()==1 and world.reinforcements_left==5,"reserve only slot before client acknowledgment")
  if step==0 and is_instance_valid(p):
   step=1;first_player_id=p.get_instance_id()
   check(world.reinforcements_left==4 and world.reinforcements_max==5,"first admission debited exactly one")
   check(p.is_dead and p.airlift_active and p.input_locked and world.reinforcement_in_flight(),"first admission uses existing entrance while locked")
  elif step==1 and ack>=1 and is_instance_valid(p) and not p.is_dead and not world.reinforcement_in_flight():
   check(world.reinforcements_left==4 and world.players.size()==2,"first completed flight remains one debit after duplicate ready")
   step=2
  elif step==2 and not is_instance_valid(p):
   check(world.players.size()==1 and world.reinforcements_left==4,"completed entry disconnect does not refund")
   step=3
  elif step==3 and is_instance_valid(p):
   check(p.get_instance_id()!=first_player_id and world.reinforcements_left==3 and p.is_dead,"second admission has a fresh actor and reserved token")
   step=4
  elif step==4 and not is_instance_valid(p):
   if world.reinforcements_left==4:
    check(world.players.size()==1 and world._mission_deaths==0,"disconnect before landing returned exactly one reserved token")
    step=5
  elif step==5 and is_instance_valid(p):
   check(world.reinforcements_left==3 and p.is_dead,"third admission debited one after early cancellation")
   step=6
  elif step==6 and ack>=3 and is_instance_valid(p) and not p.is_dead and not world.reinforcement_in_flight():
   var original:=world._get_player_by_index(1)
   check(world.players.size()==2 and world.reinforcements_left==3 and world.reinforcements_max==5 and world._mission_deaths==0,"no additional actors, reserves or deaths")
   check(original.get_instance_id()==first_host_id and original.medkits==expected_host_medkits and original.global_position.distance_to(first_host_position)<8.,"original host identity, position and inventory kept")
   check(world.objectives[0].done and world.operation_time_remaining==TIME_VALUE,"existing progress and operation clock kept")
   step=7;return_started=true
   await nm.leave_host_operation()
   await get_tree().create_timer(1.).timeout
   finish()
  return
 # client
 if zero:
  if not rejection.is_empty():
   check("Подкрепления" in rejection or "подкреплений" in rejection,"explicit zero-pool refusal")
   check(not get_tree().current_scene is MissionWorld and not nm.is_network_active(),"zero-pool never entered operation")
   finish()
  return
 if next_join_at!=0:
  if now>=next_join_at:
   next_join_at=0;assert(nm.join_game("127.0.0.1",PORT+1 if zero else PORT)==OK)
  return
 if attempt==4:
  if get_tree().current_scene is LobbyWorld and not is_instance_valid(world):
   check(not nm.is_client(),"host departure returns to camp")
   finish()
  return
 if not is_instance_valid(world):
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  world.set_process(false)
 if world.late_join_loading and not prep_seen:
  prep_seen=true
  var pending_slot:=world._get_local_player()
  check(is_instance_valid(pending_slot) and pending_slot.is_dead and pending_slot.input_locked,"bootstrap hides and locks local placeholder")
  # Duplicate actual readiness RPC must not double charge.
  if nm._late_join_client_nonce!=0:nm.rpc_late_join_ready.rpc_id(1,nm._late_join_client_nonce)
 if world.late_join_loading:return
 var local:=world._get_local_player()
 if not is_instance_valid(local) or world.mission_state.is_empty():return
 world._tick_reinforcement_flight(delta)
 if world.reinforcement_in_flight() and not flight_seen:
  flight_seen=true
  check(local.player_index==2 and world.players.size()==2,"actual roster slot and remote host actor")
  print("LATE_JOIN_SNAPSHOT phase=",world.phase," seed=",world.mission_seed," done=",world.objectives[0].done," time=",world.operation_time_remaining," reserves=",world.reinforcements_left,"/",world.reinforcements_max)
  check(world.phase=="station" and world.mission_seed==SEED_VALUE and world.objectives[0].done and absf(world.operation_time_remaining-TIME_VALUE)<.01,"current seed, phase, objective progress and time received")
  check(world.reinforcements_max==5 and world.reinforcements_left==(4 if attempt==1 else 3),"authoritative pool and unchanged maximum")
  if attempt==2:
   check(local.is_dead and local.input_locked,"cancellation before physical arrival")
   reconnect(now,3);return
 if flight_seen and not world.reinforcement_in_flight() and not local.is_dead and not (attempt==1 and step==1):
  check(not local.airlift_active and not local.input_locked and local.health>0. and local.collision_layer!=0,"actual entrance completes and input/collision restored")
  check(world._get_player_by_index(1).medkits==expected_host_medkits,"authoritative existing teammate inventory received")
  nm.send_client_ping(Vector2(-10000.,float(attempt)))
  if attempt==1:
   step=1;await get_tree().create_timer(.6).timeout
   reconnect(Time.get_ticks_msec(),2)
  else:attempt=4;world.set_process(true)

func reconnect(now:int,next:int)->void:
 attempt=next;flight_seen=false;prep_seen=false
 nm.disconnect_network()
 var old:=world;world=null;get_tree().current_scene=null
 old.queue_free()
 next_join_at=now+1200

func finish()->void:
 print("LATE_JOIN_RESULT host=",host," zero=",zero," failures=",failures)
 get_tree().quit(1 if failures else 0)
