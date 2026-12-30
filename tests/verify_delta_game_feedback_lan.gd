extends Node
const PORT:=18059
var host:=true
var nm:Node
var mission:MissionWorld
var step:=0
var start:=0
var ready_at:=0
var mark:Node2D
var seen:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>45000:push_error("DELTA_CUE_LAN timeout");get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(FactionRegistry.mark_seed(777,VietnamFaction.ID),7,{1:["m1911"],2:["m1911"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station";ready_at=now
  if not host:step=1
 if host and step==1 and now-ready_at>3000:
  var center:=Vector2(2400,2400)
  for p in mission.players:p.global_position=center;p.set_physics_process(false)
  mark=mission.present_delta_warning(center+Vector2(120,0),2.8,"support")
  mission.spawn_delta_trap(center+Vector2(160,0),null)
  if not is_instance_valid(mark):get_tree().quit(1);return
  step=2;ready_at=now
 elif host and step==2 and now-ready_at>1250:
  mission.cancel_delta_warning(mark);step=3;ready_at=now
  print("DELTA_CUE_LAN_HOST_PASS")
 elif host and step==3 and now-ready_at>3000:get_tree().quit(0)
 elif not host and step==1:
  for item in get_tree().get_nodes_in_group("delta_game_warning"):
   if not is_instance_valid(item) or str(item.get("kind"))!="support" or int(item.get("cue_token"))<=0:continue
   if not bool(item.get("cancelled")):seen=true
   if seen and bool(item.get("cancelled")):
    var replica:=false
    for trap in get_tree().get_nodes_in_group("delta_game_traps"):
     if trap is DeltaTrapEffect and trap.visual_replica:replica=true
    if replica:
     print("DELTA_CUE_LAN_CLIENT_PASS");step=2;nm.disconnect_network();get_tree().quit(0)
