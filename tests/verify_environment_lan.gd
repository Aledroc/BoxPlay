extends Node
## Actual game smoke/fire zones and persistent changes to procedural foliage.
const PORT:=17995
var host:=true
var baseline:=false
var capture:=false
var nm:Node
var mission:MissionWorld
var room:Node
var step:=0
var ack:=-1
var t0:=0
var phase_at:=0
var failures:=0
var smoke:SmokeCloudEffect
var fire:EnvironmentFire
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 host=not OS.get_cmdline_user_args().has("--client")
 baseline=OS.get_cmdline_user_args().has("--baseline")
 capture=OS.get_cmdline_user_args().has("--capture")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):
  if id=="qa_environment":ack=maxi(ack,int(value)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>(100000 if capture else 60000):push_error("environment LAN timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);room=mission.current_room
  if not host:step=1;nm.send_client_weapon_action("qa_environment",0)
 if host:
  if step==1 and ack>=0:
   spawn_effect("m18_smoke",mission.landing_pos+Vector2(90,110))
   spawn_effect("m34_wp",mission.landing_pos+Vector2(230,110))
   var first:Dictionary={};var second:Dictionary={}
   for bucket in room._reaction_grid.values():
    for e in bucket:
     if not e.has("multimesh"):continue
     if first.is_empty():first=e
     elif first.pos.distance_to(e.pos)>150. and second.is_empty():second=e
    if not second.is_empty():break
   assert(not first.is_empty() and not second.is_empty())
   room.react_vegetation(room.to_global(first.pos),15.,"fire")
   room.react_vegetation(room.to_global(second.pos),15.,"poison")
   mission.mission_state["qa_fire_pos"]=first.pos;mission.mission_state["qa_poison_pos"]=second.pos
   step=2;phase_at=now
  elif step==2 and now-phase_at>150:
   for node in mission.projectiles.get_children():
    if node is SmokeCloudEffect:smoke=node
    elif node is EnvironmentFire:fire=node
   assert(is_instance_valid(smoke) and is_instance_valid(fire))
   smoke.set_process(false);fire.set_process(false)
   mission.mission_state["qa_env_count"]=damaged_count()
   mission.mission_state["qa_fire_tint"]=logical_tint(mission.mission_state.qa_fire_pos)
   mission.mission_state["qa_poison_tint"]=logical_tint(mission.mission_state.qa_poison_pos)
   mission.mission_state["qa_env_duration"]=smoke.duration
   mission.mission_state["qa_env_fire_size"]=fire.fire_size
   mission.mission_state["qa_env_phase"]=1;step=3
   print("HOST zones smoke duration=",smoke.duration," fire size=",fire.fire_size," damaged foliage=",damaged_count())
  elif step==3 and ack>=1:
   smoke.queue_free();fire.queue_free();mission.mission_state["qa_env_phase"]=2;step=4
  elif step==4 and ack>=2:
   print("HOST_ENV_RESULT wire=",nm.snapshot_wire_bytes," packed_foliage_bytes=",room.get_reaction_packet().size() if room.has_method("get_reaction_packet") else 0," failures=",failures);get_tree().quit(0 if failures==0 else 1)
 else:
  var phase:=int(mission.mission_state.get("qa_env_phase",0))
  if step==1 and phase==1:
   smoke=null;fire=null
   for node in mission._net_objects.values():
    if node is SmokeCloudEffect:smoke=node
    elif node is EnvironmentFire:fire=node
   var smoke_ok:=is_instance_valid(smoke) and is_equal_approx(smoke.duration,float(mission.mission_state.qa_env_duration)) and is_instance_valid(smoke._sprite)
   var fire_ok:=is_instance_valid(fire) and is_equal_approx(fire.fire_size,float(mission.mission_state.qa_env_fire_size)) and is_instance_valid(fire.flame) and is_instance_valid(fire.firelight)
   check(smoke_ok,"existing persistent smoke art and duration")
   check(fire_ok,"existing flame and local light")
   var count:=damaged_count()
   check(count==int(mission.mission_state.qa_env_count) and count>0,"same persistent foliage damage host/client "+str(mission.mission_state.qa_env_count)+"/"+str(count))
   var observed_fire:=sample_tint(mission.mission_state.qa_fire_pos) if capture else logical_tint(mission.mission_state.qa_fire_pos)
   var expected_fire:Color=mission.mission_state.qa_fire_tint
   check(color_near(observed_fire,expected_fire),"burned foliage tint="+str(observed_fire)+" expected="+str(expected_fire))
   var observed_poison:=sample_tint(mission.mission_state.qa_poison_pos) if capture else logical_tint(mission.mission_state.qa_poison_pos)
   var expected_poison:Color=mission.mission_state.qa_poison_tint
   check(color_near(observed_poison,expected_poison),"poisoned foliage tint="+str(observed_poison)+" expected="+str(expected_poison))
   step=2
   if capture:
    await get_tree().create_timer(.85).timeout
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/environment-lan-fixed.png")
   nm.send_client_weapon_action("qa_environment",1)
  elif step==2 and phase==2:
   step=3;phase_at=now
  elif step==3 and now-phase_at>300:
   check(not is_instance_valid(smoke) and not is_instance_valid(fire),"host removes zones on both sides")
   check(damaged_count()==int(mission.mission_state.qa_env_count),"foliage state persists after zones expire")
   print("CLIENT_ENV_RESULT failures=",failures);step=4;nm.send_client_weapon_action("qa_environment",2)
   await get_tree().create_timer(.6).timeout
   get_tree().quit(0 if baseline or failures==0 else 1)
func spawn_effect(id:String,pos:Vector2)->void:
 var grenade:=load("res://weapons/grenade_projectile.tscn").instantiate() as GrenadeProjectile
 grenade.catalog_id=id;grenade.configured_radius=float(WeaponData.get_weapon(id).get("blast_radius",64.))
 mission.projectiles.add_child(grenade);grenade.global_position=pos;grenade.explode()
func damaged_count()->int:
 var count:=0
 for bucket in room._reaction_grid.values():
  for e in bucket:
   if bool(e.get("damaged",false)):count+=1
 return count
func sample_tint(pos:Vector2)->Color:
 for bucket in room._reaction_grid.values():
  for e in bucket:
   if e.has("multimesh") and e.pos.distance_squared_to(pos)<.01:
    var mm:MultiMesh=e.multimesh
    var id:="%d:%d"%[mm.get_instance_id(),int(e.index)]
    if room._tree_draw_records.has(id):return room._tree_draw_records[id].base
    return mm.get_instance_color(int(e.index))
 return Color.WHITE

# Headless Dummy does not read GPU MultiMesh colors. Compare the host's
# exact persistent state against real GPU color readback on graphical clients.
func logical_tint(pos:Vector2)->Color:
 var packet:PackedByteArray=room.get_reaction_packet()
 if packet.is_empty():return Color.WHITE
 for bucket in room._reaction_grid.values():
  for e in bucket:
   if e.has("multimesh") and e.pos.distance_squared_to(pos)<.01:
    var id:=int(e.rid)
    var code:=(int(packet[8+(id>>2)])>>((id&3)*2))&3
    if code==2:return Color(.40,.35,.22,.85)
    if code in [1,3]:return Color(.27,.24,.18,.84)
 return Color.WHITE
func color_near(actual:Color,expected:Color)->bool:
 # MultiMesh color channels can be stored at 8-bit precision by the renderer.
 return absf(actual.r-expected.r)<=.005 and absf(actual.g-expected.g)<=.005 and absf(actual.b-expected.b)<=.005 and absf(actual.a-expected.a)<=.005
