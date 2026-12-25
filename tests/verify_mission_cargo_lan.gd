extends Node
## Existing task cargo in two actual ENet worlds. The client's G event
## must operate its own server-confirmed carried item.
const PORT:=17967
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
var actor:PlayerEntity
var task:MissionObjective
var heavy:MissionObjective
var box:Sprite2D
var box_id:=-1
func _ready()->void:
 client="--client" in OS.get_cmdline_user_args()
 baseline="--baseline" in OS.get_cmdline_user_args()
 net=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 net.client_weapon_action_received.connect(func(_peer,id,v):if id=="qa_cargo":ack=maxi(ack,int(v)))
 begin=Time.get_ticks_msec()
 if client:assert(net.join_game("127.0.0.1",PORT)==OK)
 else:assert(net.host_game(PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>120000:push_error("cargo QA timeout client=%s step=%d ack=%d samples=%d"%[client,step,ack,samples]);get_tree().quit(1);return
 if not client and step==0 and net.get_connected_peer_count()==1 and net.players_info.size()==2:
  step=1;net.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false)
  mission.hazards.set_physics_process(false)
  actor=mission._get_player_by_index(2)
  actor.set_physics_process(false)
  if not client:
   for p in mission.players:
    p.set_physics_process(false)
    p.global_position=mission.landing_pos
   for e in mission.enemies():e.set_physics_process(false)
   for obj in mission.objectives:
    if obj.mode=="escort" and not obj.cargo.is_empty():task=obj;break
   assert(task!=null)
   box=task.cargo[0].box
   mission._refresh_net_registry()
   box_id=int(box.get_meta("net_id"))
   print("HOST cargo task=",task.mode," art=",box.texture.resource_path," id=",box_id)
 if not client:
  if step==1 and ack>=0:
   actor.global_position=box.global_position
   task._tick_cargo(.1);publish(1)
  elif step==2 and ack>=1:
   publish(2)
  elif step==3 and ack>=2:
   # Leave the item's pickup radius and return. Even after an unsuccessful
   # baseline drop, the remaining test still makes a real delivery.
   actor.global_position=box.global_position+Vector2(100,0)
   task._tick_cargo(.1)
   actor.global_position=box.global_position
   task._tick_cargo(.1);publish(3)
  elif step==4 and ack>=3:
   actor.global_position=task.dropoff
   task._tick_cargo(1.)
   publish(4)
  elif step==5 and ack>=4:
   # Exercise the existing heavy task's own builder in this live mission.
   # The seeded regular courier remains intact; this is a QA fixture only.
   heavy=MissionObjective.new()
   heavy.setup(mission,mission.objectives.size(),{"mode":"deliver"},{"count":1},mission.landing_pos)
   heavy._start_deliver()
   mission.objectives.append(heavy)
   box=heavy.cargo[0].box
   mission._refresh_net_registry()
   box_id=int(box.get_meta("net_id"))
   publish(5)
  elif step==6 and ack>=5:
   actor.global_position=box.global_position
   heavy._tick_cargo(.1);publish(6)
  elif step==7 and ack>=6:
   actor.global_position=mission.landing_pos
   actor.die();publish(7)
  elif step==8 and ack>=7:
   print("HOST_CARGO_RESULT wire=",net.snapshot_wire_bytes," failures=",failures)
   get_tree().quit(0 if baseline or failures==0 else 1)
 else:
  if samples==0 and now-sent>800:sent=now;net.send_client_weapon_action("qa_cargo",0)
  var s:=int(mission.mission_state.get("qa_cargo",0))
  if s<=samples:return
  sample(s)
  if s==1:
   var key:=InputEventKey.new();key.keycode=KEY_G;key.pressed=true
   mission._unhandled_input(key)
  net.send_client_weapon_action("qa_cargo",s)
  if s==7:
   print("CLIENT_CARGO_RESULT samples=",samples," failures=",failures)
   await get_tree().create_timer(.7).timeout
   get_tree().quit(0 if baseline or failures==0 else 1)
func publish(s:int)->void:
 var expected:=s in [1,3,6]
 var ok:=actor.carrying_cargo==expected
 if s==2:ok=ok and box.visible and task.cargo[0].carrier==null
 if s==4:ok=ok and task.cargo.is_empty()
 if s==5:ok=ok and box.visible
 if s==6:ok=ok and actor.carrying_shell and not box.visible
 if s==7:ok=ok and actor.is_dead and box.visible and box.global_position.distance_to(actor.global_position)<1.
 if not ok:failures+=1
 print("HOST_CARGO_SAMPLE #",s," carrying=",actor.carrying_cargo," remaining=",task.cargo.size()," ok=",ok)
 mission._publish_mission_state(task)
 mission.mission_state["qa_cargo"]=s
 mission.mission_state["qa_box"]=box_id
 mission.mission_state["qa_art"]="res://assets/missions/heavy_shell.svg" if s>=5 else "res://assets/missions/fuel.svg"
 mission.mission_state["qa_box_pos"]=box.global_position if is_instance_valid(box) else Vector2.ZERO
 step=s+1
func sample(s:int)->void:
 var carrying:=s in [1,3,6]
 var art:=str(mission.mission_state.qa_art)
 var actual_art:=actor.cargo_texture.resource_path if actor.cargo_texture else ""
 var prop:=mission._net_objects.get(int(mission.mission_state.qa_box),null) as Sprite2D
 var ok:=actor.carrying_cargo==carrying and absf(actor.cargo_speed_factor()-(.45 if s==6 else .72 if carrying else 1.))<.001
 if carrying:
  actor.visual_root._update_weapon_overlay(actor,Vector2.DOWN)
  var held:=actor.visual_root._weapon_sprite as Sprite2D
  ok=ok and actual_art==art and is_instance_valid(prop) and not prop.visible and held.visible and held.texture.resource_path==art
 elif s==2:ok=ok and is_instance_valid(prop) and prop.visible
 elif s==4:ok=ok and not is_instance_valid(prop)
 elif s==5:ok=ok and is_instance_valid(prop) and prop.visible and prop.texture.resource_path==art
 elif s==7:ok=ok and actor.is_dead and is_instance_valid(prop) and prop.visible and prop.global_position.distance_to(mission.mission_state.qa_box_pos)<.3
 if not ok:failures+=1
 samples+=1
 print("CLIENT_CARGO_SAMPLE #",s," carrying=",actor.carrying_cargo," art=",actual_art," factor=",actor.cargo_speed_factor()," prop=",is_instance_valid(prop)," visible=",prop.visible if prop else false," ok=",ok)
