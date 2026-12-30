extends Node
const PORT:=18056
var host:=true
var nm:Node
var mission:MissionWorld
var step:=0
var start:=0
var failures:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-start>60000:push_error("DELTA_LAN timeout");get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(FactionRegistry.mark_seed(777,VietnamFaction.ID),7,{1:["m1911"],2:["m1911"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:step=1
 if host and step==1:
  var center:=Vector2(2400,2400)
  for p in mission.players:p.global_position=center;p.set_physics_process(false)
  for i in VietnamFaction.IDS.size():
   var z:=mission.spawn_vietnam(center+Vector2(45.+float(i)*17.,-90.),VietnamFaction.IDS[i])
   if not is_instance_valid(z):push_error("DELTA_LAN spawn");get_tree().quit(1);return
   z.set_physics_process(false);z.warning_duration=1.;z.warning_left=.75;z.visual_root._attack_anim_timer=.22
   if z.role_id=="vn_bamboo":
    z.max_health=300.;z.health=300.
    var art:Sprite2D=z.visual_root._body_rig.get_part("forearm_left")
    z.take_localized_damage(15.,null,Vector2.ZERO,"arm_left",art.global_position,Vector2.RIGHT,"bullet",true,"forearm_left")
    z.apply_limb_mask(16,true,Vector2.RIGHT,z.global_position);z.apply_status(DamageSystem.STATUS_BURN,4.)
  mission.spawn_delta_trap(center+Vector2(160.,0.),null)
  mission.mission_state["qa_delta_center"]=center;mission.mission_state["qa_delta_stage"]=1
  step=2
  print("DELTA_LAN_HOST_PASS")
  await get_tree().create_timer(15.).timeout;get_tree().quit()
 elif not host and step==1 and int(mission.mission_state.get("qa_delta_stage",0))==1:
  mission._get_local_player().global_position=mission.mission_state.qa_delta_center
  mission._get_local_player().set_physics_process(false)
  var found:Dictionary={};var wound:=false
  for e in mission.enemies():
   if e is VietnamUnit and e.get_meta("network_visual_puppet",false) and e.role_visual_active():
    found[e.role_id]=true
    if e.role_id=="vn_bamboo":wound=e.has_lost_limb("leg_right") and not e.visual_root._body_rig.get_part("foot_right").visible and int(e.trauma_state.get("forearm_left@cells",0))!=0 and is_instance_valid(e.get_node_or_null("ActorBurn"))
  var trap_visual:=false
  for trap in get_tree().get_nodes_in_group("delta_game_traps"):
   if trap is DeltaTrapEffect and trap.visual_replica:trap_visual=true
  if found.size()==7 and mission.is_vietnam_operation() and wound and trap_visual:
   print("DELTA_LAN_CLIENT_PASS classes=",found.size()," injuries=",wound)
   step=2;nm.disconnect_network();get_tree().quit()
