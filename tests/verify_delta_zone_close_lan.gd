extends Node
const PORT:=18059
var host:=true
var nm:Node
var mission:MissionWorld
var step:=0
var start:=0
var ready_at:=0
var marker:DeltaTrapEffect
var target:Vector2
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func fail(reason:String)->void:
 push_error("DELTA_CLOSE_LAN "+reason);get_tree().quit(1)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>45000:fail("timeout step="+str(step));return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(FactionRegistry.mark_seed(777,VietnamFaction.ID),7,{1:["m1911"],2:["m1911"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station";ready_at=now
  if not host:step=1
 if host and step==1 and now-ready_at>3000:
  mission._end_intro();mission.phase="station"
  var guest:=mission._get_player_by_index(2)
  if not is_instance_valid(guest):fail("no guest");return
  for p in mission.players:
   if p.airlift_active:p.finish_airlift()
   p.input_locked=false;p.set_physics_process(false)
  # Use an actual clear context around the existing mission guest.
  var center:=guest.global_position
  var found:=false
  for r in [100.,160.,220.,300.]:
   for i in 12:
    var at:=center+Vector2.from_angle(float(i)*TAU/12.)*float(r)
    if not mission.is_spawn_pos_walkable(at,10.) or not mission.is_spawn_pos_walkable(at+Vector2(49,0),10.):continue
    guest.global_position=at+Vector2(49,0)
    if not mission._delta_close_context(guest):continue
    target=at;found=true;break
   if found:break
  if not found:fail("no clear mission context");return
  marker=mission.spawn_delta_trap(target,null)
  if not is_instance_valid(marker):fail("no marker");return
  step=2;ready_at=now
 elif host and step==2:
  if is_instance_valid(marker) and marker.closed:
   print("DELTA_CLOSE_LAN_HOST_PASS");step=3;ready_at=now
  elif now-ready_at>8500:fail("host never accepted guest request")
 elif host and step==3 and now-ready_at>2200:get_tree().quit(0)
 elif not host and step==1:
  var p:=mission._get_local_player()
  if not is_instance_valid(p):return
  for item in get_tree().get_nodes_in_group("delta_game_traps"):
   if not item is DeltaTrapEffect or not item.visual_replica:continue
   if mission.phase!="station":mission.phase="station"
   if p.airlift_active:p.finish_airlift()
   p.input_locked=false;p.set_physics_process(false)
   p.global_position=item.global_position+Vector2(49,0)
   if not mission._delta_close_context(p):continue
   if not mission._request_delta_close(p):continue
   step=2;ready_at=now;return
 elif not host and step==2:
  for item in get_tree().get_nodes_in_group("delta_game_traps"):
   if item is DeltaTrapEffect and item.visual_replica and item.closed:
    print("DELTA_CLOSE_LAN_CLIENT_PASS");step=3;ready_at=now;return
  if now-ready_at>4000:fail("guest no host confirmation")
 elif not host and step==3 and now-ready_at>1000:nm.disconnect_network();get_tree().quit(0)
