extends Node
## Existing mission-area effects must always be visible in the actual game
## before a player can be affected, on either connected presentation.
const PORT:=17969
var client:=false
var baseline:=false
var capture:=false
var net:Node
var mission:MissionWorld
var begin:=0
var step:=0
var ack:=-1
var sent:=0
var samples:=0
var failures:=0
var actor:PlayerEntity
var capturing:=false
func _ready()->void:
 client="--client" in OS.get_cmdline_user_args()
 baseline="--baseline" in OS.get_cmdline_user_args()
 capture="--capture" in OS.get_cmdline_user_args()
 net=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 net.client_weapon_action_received.connect(func(_peer,id,v):if id=="qa_zones":ack=maxi(ack,int(v)))
 begin=Time.get_ticks_msec()
 if client:assert(net.join_game("127.0.0.1",PORT)==OK)
 else:assert(net.host_game(PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>120000:push_error("zone QA timeout client=%s step=%d ack=%d samples=%d"%[client,step,ack,samples]);get_tree().quit(1);return
 if not client and step==0 and net.get_connected_peer_count()==1 and net.players_info.size()==2:
  step=1;net.start_operation(777,3,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false)
  mission.hazards.set_physics_process(false)
  actor=mission._get_player_by_index(2)
  actor.set_physics_process(false)
  actor.spawn_invulnerability_timer=0.
  if not client:
   for p in mission.players:
    p.set_physics_process(false)
    p.global_position=mission.landing_pos
   for e in mission.enemies():e.set_physics_process(false)
   for ms in mission.station_modifier_states:ms.mods=[];ms.state="hidden"
   mission.station_modifier_states[0].mods=[MissionModifiers.get_by_id("agent_purple")]
   mission.station_modifier_states[1].mods=[MissionModifiers.get_by_id("dry_season")]
 if not client:
  if step==1 and ack>=0:
   mission.reveal_station_modifiers(0,false)
   actor.global_position=mission._chemical_clouds[0].pos
   var hp:=actor.health
   mission.tick_modifier_effects(.5)
   print("HOST actual cloud HP ",hp," -> ",actor.health)
   publish(1,mission._chemical_clouds,0)
  elif step==2 and ack>=1:
   mission.station_modifier_states[0].state="dormant";mission._refresh_active_modifiers()
   var hp:=actor.health;mission.tick_modifier_effects(.5);assert(is_equal_approx(hp,actor.health))
   publish(2,[],0)
  elif step==3 and ack>=2:
   mission.reveal_station_modifiers(0,false)
   publish(3,mission._chemical_clouds,0)
  elif step==4 and ack>=3:
   mission.station_modifier_states[0].state="cleared"
   mission.reveal_station_modifiers(1,false)
   mission._dry_fire_timer=0.
   mission.tick_modifier_effects(.1)
   actor.global_position=mission._dry_fires[0].pos
   var hp:=actor.health;mission.tick_modifier_effects(.25)
   print("HOST actual fire HP ",hp," -> ",actor.health)
   publish(4,mission._dry_fires,1)
  elif step==5 and ack>=4:
   mission.tick_modifier_effects(6.0)
   publish(5,[],1)
  elif step==6 and ack>=5:
   print("HOST_MODIFIER_ZONE_RESULT failures=",failures," wire=",net.snapshot_wire_bytes)
   get_tree().quit(0 if baseline or failures==0 else 1)
 else:
  if samples==0 and now-sent>800:sent=now;net.send_client_weapon_action("qa_zones",0)
  var s:=int(mission.mission_state.get("qa_zones",0))
  if s<=samples or capturing:return
  sample(s,mission.mission_state.qa_zone_list,float(mission.mission_state.qa_zone_hp))
  if capture and s in [1,4]:
   capturing=true;save_frame(s)
  else:report(s)
func publish(s:int,areas:Array,kind:int)->void:
 var expected:Array=[]
 for area in areas:expected.append([area.pos,area.radius,kind])
 sample(s,expected,actor.health)
 mission._publish_mission_state(mission.objectives[0])
 mission.mission_state["qa_zones"]=s
 mission.mission_state["qa_zone_list"]=expected
 mission.mission_state["qa_zone_hp"]=actor.health
 step=s+1
func sample(s:int,expected:Array,hp:float)->void:
 var nodes:Array=[]
 for n in get_tree().get_nodes_in_group("modifier_zone_visual"):
  if is_instance_valid(n) and not n.is_queued_for_deletion():nodes.append(n)
 var ok:=nodes.size()==expected.size() and absf(actor.health-hp)<.11
 for area in expected:
  var matched:=false
  for n in nodes:
   if n.global_position.distance_to(Vector2(area[0]))<.3 and absf(float(n.get("radius"))-float(area[1]))<.01 and int(n.get("zone_kind"))==int(area[2]):matched=true
  ok=ok and matched
 if not ok:failures+=1
 samples+=1
 print("MODIFIER_ZONE_SAMPLE ","CLIENT" if client else "HOST"," #",s," visible=",nodes.size()," expected=",expected.size()," hp=",actor.health," expectedHP=",hp," ok=",ok)
func save_frame(s:int)->void:
 var cam:=mission.get_node_or_null("Camera2D") as Camera2D
 if cam:
  cam.global_position=actor.global_position;cam.reset_smoothing()
 for i in 3:await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/zone-qa/zone-"+("before" if baseline else "after")+"-"+str(s)+".png")
 capturing=false;report(s)
func report(s:int)->void:
 net.send_client_weapon_action("qa_zones",s)
 if s==5:
  print("CLIENT_MODIFIER_ZONE_RESULT samples=",samples," failures=",failures)
  await get_tree().create_timer(.7).timeout
  get_tree().quit(0 if baseline or failures==0 else 1)
