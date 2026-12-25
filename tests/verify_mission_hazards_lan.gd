extends Node
## Existing abstract game hazards: real host and client operation, private
## predicted client movement must never consume the host's world objects.
const PORT:=17965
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
var base_pit_count:=0
var base_line_count:=0
var effect_count:=0
var layout_repairs:=0
var actor:PlayerEntity
var hz:MissionHazards
func _ready()->void:
 client="--client" in OS.get_cmdline_user_args()
 baseline="--baseline" in OS.get_cmdline_user_args()
 net=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 net.client_weapon_action_received.connect(func(_peer,id,v):if id=="qa_hazards":ack=maxi(ack,int(v)))
 begin=Time.get_ticks_msec()
 if client:assert(net.join_game("127.0.0.1",PORT)==OK)
 else:assert(net.host_game(PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>120000:push_error("hazard QA timeout client=%s step=%d ack=%d samples=%d"%[client,step,ack,samples]);get_tree().quit(1);return
 if not client and step==0 and net.get_connected_peer_count()==1 and net.players_info.size()==2:
  step=1;net.start_operation(777,2,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false)
  hz=mission.hazards
  mission.mech_presentation_replayed.connect(func(kind,_payload):if kind=="object_impact_visual":effect_count+=1)
  net.world_event_received.connect(func(kind,_payload):if kind=="hazard_layout":layout_repairs+=1)
  hz.set_physics_process(false)
  base_pit_count=hz.punji_traps.size();base_line_count=hz.tripwires.size()
  assert(base_pit_count>0 and base_line_count>0)
  actor=mission._get_player_by_index(2)
  actor.set_physics_process(false)
  actor.spawn_invulnerability_timer=0.
  var layout:=PackedVector2Array()
  for p in hz.punji_traps:layout.append(p.pos)
  for t in hz.tripwires:layout.append(t.mid)
  print("HAZARD_LAYOUT ", "CLIENT" if client else "HOST"," pits=",base_pit_count," lines=",base_line_count," hash=",hash(layout))
  if not client:
   for p in mission.players:
    p.set_physics_process(false)
    p.global_position=mission.landing_pos
   for e in mission.enemies():e.set_physics_process(false);e.global_position=mission.landing_pos+Vector2(0,20)
 if not client:
  if step==1 and ack>=0:publish(1)
  elif step==2 and ack>=1:
   actor.global_position=hz.punji_traps[0].pos
   hz.step_hazards(.1);publish(2)
   print("HOST actual pit used=",hz.punji_traps[0].triggered," HP=",actor.health)
  elif step==3 and ack>=2:
   actor.global_position=mission.landing_pos
   mission.station_modifier_states[0].mods=[MissionModifiers.get_by_id("mined_village")]
   mission.reveal_station_modifiers(0,false)
   publish(3)
  elif step==4 and ack>=3:
   actor.global_position=hz.tripwires[base_line_count].mid
   hz.step_hazards(.1);publish(4)
   print("HOST actual line used=",hz.tripwires[base_line_count].triggered," HP=",actor.health)
  elif step==5 and ack>=4:
   actor.stun_timer=0.
   publish(5)
  elif step==6 and ack>=5:
   print("HOST_HAZARD_RESULT wire=",net.snapshot_wire_bytes)
   get_tree().quit(0)
 else:
  if samples==0 and now-sent>800:sent=now;net.send_client_weapon_action("qa_hazards",0)
  var s:=int(mission.mission_state.get("qa_hazards",0))
  if s<=samples:return
  if s==5 and (not hz._layout_confirmed or hz._base_layout_hash!=int(mission.mission_state.qa_hazard_hash)):return
  sample(s)
  if s==4:
   # Simulate one mismatched procedural layout; recover from the actual
   # server through the same reliable request path as a real mismatch.
   hz.punji_traps[0].pos+=Vector2(12.,0.)
   hz._base_layout_hash=hash(hz.base_layout())
   hz._layout_confirmed=false
  net.send_client_weapon_action("qa_hazards",s)
  if s==5:
   print("CLIENT_HAZARD_RESULT samples=",samples," failures=",failures)
   await get_tree().create_timer(.7).timeout
   get_tree().quit(0 if baseline or failures==0 else 1)
func publish(s:int)->void:
 mission._publish_mission_state(mission.objectives[0])
 mission.mission_state["qa_hazards"]=s
 mission.mission_state["qa_hazard_hp"]=actor.health
 mission.mission_state["qa_hazard_counts"]=[hz.punji_traps.size(),hz.tripwires.size()]
 mission.mission_state["qa_hazard_hash"]=hz._base_layout_hash
 mission.mission_state["qa_hazard_first"]=hz.punji_traps[0].pos
 step=s+1
func sample(s:int)->void:
 var ok:=true
 var counts:Array=mission.mission_state.qa_hazard_counts
 var expected_hp:=float(mission.mission_state.qa_hazard_hp)
 if s==1:
  var hp:=actor.health
  actor.global_position=hz.punji_traps[0].pos
  hz.step_hazards(.1)
  ok=not hz.punji_traps[0].triggered and is_equal_approx(hp,actor.health) and not actor.is_stunned()
 elif s==2:
  ok=hz.punji_traps[0].triggered and hz.punji_traps[0].revealed and absf(actor.health-expected_hp)<.11 and actor.is_stunned()
 elif s==3:
  ok=hz.punji_traps.size()==int(counts[0]) and hz.tripwires.size()==int(counts[1])
 elif s==4:
  ok=hz.tripwires.size()>base_line_count and hz.tripwires[base_line_count].triggered and not hz.tripwires[base_line_count].node.visible and absf(actor.health-expected_hp)<.11 and effect_count==1
 elif s==5:
  ok=layout_repairs==1 and hz.punji_traps[0].pos.is_equal_approx(mission.mission_state.qa_hazard_first) and hz.punji_traps[0].triggered and hz.tripwires[base_line_count].triggered and effect_count==1 and not actor.is_stunned()
 if not ok:failures+=1
 samples+=1
 print("HAZARD_SAMPLE #",s," counts=",hz.punji_traps.size(),"/",hz.tripwires.size()," expected=",counts," pit=",hz.punji_traps[0].triggered," HP=",actor.health," expectedHP=",expected_hp," stunned=",actor.is_stunned()," effects=",effect_count," repairs=",layout_repairs," ok=",ok)
