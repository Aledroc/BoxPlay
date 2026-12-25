extends Node
## Two real ENet peers, ordinary mission. Existing catalogue modifiers are
## deliberately assigned to two stations to exercise deterministic lifecycle.
const PORT:=17963
var client:=false
var baseline:=false
var net:Node
var mission:MissionWorld
var begin:=0
var step:=0
var ack:=-1
var sent:=0
var samples:=0
var failures:=0
func _ready()->void:
 client="--client" in OS.get_cmdline_user_args()
 baseline="--baseline" in OS.get_cmdline_user_args()
 net=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 net.client_weapon_action_received.connect(func(_peer,id,v):if id=="qa_mods":ack=maxi(ack,int(v)))
 begin=Time.get_ticks_msec()
 if client:assert(net.join_game("127.0.0.1",PORT)==OK)
 else:assert(net.host_game(PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>120000:push_error("modifier QA timeout client=%s step=%d ack=%d samples=%d"%[client,step,ack,samples]);get_tree().quit(1);return
 if not client and step==0 and net.get_connected_peer_count()==1 and net.players_info.size()==2:
  step=1;net.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false)
  mission.phase="station"
  assert(mission.station_modifier_states.size()>=2)
  if not client:
   for s in mission.station_modifier_states:
    s.mods=[];s.state="hidden"
   mission.station_modifier_states[0].mods=[MissionModifiers.get_by_id("rice_fog"),MissionModifiers.get_by_id("comms_intercept")]
   mission.station_modifier_states[1].mods=[MissionModifiers.get_by_id("jammer")]
  net.send_client_weapon_action("qa_mods",0) if client else null
 if not client:
  if step==1 and ack>=0:move_players(mission.station_modifier_states[0].zone);mission.tick_station_modifiers();publish(1)
  elif step==2 and ack>=1:move_players(Vector2(-3000,-3000));mission.tick_station_modifiers();publish(2)
  elif step==3 and ack>=2:move_players(mission.station_modifier_states[0].zone);mission.tick_station_modifiers();publish(3)
  elif step==4 and ack>=3:
   mission.objectives[0]._finish("QA cleared")
   move_players(mission.station_modifier_states[1].zone);mission.tick_station_modifiers();publish(4)
  elif step==5 and ack>=4:
   mission.station_modifier_states[1].mods=[MissionModifiers.get_by_id("no_air_support")]
   mission._refresh_active_modifiers();publish(5)
  elif step==6 and ack>=5:
   mission.station_modifier_states[1].state="cleared"
   mission.objectives[1].state["fog_active"]=true
   mission.set_objective_fog(true);mission._refresh_active_modifiers();publish(6)
  elif step==7 and ack>=6:
   mission.objectives[1].cleanup()
   publish(7)
  elif step==8 and ack>=7:
   print("HOST_MODIFIER_RESULT samples=",samples," failures=",failures," wire=",net.snapshot_wire_bytes)
   get_tree().quit(0 if baseline or failures==0 else 1)
 else:
  if samples==0 and now-sent>800:sent=now;net.send_client_weapon_action("qa_mods",0)
  var s:=int(mission.mission_state.get("qa_mods",0))
  if s<=samples:return
  sample(s)
  net.send_client_weapon_action("qa_mods",s)
  if s==7:
   print("CLIENT_MODIFIER_RESULT samples=",samples," failures=",failures)
   await get_tree().create_timer(.7).timeout
   get_tree().quit(0 if baseline or failures==0 else 1)
func move_players(pos:Vector2)->void:
 for p in mission.players:
  p.global_position=pos
  p.velocity=Vector2.ZERO
func publish(s:int)->void:
 sample(s)
 mission._publish_mission_state(mission.objectives[0])
 mission.mission_state["qa_mods"]=s
 step=s+1
func sample(s:int)->void:
 var a:AtmosphereLayer=mission.current_room.get_atmosphere()
 var h:MissionHud=mission._hud
 var fog_expected:=s in [1,3,6]
 var comms_expected:=s in [1,3]
 var jam_expected:=s==4
 var air_expected:=s in [4,5]
 var center:Vector2=mission.station_modifier_states[1 if s==6 else 0].zone
 var fog_ok:=a.is_fog_enabled()==fog_expected and (not fog_expected or a._fog_centers.has(center))
 var comms_ok:=h.is_comms_jammed()==comms_expected
 var jam_ok:=mission.is_stratagems_blocked()==jam_expected and mission.is_air_support_blocked()==air_expected
 h.toggle_tactical_map()
 var map_ok:=h._tactical_panel.visible==not comms_expected
 if h._tactical_panel.visible:h.toggle_tactical_map()
 var reason:=str(mission.stratagem_controller.is_stratagem_available("resupply",mission).reason)
 var expected:="ГЛУШИЛКА" if jam_expected else ("НЕТ АВИАЦИИ" if air_expected else "")
 var radio_ok:=reason==expected
 var banner_ok:=true
 if s==1:
  banner_ok=h._modifier_banner.visible and h._modifier_banner_vbox.get_child_count()==4
 if s==2:
  h._process(3.1)
 if s==3:banner_ok=not h._modifier_banner.visible
 var ok:=fog_ok and comms_ok and jam_ok and map_ok and radio_ok and banner_ok
 if not ok:failures+=1
 samples+=1
 print("MOD_SAMPLE ", "CLIENT" if client else "HOST"," #",s," fog=",a._fog_centers," comms=",h.is_comms_jammed()," jam=",mission.is_stratagems_blocked()," air=",mission.is_air_support_blocked()," map_ok=",map_ok," radio=",reason," banner_ok=",banner_ok," ok=",ok)
