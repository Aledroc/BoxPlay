extends Node
const PORT:=18041
var host:=true
var nm:Node
var mission:MissionWorld
var step:=0
var start:=0
var phase_at:=0
var ack:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,_v):
  if id=="qa_soviet":ack=true)
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-start>60000:push_error("SOV LAN timeout");get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(SovietFaction.mark_seed(22,true),9,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:step=1;nm.send_client_weapon_action("qa_soviet",0)
 if host and step==1 and ack:
  var center:=Vector2(2400,2400)
  for p in mission.players:p.global_position=center;p.set_physics_process(false)
  for i in SovietFaction.IDS.size():
   var z:=mission.spawn_soviet(center+Vector2(45.+float(i)*17.,-90.),SovietFaction.IDS[i])
   z.set_physics_process(false);z.tell_left=z.tell_duration*.75;z.visual_root._attack_anim_timer=.22
   if z.role_id in ["sov_scout","sov_guard","sov_officer"]:z.role_mode_left=1.
   if z.role_id=="sov_rifle":
    z.role_buff_left=2.;z.max_health=300.;z.health=300.
    var rig=z.visual_root._body_rig
    var art:Sprite2D=rig.get_part("forearm_left")
    z.take_localized_damage(15.,null,Vector2.ZERO,"arm_left",art.global_position,Vector2.RIGHT,"bullet",true,"forearm_left")
    var leg:Sprite2D=rig.get_part("thigh_right")
    z.take_localized_damage(100.,null,Vector2.ZERO,"leg_right",leg.global_position,Vector2.RIGHT,"bullet",true,"thigh_right")
    z.apply_status(DamageSystem.STATUS_BURN,4.)
  mission.mission_state["qa_soviet_center"]=center;mission.mission_state["qa_soviet_stage"]=1
  ack=false;step=2;phase_at=Time.get_ticks_msec()
 elif host and step==2 and ack:
  print("SOV_LAN_HOST_PASS");get_tree().quit()
 elif not host and step==1 and int(mission.mission_state.get("qa_soviet_stage",0))==1:
  mission._get_local_player().global_position=mission.mission_state.qa_soviet_center
  mission._get_local_player().set_physics_process(false)
  var found:Dictionary={}
  var role_flags:Dictionary={}
  var buff_received:=false
  var injury_received:=false
  for e in mission.enemies():
   if e is SovietUnit and e.get_meta("network_visual_puppet",false) and e.tell_left>0.:
    found[e.role_id]=true
    if e.role_visual_active():role_flags[e.role_id]=true
    if e.role_id=="sov_rifle" and e.role_visual_buff() and e.reload_left==0.:
     buff_received=true
     injury_received=e.has_lost_limb("leg_right") and not e.visual_root._body_rig.get_part("foot_right").visible and int(e.trauma_state.get("forearm_left@cells",0))!=0 and is_instance_valid(e.get_node_or_null("ActorBurn"))
  if found.size()==8 and mission.is_soviet_operation() and role_flags.size()==3 and role_flags.has("sov_scout") and role_flags.has("sov_guard") and role_flags.has("sov_officer") and buff_received and injury_received:
   print("SOV_LAN_CLIENT_PASS classes=",found.size()," roles=",role_flags.size()," buff=",buff_received," injury=",injury_received)
   step=2;nm.send_client_weapon_action("qa_soviet",1);await get_tree().create_timer(.7).timeout;get_tree().quit()
