extends Node
## Real ENet operation with a depleted, unselected primary inventory card.
## Collect the existing ordinary supply crate. No weapon use or firing.
const PORT:=17999
var nm:Node
var world:MissionWorld
var host:=true
var t0:=0
var step:=0
var ack:=0
var failures:=0
var other_before:=0
var secondary_before:=0
func check(ok:bool,label:String)->void:
 print("SUPPLY_LAN ", "host" if host else "client"," ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 if not host and step==3:return
 if Time.get_ticks_msec()-t0>90000:push_error("supply LAN timeout "+str(step));get_tree().quit(1);return
 if host and step==0 and nm.players_info.size()==2:
  step=1
  nm.operation_loadouts={1:["shotgun","pistol","grenade"],2:["shotgun","pistol","grenade"]}
  nm.operation_ready={1:true,2:true};nm.operation_preparing=true
  nm.start_operation(777,1,nm.operation_loadouts)
 if not is_instance_valid(world):
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  world.set_process(false);world._end_intro();world.phase="station"
  if host:
   for node in world.entities.get_children():
    if node is CreatureBase and not node is PlayerEntity:node.set_physics_process(false);node.set_process(false)
   var rider:=world._get_player_by_index(2)
   check(rider.operation_slots_enabled,"actual operation cards enabled")
   rider.select_weapon_by_slot(2)
   var primary:WeaponBase=rider.operation_slots[1]
   primary.ammo=0
   if primary.uses_magazines():primary.magazines_left=0;primary.mag_ammo=0
   other_before=int(world._get_player_by_index(1).operation_loadout_ammo()[0])
   secondary_before=int(rider.operation_loadout_ammo()[1])
   world.mission_state["qa_supply_stage"]=1
  else:step=1
 if host:
  var rider:=world._get_player_by_index(2)
  if not is_instance_valid(rider):return
  if step==1 and ack>=1:
   check(world.spawn_resupply_crate(rider.global_position+Vector2(100.,0.))==4,"existing operation supply boxes tagged")
   var supply:SupplyPickup
   for node in world.entities.get_children():
    if node is SupplyPickup and node.prefer_primary_inventory:
     supply=node;break
   check(is_instance_valid(supply),"actual delivered ordinary inventory crate found")
   if not is_instance_valid(supply):finish();return
   supply._collect_by(rider)
   var count:=int(rider.operation_loadout_ammo()[0])
   check(count>0 and rider.operation_selected_slot==2 and int(rider.operation_loadout_ammo()[1])==secondary_before,"unselected primary replenished, selected card preserved")
   supply._collect_by(rider)
   check(int(rider.operation_loadout_ammo()[0])==count and not supply.is_available,"one crate consumed exactly once")
   check(int(world._get_player_by_index(1).operation_loadout_ammo()[0])==other_before,"other player inventory unchanged")
   world.mission_state["qa_supply_stage"]=2;world.mission_state["qa_supply_count"]=count
   step=2
  elif step==2 and ack>=2:finish()
 else:
  var local:=world._get_local_player()
  if not is_instance_valid(local) or not local.operation_slots_enabled:return
  var stage:=int(world.mission_state.get("qa_supply_stage",0))
  if step==1 and stage==1 and local.operation_selected_slot==2 and int(local.operation_loadout_ammo()[0])==0:
   check(true,"client receives empty unselected primary")
   nm.send_client_ping(Vector2(-10000.,1.));step=2
  elif step==2 and stage==2 and int(local.operation_loadout_ammo()[0])>0:
   check(int(local.operation_loadout_ammo()[0])==int(world.mission_state.qa_supply_count) and local.operation_selected_slot==2,"exact host-confirmed primary count and selected card preserved")
   nm.send_client_ping(Vector2(-10000.,2.));step=3
   await get_tree().create_timer(.6).timeout
   finish()
func finish()->void:
 print("SUPPLY_LAN_RESULT host=",host," failures=",failures)
 get_tree().quit(1 if failures else 0)
