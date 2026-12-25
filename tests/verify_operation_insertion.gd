extends Node
## Real solo or 4-peer ENet intro. Run the normal game clock and actual skin rig.
const PORT:=17980
var role:="solo"
var net:Node
var mission:MissionWorld
var begin:=0
var launched:=false
var capture:=false
var frames:=0
var capture_pending:=false
var last_frame:=-1.
var errors:=0
var max_rope_count:=0
var seen:Dictionary={}
var release_order:Array[int]=[]
var after_at:=0
var move_origin:=Vector2.ZERO
var move_started:=false
var done_slots:Dictionary={}
var reported:=false
var reported_at:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 var skin:="boxhead"
 for a in OS.get_cmdline_user_args():
  if a in ["--host","--client"]:role=a.trim_prefix("--")
  if a=="--capture":capture=true
  if a.begins_with("--skin="):skin=a.get_slice("=",1)
 net=get_node("/root/NetworkManager")
 get_tree().current_scene=null;begin=Time.get_ticks_msec()
 net.client_weapon_action_received.connect(func(peer,id,v):if id=="qa_intro_done":done_slots[peer]=v)
 net.register_player_profile("QA-"+skin,skin)
 if role=="solo":
  call_deferred("start_solo")
 elif role=="host":assert(net.host_game(PORT)==OK)
 else:assert(net.join_game("127.0.0.1",PORT)==OK)
func start_solo()->void:
 net.start_operation(3,1,{1:["pistol"]})
func check(ok:bool,label:String)->void:
 print("INSERTION ",role," ",label," ok=",ok)
 if not ok:errors+=1
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>170000:push_error("insertion timeout "+role);get_tree().quit(1);return
 if role=="host" and not launched and net.get_connected_peer_count()==3 and net.players_info.size()==4:
  launched=true;net.start_operation(3,1,{1:["pistol"],2:["pistol"],3:["pistol"],4:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  print("INSERTION READY ",role," actors=",mission.players.size())
  check(mission.players.size()==(1 if role=="solo" else 4),"real roster size")
 if reported:
  if role=="solo" or (role=="host" and done_slots.size()==3 and now-reported_at>2500) or (role=="client" and now-reported_at>1000):get_tree().quit(0 if errors==0 else 1)
  return
 if mission._intro_started and mission.phase=="landing":
  var ropes:=0
  for p in mission.players:
   if not is_instance_valid(p):continue
   if p.airlift_active and p.visible and p.airlift_offset.length()>15.:
    ropes+=1
    if not seen.has(p.player_index):
     seen[p.player_index]=true
     check(p.input_locked and p.collision_layer==0 and p.collision_mask==0,"slot %d suspended and locked, skin %s"%[p.player_index,p.visual_root._resolve_skin()])
   if seen.has(p.player_index) and not p.airlift_active and not release_order.has(p.player_index):
    release_order.append(p.player_index)
    check(not p.input_locked and p.collision_layer==2 and p.visible,"slot %d control restored at contact"%p.player_index)
  max_rope_count=maxi(max_rope_count,ropes)
  if capture and not capture_pending and mission._intro_elapsed-last_frame>=.15:
   last_frame=mission._intro_elapsed;capture_pending=true;save_frame()
 elif mission._intro_started and mission.phase=="station":
  if after_at==0:
   after_at=now
   for p in mission.players:
    if seen.has(p.player_index) and not p.airlift_active and not release_order.has(p.player_index):release_order.append(p.player_index)
    check(not p.airlift_active and not p.input_locked and p.visible and p.collision_layer==2,"slot %d final real actor"%p.player_index)
   var expected:=mission.players.size()
   check(seen.size()==expected and release_order.size()==expected and max_rope_count==expected,"all %d actual ropes/rigs, peak %d, order %s"%[expected,max_rope_count,release_order])
   var sorted:=release_order.duplicate();sorted.sort()
   check(sorted==release_order,"same ascending contact order")
   var spots:Array=mission._intro_spots.values()
   var spacing:=true
   for i in spots.size():
    if not mission.is_spawn_pos_walkable(spots[i],16.):spacing=false
    for j in range(i):if Vector2(spots[i]).distance_to(spots[j])<36.:spacing=false
   check(spacing,"ground points valid and separated")
   check(not is_instance_valid(mission._intro_rope_root) and not is_instance_valid(mission._heli),"no lingering rope or helicopter")
   move_origin=mission._get_local_player().global_position
   Input.action_press("p1_move_right");move_started=true
  elif now-after_at>1000 and move_started:
   Input.action_release("p1_move_right");move_started=false
   check(mission._get_local_player().global_position.distance_to(move_origin)>10.,"actual local movement after introduction")
   print("INSERTION_RESULT role=",role," failures=",errors," frames=",frames," peak=",max_rope_count," order=",release_order)
   reported=true;reported_at=now
   if role=="client":net.send_client_weapon_action("qa_intro_done",errors)
func save_frame()->void:
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/insertion-qa/frame-%03d.png"%frames)
 frames+=1;capture_pending=false
