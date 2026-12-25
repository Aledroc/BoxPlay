extends Node
## Actual solo automatic reserve, or real ENet client calls the fallen host.
const PORT:=17981
var role:="solo"
var net:Node
var mission:MissionWorld
var actor:PlayerEntity
var begin:=0
var step:=0
var errors:=0
var capture:=false
var capture_pending:=false
var intro_frames:=0
var frames:=0
var last_frame:=-1.
var last_intro:=-1.
var seen_flight:=false
var called:=false
var baseline_reserve:=0
var final_at:=0
var ack:Dictionary={}
var expected_clients:=1
var designated_caller:=true
var max_rope_count:=0
var max_bar:=0.
var cinema_checked:=false
var own_skin:="swat"
var selected_spot:=Vector2.ZERO
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 for a in OS.get_cmdline_user_args():
  if a in ["--host","--client"]:role=a.trim_prefix("--")
  if a=="--capture":capture=true
  if a=="--four":expected_clients=3
  if a=="--observe":designated_caller=false
  if a.begins_with("--skin="):own_skin=a.get_slice("=",1)
 net=get_node("/root/NetworkManager")
 get_tree().current_scene=null;begin=Time.get_ticks_msec()
 net.register_player_profile("QA-"+own_skin,"boykisser" if role=="host" else own_skin)
 net.client_weapon_action_received.connect(func(peer,id,v):if id=="qa_airlift_done":ack[peer]=v)
 if role=="solo":call_deferred("start_solo")
 elif role=="host":assert(net.host_game(PORT)==OK)
 else:assert(net.join_game("127.0.0.1",PORT)==OK)
func start_solo()->void:net.start_operation(3,1,{1:["pistol"]})
func check(ok:bool,label:String)->void:
 print("FLIGHT ",role," ",label," ok=",ok)
 if not ok:errors+=1
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>120000:push_error("reinforcement flight timeout "+role+" step="+str(step));get_tree().quit(1);return
 if role=="host" and step==0 and net.get_connected_peer_count()==expected_clients and net.players_info.size()==expected_clients+1:
  step=1;net.start_operation(3,1,{1:["pistol"],2:["pistol"],3:["pistol"],4:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  actor=mission._get_player_by_index(1)
  baseline_reserve=mission.reinforcements_left
  print("FLIGHT READY ",role," actors=",mission.players.size())
 if mission.phase=="landing":
  var ropes:=0
  for p in mission.players:
   if p.airlift_active and p.visible and p.airlift_offset.length()>15.:ropes+=1
  max_rope_count=maxi(max_rope_count,ropes)
  if is_instance_valid(mission._intro_top):max_bar=maxf(max_bar,mission._intro_top.size.y)
 if capture and not capture_pending and mission.phase=="landing" and mission._intro_elapsed-last_intro>.22:
  last_intro=mission._intro_elapsed;capture_pending=true;capture_image(true)
 if mission.phase!="station":return
 if not cinema_checked:
  cinema_checked=true
  var count:=1 if role=="solo" else expected_clients+1
  check(max_rope_count==count,"all distinct intro ropes %d/%d"%[max_rope_count,count])
  check(mission.camera.zoom.is_equal_approx(mission._intro_camera_zoom) and not is_instance_valid(mission._intro_bars),"camera restored and bars removed")
  if capture:
   var size:=get_viewport().get_visible_rect().size
   check(absf(max_bar-maxf(0.,(size.y-size.x*9./21.)*.5))<2.,"true 21:9 letterbox on same viewport")
  var spots:Array=mission._intro_spots.values();var separated:=true
  for i in spots.size():
   if not mission.is_spawn_pos_walkable(spots[i],16.):separated=false
   for j in range(i):if Vector2(spots[i]).distance_to(spots[j])<35.:separated=false
  check(separated,"safe separated intro spots")
 if (role=="solo" or role=="host") and step<=1:
  step=2;actor.die()
  check(actor.is_dead and not mission._finished,"actual death, mission stays active")
 elif role=="client" and actor.is_dead and not called:
  called=true;step=2
  check(mission.stratagem_controller.is_stratagem_available("reinforce",mission).ok,"client sees actual fallen host")
  var own:=mission._get_local_player()
  if designated_caller:net.send_client_stratagem("reinforce",own.global_position+Vector2(45,28))
 if mission.reinforcement_in_flight():
  var flight:Dictionary=mission._reinforcement_flight
  var age:=float(flight.age)
  if not seen_flight and actor.airlift_active and actor.visible and age<1.6:
   seen_flight=true;selected_spot=flight.spots[1]
   check(actor.is_dead and actor.input_locked and actor.collision_layer==0,"actual suspended dead slot, no early revive")
   check(actor.visual_root._resolve_skin()==("gijoe" if role=="solo" else "boykisser"),"same personal skin in aircraft")
   check(not mission.stratagem_controller.is_stratagem_available("reinforce",mission).ok,"no duplicate call while in flight")
   if role!="client":check(mission.revive_dead_players_at(selected_spot)==0 and mission.reinforcements_left==baseline_reserve-1,"duplicate reservation denied")
   print("FLIGHT visual target=",selected_spot," age=",age)
  if capture and not capture_pending and age-last_frame>.16:
   last_frame=age;capture_pending=true;capture_image(false)
  if actor.is_dead and actor.airlift_active and age<2.8 and role!="client":check_once_ladder()
 elif seen_flight and not actor.is_dead and step==2:
  step=3;final_at=now
  check(actor.health>0. and not actor.airlift_active and not actor.input_locked and actor.collision_layer==2 and not actor.collision_shape.disabled,"authoritative touchdown health/collision/input")
  check(actor.global_position.distance_to(selected_spot)<12.,"same actual caller's drop point")
  check(mission.reinforcements_left==baseline_reserve-1,"one reserve exactly")
  check(not is_instance_valid(mission._reinforcement_visual),"aircraft and ladder removed after departure")
  check(is_zero_approx(mission._airlift_wind_amount),"air ripples and foliage strength reset")
  if role=="client":net.send_client_weapon_action("qa_airlift_done",errors)
  print("FLIGHT_RESULT role=",role," failures=",errors," frames=",frames," intro_frames=",intro_frames)
 elif step==3 and now-final_at>1000 and (role!="host" or ack.size()==expected_clients):get_tree().quit(0 if errors==0 else 1)
var ladder_checked:=false
func check_once_ladder()->void:
 if ladder_checked:return
 if is_instance_valid(mission._reinforcement_visual) and mission._reinforcement_visual._ladder_lines.size()==1:
  ladder_checked=true;check(mission._airlift_wind_amount>0. or mission._reinforcement_flight.age<.12,"actual decorative ladder, ground air present")
func capture_image(is_intro:bool)->void:
 await RenderingServer.frame_post_draw
 var name:="intro-%03d"%intro_frames if is_intro else "flight-%03d"%frames
 get_viewport().get_texture().get_image().save_png("res://scratch/flight-qa/"+name+".png")
 if is_intro:intro_frames+=1
 else:frames+=1
 capture_pending=false
