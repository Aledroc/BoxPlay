extends Node
## Existing visual ring must match the host's confirmed boarding radius.
## Two real operations: remote operative at 120 and 90 game units.
const PORT:=17973
var client:=false
var baseline:=false
var capture:=false
var net:Node
var sd:Node
var mission:MissionWorld
var actor:PlayerEntity
var begin:=0
var round_no:=1
var host_step:=0
var client_seen:=0
var ack:=-1
var waiting_lobby:=false
var capture_pending:=false
var last_ready:=0
var failures:=0
var completed:=0
var original_intel:=0
var original_dogtag:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 client="--client" in OS.get_cmdline_user_args()
 baseline="--baseline" in OS.get_cmdline_user_args()
 capture="--capture" in OS.get_cmdline_user_args()
 net=get_node("/root/NetworkManager");sd=get_node("/root/SaveData")
 original_intel=sd.get_trophy_count("intel");original_dogtag=sd.get_trophy_count("dogtag")
 net.client_weapon_action_received.connect(func(_peer,id,v):if id=="qa_radius":ack=maxi(ack,int(v)))
 get_tree().current_scene=null;begin=Time.get_ticks_msec()
 if client:assert(net.join_game("127.0.0.1",PORT)==OK)
 else:assert(net.host_game(PORT)==OK)
func check(ok:bool,label:String)->void:
 print("RADIUS_CHECK ","CLIENT" if client else "HOST"," round=",round_no," ",label," ok=",ok)
 if not ok:failures+=1
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>200000:push_error("radius timeout client=%s round=%d step=%d seen=%d ack=%d"%[client,round_no,host_step,client_seen,ack]);get_tree().quit(1);return
 var scene:=get_tree().current_scene
 if not client and host_step==0 and not waiting_lobby and net.get_connected_peer_count()==1 and net.players_info.size()==2:
  host_step=1;net.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if scene is MissionWorld and not is_instance_valid(mission):
  mission=scene
  mission.set_process(false);mission.hazards.set_physics_process(false)
  actor=mission._get_player_by_index(2)
  actor.set_physics_process(false);actor.input_locked=false
  if not client:
   for p in mission.players:p.set_physics_process(false)
   for e in mission.enemies():e.set_physics_process(false)
   mission.phase="extraction";mission._open_extraction()
   var p1:=mission._get_player_by_index(1)
   p1.global_position=mission.extract_pos+Vector2(-30,0)
   actor.global_position=mission.extract_pos+Vector2(120 if round_no==1 else 90,0)
   mission.spawn_trophy("dogtag",actor.global_position,"qa_remote_%d"%round_no)
   mission._collect_nearest_trophy(actor)
   mission.spawn_trophy("intel",p1.global_position,"qa_host_%d"%round_no)
   mission._collect_nearest_trophy(p1)
   assert(actor.carried_trophies.dogtag==1 and p1.carried_trophies.intel==1)
  last_ready=0
 if is_instance_valid(mission) and scene==mission:
  if client:
   if client_seen==0 and now-last_ready>500:
    last_ready=now;net.send_client_weapon_action("qa_radius",round_no*10)
   var s:=int(mission.mission_state.get("qa_radius_state",0))
   if s>client_seen and not capture_pending:
    var radius:float=mission.mission_state.rings[2]
    var expected:=95.0 if s==3 else 140.0
    var distance:=actor.global_position.distance_to(mission.extract_pos)
    check(absf(radius-expected)<.01 and mission.mission_state.rings.size()==4,"snapshot ring %s radius %.1f (expected %.1f), player %.1f"%[mission.extraction_state,radius,expected,distance])
    client_seen=s
    if s==1:
     var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
     mission._input(e)
    if s==3 and capture and (not baseline or round_no==1):
     capture_pending=true;save_frame(s)
    else:net.send_client_weapon_action("qa_radius",round_no*10+s)
  else:
   if host_step==1 and ack>=round_no*10:
    publish(1);host_step=2
   elif host_step==2 and ack>=round_no*10+1:
    mission._tick_extraction(.05)
    if mission.extraction_state=="holding":
     check(true,"actual remote E reached host");publish(2);host_step=3
   elif host_step==3 and ack>=round_no*10+2:
    mission.extraction_timer=.03;mission._tick_extraction(.05)
    mission._tick_extraction(2.1)
    assert(mission.extraction_heli_touchdown())
    publish(3);host_step=4
   elif host_step==4 and ack>=round_no*10+3:
    if round_no==1:
     mission.extraction_timer=.02;mission._tick_extraction(.03)
    else:mission._tick_extraction(.05)
    assert(mission._finished)
    host_step=5
 if scene is ScreenDebrief and not waiting_lobby and ((client and client_seen==3) or (not client and host_step==5)):
  var summary:Dictionary=scene.mission_summary
  var expected_slots:=[1] if round_no==1 else [1,2]
  var trophies:Dictionary=summary.get("extracted_trophies",{})
  check(summary.get("evacuated_slots",[])==expected_slots,"confirmed final slots "+str(summary.get("evacuated_slots",[])))
  check(int(trophies.get("dogtag",-1))==(0 if round_no==1 else 1) and int(trophies.get("intel",-1))==1,"actual debrief trophies "+str(trophies))
  check(sd.get_trophy_count("dogtag")-original_dogtag==(0 if round_no==1 else 1) and sd.get_trophy_count("intel")-original_intel==round_no,"shared persistent reward")
  completed+=1
  if round_no==2:
   print("RADIUS_RESULT ","CLIENT" if client else "HOST"," completed=",completed," failures=",failures)
   waiting_lobby=true
   await get_tree().create_timer(.7).timeout
   get_tree().quit(0 if baseline or failures==0 else 1)
   return
  waiting_lobby=true;mission=null
  scene._on_menu_pressed()
  return
 if waiting_lobby and round_no==1 and is_instance_valid(scene) and scene is LobbyWorld:
  if client:
   round_no=2;client_seen=0;waiting_lobby=false
   net.send_client_weapon_action("qa_radius",19)
  elif ack>=19:
   round_no=2;host_step=1;waiting_lobby=false
   net.start_operation(3,1,{1:["pistol"],2:["pistol"]})
func publish(s:int)->void:
 var rings:=mission._collect_objective_rings()
 var expected:=95.0 if s==3 else 140.0
 check(rings.size()==1 and absf(rings[0].z-expected)<.01,"authoritative ring %s radius %.1f (expected %.1f)"%[mission.extraction_state,rings[0].z,expected])
 mission._publish_mission_state(null)
 mission.mission_state["qa_radius_state"]=s
func save_frame(s:int)->void:
 mission.set_physics_process(false)
 var cam:=mission.get_node_or_null("Camera2D") as Camera2D
 if cam:
  cam.global_position=mission.extract_pos
  cam.reset_smoothing()
 mission._markers.queue_redraw()
 for i in 3:await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/radius-qa/radius-"+("before" if baseline else "after")+"-"+str(120 if round_no==1 else 90)+".png")
 capture_pending=false
 mission.set_physics_process(true)
 net.send_client_weapon_action("qa_radius",round_no*10+s)
