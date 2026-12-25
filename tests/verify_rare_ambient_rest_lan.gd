extends Node
## Real ENet peers, frozen fictional operation; only the authoritative
## ambient scheduling state and ordinary snapshots are exercised.
const PORT:=18250
var nm:Node
var lobby:LobbyWorld
var world:MissionWorld
var host:=true
var late:=false
var step:=0
var ack:=-1
var sent:=false
var expect:Dictionary={}
var started:=0
var done_at:=0
var checks:=0
var failures:=0
var stages:Array[bool]=[false,true,false]
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1
 print("REST_LAN ","host" if host else "client"," ",msg," ok=",ok)
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 late=OS.get_cmdline_user_args().has("--late")
 if late:stages=[true,false]
 nm=get_node("/root/NetworkManager")
 nm.register_player_profile("QA REST HOST" if host else "QA REST CLIENT","boxhead")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 nm.world_event_received.connect(func(id,payload):
  if id=="qa_rest_state":expect=payload.duplicate(true))
 started=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT+int(late))==OK)
 else:assert(nm.join_game("127.0.0.1",PORT+int(late))==OK)
 if late:
  if host:call_deferred("start_mission")
 else:call_deferred("open_lobby")
func open_lobby()->void:
 lobby=load("res://world/lobby_world.tscn").instantiate();get_tree().root.add_child(lobby);get_tree().current_scene=lobby
 lobby.current_room.set_process(false)
func start_mission()->void:
 if late:nm.start_operation(777,1,{1:["pistol"]})
 else:nm.start_operation(777,1,{1:["pistol"],2:["pistol"]})
func freeze_mission()->void:
 world.set_process(false);world._end_intro();world.phase="station"
 for n in world.entities.get_children():
  if n is CreatureBase and not n is PlayerEntity:n.set_process(false);n.set_physics_process(false)
 if host and late:
  world.spawn_director._begin_rare_rest()
  print("HOST_REST_LATE_READY")
func _process(delta:float)->void:
 if Time.get_ticks_msec()-started>90000:push_error("rest LAN timeout "+str(step));get_tree().quit(1);return
 if done_at>0:
  if Time.get_ticks_msec()>=done_at:finish()
  return
 if not late and host and is_instance_valid(lobby) and get_tree().current_scene==lobby and lobby.players.size()>=2:
  start_mission();return
 if not is_instance_valid(world):
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  freeze_mission()
 if host:
  if late:world._tick_reinforcement_flight(delta)
  if world.players.size()<2:return
  if step>=stages.size():done_at=Time.get_ticks_msec()+600;return
  if not sent:
   var d:SpawnDirector=world.spawn_director
   if stages[step] and not d.ambient_rest_active():d._begin_rare_rest()
   elif not stages[step] and d.ambient_rest_active():d._tick_pacing(d.phase_timer+.1,world,[])
   var p:=world.get_mission_state()
   ck(bool(p.get("ar",false))==stages[step],"fresh snapshot "+str(step))
   ck(d.ambient_rest_active()==stages[step],"authoritative clock "+str(step))
   nm.send_world_event("qa_rest_state",{"stage":step,"active":stages[step]});sent=true
  elif ack>=step:
   step+=1;sent=false
 else:
  if world.late_join_loading or world.mission_state.is_empty():return
  if step>=stages.size():done_at=Time.get_ticks_msec()+600;return
  if expect.is_empty() or int(expect.stage)!=step:return
  if bool(world.mission_state.get("ar",false))!=bool(expect.active):return
  ck(bool(world.mission_state.get("ar",false))==stages[step],"confirmed snapshot "+str(step))
  ck(not world.spawn_director.ambient_rest_active(),"client has no independent ambient clock")
  nm.send_client_ping(Vector2(-10000.,float(step)));step+=1;expect={}
func finish()->void:
 print("REST_LAN_RESULT host=",host," late=",late," checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
