extends Node
## Real ENet peers exercising the actual supply/equipment collect path.
const PORT:=17992
var host:=true
var baseline:=false
var nm:Node
var mission:MissionWorld
var actor:PlayerEntity
var supply:SupplyPickup
var equipment:SupplyPickup
var step:=0
var ack:=-1
var t0:=0
var phase_at:=0
var failures:=0
var last_diag:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 for a in OS.get_cmdline_user_args():
  if a=="--client":host=false
  if a=="--baseline":baseline=true
 nm=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):
  if id=="qa_pickup":ack=maxi(ack,int(value)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>50000:push_error("pickup test timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false)
  actor=mission._get_player_by_index(2)
  if not host:step=1;nm.send_client_weapon_action("qa_pickup",0)
 if now-last_diag>5000:
  last_diag=now;print("DIAG host=",host," step=",step," phase=",mission.mission_state.get("qa_pickup_phase",0)," objects=",mission._net_objects.size()," wire=",nm.snapshot_wire_bytes," actor=",actor.global_position)
  for id in mission._net_objects:
   var p:=mission._net_objects[id] as SupplyPickup
   if is_instance_valid(p):print("  supply ",p.global_position," vs landing ",mission.landing_pos," available=",p.is_available)
 if host:
  if step==1 and ack>=0:
   actor.health=40.;actor.medkits=0
   supply=mission.spawn_supply(mission.landing_pos+Vector2(70,80))
   equipment=mission.spawn_equipment_drop("m60",mission.landing_pos+Vector2(170,80)) as SupplyPickup
   if not is_instance_valid(equipment):push_error("fixture failed to create actual M60 pickup");get_tree().quit(1);return
   supply.set_meta("qa_pickup",true)
   print("HOST spawned supply=",supply.global_position," equipment=",equipment.global_position," actor=",actor.global_position)
   mission.mission_state["qa_pickup_phase"]=1;step=2
  elif step==2 and ack>=1:
   var no_early:=actor.health<50. and actor.medkits==0 and supply.is_available
   if not no_early:failures+=1
   # Actual Area2D collection: move the authoritative remote actor onto the crate.
   actor.global_position=supply.global_position
   step=3;phase_at=now
  elif step==3 and now-phase_at>350 and not supply.is_available:
   var ok:=actor.medkits==PlayerEntity.MAX_MEDKITS
   if not ok:failures+=1
   print("HOST supply actual collect hp=",actor.health," medkits=",actor.medkits," available=",supply.is_available)
   mission.mission_state["qa_pickup_phase"]=2;step=4
  elif step==4 and ack>=2:
   actor.global_position=equipment.global_position;step=5;phase_at=now
  elif step==5 and now-phase_at>350 and not is_instance_valid(equipment):
   var found:=false
   for w in actor.weapons:
    if w.weapon_id=="m60":found=true;actor.select_weapon_index(actor.weapons.find(w));break
   if not found:failures+=1
   supply._set_available(true)
   mission.mission_state["qa_pickup_phase"]=3;step=6
  elif step==6 and ack>=3:
   print("HOST_PICKUP_RESULT failures=",failures," wire=",nm.snapshot_wire_bytes);get_tree().quit(0 if failures==0 else 1)
 else:
  var phase:=int(mission.mission_state.get("qa_pickup_phase",0))
  if step==1 and phase==1:
   var pk:=closest_pickup(mission.landing_pos+Vector2(70,80))
   var eq:=closest_pickup(mission.landing_pos+Vector2(170,80))
   if not is_instance_valid(pk) or not is_instance_valid(eq):return
   var art:=pk.get_node("VisualRoot/Sprite2D") as Sprite2D
   var actual_cache:=art.texture.resource_path=="res://assets/missions/op_samples.png"
   var correct_item:=str(eq.get_meta("weapon_id",""))=="m60"
   var before_hp:=actor.health;var before_med:=actor.medkits
   # Force the actual same pickup handler that a predicted local overlap calls:
   # no client is allowed to give a local heal while the host is elsewhere.
   pk._collect_by(actor)
   var no_early:=actor.health==before_hp and actor.medkits==before_med and pk.is_available
   var ok:=no_early and actual_cache and correct_item and pk.is_network_puppet and eq.is_network_puppet
   print("CLIENT pre-authority local_hp=",before_hp," -> ",actor.health," medkits=",before_med," -> ",actor.medkits," available=",pk.is_available," cache_art=",actual_cache," item=",correct_item," readonly=",ok)
   if not ok:failures+=1
   step=2;nm.send_client_weapon_action("qa_pickup",1)
  elif step==2 and phase==2:
   var pk:=closest_pickup(mission.landing_pos+Vector2(70,80))
   var ok:=is_instance_valid(pk) and not pk.is_available and not pk.visible and actor.medkits==PlayerEntity.MAX_MEDKITS
   print("CLIENT confirmed supply hidden=",ok," hp=",actor.health," medkits=",actor.medkits)
   if not ok:failures+=1
   step=3;nm.send_client_weapon_action("qa_pickup",2)
  elif step==3 and phase==3:
   var pk:=closest_pickup(mission.landing_pos+Vector2(70,80))
   var eq:=closest_pickup(mission.landing_pos+Vector2(170,80))
   var ok:=is_instance_valid(pk) and pk.is_available and pk.visible and not is_instance_valid(eq) and actor.active_weapon!=null and actor.active_weapon.weapon_id=="m60"
   if not ok:failures+=1
   print("CLIENT_PICKUP_RESULT failures=",failures," respawn_and_equipment=",ok)
   step=4;nm.send_client_weapon_action("qa_pickup",3)
   await get_tree().create_timer(.6).timeout
   get_tree().quit(0 if baseline or failures==0 else 1)
func closest_pickup(pos:Vector2)->SupplyPickup:
 for id in mission._net_objects:
  var pk:=mission._net_objects[id] as SupplyPickup
  if is_instance_valid(pk) and pk.global_position.distance_to(pos)<2.:return pk
 return null
