extends Node
## Verify host-owned digital objects, actual existing art and impact playback.
const PORT:=17994
var host:=true
var baseline:=false
var nm:Node
var mission:MissionWorld
var mine:ProximityMine
var barrel:Barrel
var step:=0
var ack:=-1
var t0:=0
var phase_at:=0
var failures:=0
var confirmed_impacts:=0
var saw_effects:Dictionary={}
var final_at:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 host=not OS.get_cmdline_user_args().has("--client")
 baseline=OS.get_cmdline_user_args().has("--baseline")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):
  if id=="qa_world_objects":ack=maxi(ack,int(value)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>55000:push_error("object LAN timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false)
  if not host:
   mission.mech_presentation_replayed.connect(func(event,_payload):
    if event=="object_impact_visual":confirmed_impacts+=1)
   step=1;nm.send_client_weapon_action("qa_world_objects",0)
 if host:
  if step==1 and ack>=0:
   mine=mission.spawn_mine(mission.landing_pos+Vector2(100,130));mine.set_physics_process(false)
   barrel=mission.spawn_barrel(mission.landing_pos+Vector2(240,130));barrel.set_physics_process(false)
   mission.mission_state["qa_world_objects"]=1;step=2
  elif step==2 and ack>=1:
   check(is_instance_valid(mine) and not mine.is_exploded and is_instance_valid(barrel) and not barrel.is_exploded,"host objects survive premature client request")
   mine.is_armed=true;mine._trigger_detonation()
   mission.mission_state["qa_world_objects"]=2;step=3
  elif step==3 and ack>=2:
   mine.explode();barrel.explode()
   mission.mission_state["qa_world_objects"]=3;step=4
  elif step==4 and ack>=3:
   print("HOST_OBJECT_RESULT failures=",failures);get_tree().quit(0 if failures==0 else 1)
 else:
  var phase:=int(mission.mission_state.get("qa_world_objects",0))
  if step==1 and phase==1:
   step=2;phase_at=now
  if step==2 and now-phase_at>500:
   mine=find_object("mine",mission.landing_pos+Vector2(100,130)) as ProximityMine
   barrel=find_object("barrel",mission.landing_pos+Vector2(240,130)) as Barrel
   if not is_instance_valid(mine) or not is_instance_valid(barrel):return
   var mine_art:=mine.mine_sprite.texture.resource_path
   var drum_art:=(barrel.get_node("VisualRoot/Sprite2D") as Sprite2D).texture.resource_path
   check(mine_art=="res://assets/missions/mine.svg" and drum_art=="res://assets/missions/drum.svg","actual mission art: "+mine_art+" / "+drum_art)
   check(not mine.is_armed,"mine mirrors host's unarmed state")
   # Exercise the actual same damage callback that local simulated game hits
   # would invoke. It must not be able to remove a client-only object.
   mine.take_damage(10.);barrel.take_damage(10.)
   check(not mine.is_exploded and not barrel.is_exploded,"client cannot perform private digital explosion")
   step=3;nm.send_client_weapon_action("qa_world_objects",1)
  elif step==3 and phase==2:
   mine=find_object("mine",mission.landing_pos+Vector2(100,130)) as ProximityMine
   check(is_instance_valid(mine) and mine.is_armed and mine.is_triggered,"host's triggered state appears on client")
   step=4;nm.send_client_weapon_action("qa_world_objects",2)
  elif step==4 and phase==3:
   if final_at==0:final_at=now
   for fx in mission.projectiles.get_children():
    if fx is ExplosionFX and fx.has_meta("network_fx_replicated"):saw_effects[fx.get_instance_id()]=true
   if now-final_at<700:return
   var removed:=not is_instance_valid(find_object("mine",mission.landing_pos+Vector2(100,130))) and not is_instance_valid(find_object("barrel",mission.landing_pos+Vector2(240,130)))
   check(removed,"both actual objects disappear from client")
   check(confirmed_impacts==2,"two actual confirmed visual events, received="+str(confirmed_impacts))
   check(saw_effects.size()==2,"two existing game art effects, no duplicate playback")
   print("CLIENT_OBJECT_RESULT failures=",failures," effects=",saw_effects.size())
   step=5;nm.send_client_weapon_action("qa_world_objects",3)
   await get_tree().create_timer(.6).timeout
   get_tree().quit(0 if baseline or failures==0 else 1)
func find_object(kind:String,pos:Vector2)->Node2D:
 for id in mission._net_objects:
  if str(mission._net_kinds.get(id,""))!=kind:continue
  var obj:Node2D=mission._net_objects[id]
  if is_instance_valid(obj) and obj.global_position.distance_to(pos)<2.:return obj
 return null
