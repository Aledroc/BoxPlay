extends Node
## Real prepared operation with two ENet peers. The actual host-owned supply
## area grants a support slot only after physical pickup.
const PORT:=17987
var host:=true
var capture:=false
var nm:Node
var mission:MissionWorld
var actor:PlayerEntity
var t0:=0
var step:=0
var ack:=-1
var sent_at:=0
var initial_grenades:=0
var failures:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 for a in OS.get_cmdline_user_args():
  if a=="--client":host=false
  if a=="--capture":capture=true
 nm=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 nm.loadout_phase_received.connect(func(_roster):
  if not host:
   nm.report_loadout_ready(2,true,["m16a1","pistol","grenade"],["turret_m60","napalm_f4","m60","m79"])
 )
 nm.client_weapon_action_received.connect(func(_peer,id,value):
  if id=="qa_slots":ack=maxi(ack,int(value)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>115000:push_error("operation slots timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1
  nm.open_loadout_phase({})
  nm.report_loadout_ready(1,true,["uzi","pistol","grenade"],["turret_m60","napalm_f4","m60","m79"])
 if host and step==1 and nm.all_operation_ready():
  step=2;nm.start_operation(3,1,{})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station";mission._set_intro_hud_alpha(1.);actor=mission._get_player_by_index(2)
  assert(actor.operation_slots_enabled and mission.strict_operation_slots)
  assert(actor.operation_selected_slot==1 and actor.active_weapon.weapon_id=="m16a1")
  assert(not actor.operation_slots.has(3) and actor.operation_grenade.weapon_id=="grenade")
  initial_grenades=actor.operation_grenade.ammo
  print(("HOST" if host else "CLIENT")," initial slots=",actor.operation_loadout_ids()," grenade=",initial_grenades)
  if not host:
   step=2;nm.send_client_weapon_action("slot",2)
 if host:
  if step==2 and ack>=1:
   assert(actor.operation_selected_slot==2 and not actor.operation_slots.has(3))
   mission.players[0].global_position=actor.global_position+Vector2(120,0)
   mission.spawn_equipment_drop("m60",actor.global_position)
   step=3
  elif step==3 and ack>=2:
   assert(actor.operation_selected_slot==3 and actor.operation_slots[3].weapon_id=="m60")
   mission.spawn_equipment_drop("m79",actor.global_position)
   step=4
  elif step==4 and ack>=3:
   assert(actor.operation_slots[3].weapon_id=="m79_thumper" and not has_weapon(actor,"m60"))
   assert(actor.operation_selected_slot==4 and actor.active_weapon==null)
   step=5
  elif step==5 and ack>=4:
   assert(actor.operation_selected_slot==4 and actor.operation_grenade.ammo==initial_grenades and actor.operation_grenade_selected)
   print("HOST SLOT_RESULT final=",actor.operation_loadout_ids()," selected=",actor.operation_selected_slot," grenades=",actor.operation_grenade.ammo," raw=",nm.snapshot_raw_bytes," wire=",nm.snapshot_wire_bytes)
   get_tree().quit(0)
 else:
  if step==2 and actor.operation_selected_slot==2:
   step=3;sent_at=now;nm.send_client_weapon_action("slot",3)
  elif step==3 and now-sent_at>450:
   assert(actor.operation_selected_slot==2 and not actor.operation_slots.has(3))
   print("CLIENT empty slot 3 ignored")
   step=4;nm.send_client_weapon_action("qa_slots",1)
   if capture:await shot("empty")
  elif step==4 and actor.operation_slots.has(3) and actor.operation_slots[3].weapon_id=="m60":
   step=5;nm.send_client_weapon_action("slot",3)
  elif step==5 and actor.operation_selected_slot==3 and actor.active_weapon.weapon_id=="m60":
   print("CLIENT support picked, now slot 3 M60")
   step=6
   if capture:await shot("support")
   nm.send_client_weapon_action("qa_slots",2)
  elif step==6 and actor.operation_slots.has(3) and actor.operation_slots[3].weapon_id=="m79_thumper":
   assert(not has_weapon(actor,"m60"))
   step=7;nm.send_client_weapon_action("slot",4)
  elif step==7 and actor.operation_selected_slot==4 and actor.active_weapon==null:
   print("CLIENT replaced support; selected machete")
   step=8
   if capture:await shot("machete")
   nm.send_client_weapon_action("qa_slots",3);nm.send_client_weapon_action("clear_brush")
  elif step==8 and actor.brush_clear_timer>0.:
   print("CLIENT authoritative machete swing")
   step=9
   if capture:await shot("swing")
  elif step==9 and actor.brush_clear_timer<=0.:
   step=10
   var key:=InputEventKey.new();key.keycode=KEY_G;key.pressed=true
   mission._unhandled_input(key)
  elif step==10 and actor.operation_grenade.ammo==initial_grenades and actor.operation_grenade_selected and not actor.operation_selection_pending:
   assert(actor.active_weapon==null and actor.operation_selected_slot==4)
   print("CLIENT SLOT_RESULT final=",actor.operation_loadout_ids()," selected=",actor.operation_selected_slot," grenade=",actor.operation_grenade.ammo)
   step=11
   if capture:await shot("grenade-selection")
   nm.send_client_weapon_action("qa_slots",4)
   await get_tree().create_timer(.7).timeout
   get_tree().quit(0)
func has_weapon(player:PlayerEntity,id:String)->bool:
 for w in player.weapons:
  if is_instance_valid(w) and w.weapon_id==id:return true
 return false
func shot(name:String)->void:
 mission.hud._sync_p1_tactical_hud()
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/operation-slots-"+name+".png")
