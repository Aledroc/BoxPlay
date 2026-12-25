extends Node
## Actual ENet peers; accelerated, frozen scene clock. Only ambient visual states.
const PORT:=18008
const CAMP_PHASES:=[150.,288.,450.,588.,0.]
const MISSION_PHASES:=[450.,588.,0.,288.,300.]
var nm:Node
var lobby:LobbyWorld
var world:MissionWorld
var host:=true
var late:=false
var step:=0
var ack:=-1
var t0:=0
var expected:Dictionary={}
var room_ready:=false
var failures:=0
var checks:=0
var sent_at:=0
var finish_at:=0
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1
 print("DAY_LAN ","host" if host else "client"," ",msg," ok=",ok)
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client");late=OS.get_cmdline_user_args().has("--late")
 nm=get_node("/root/NetworkManager")
 nm.register_player_profile("QA LIGHT HOST" if host else "QA LIGHT CLIENT","boxhead")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 nm.world_event_received.connect(func(id,payload):
  if id=="qa_day_phase":expected=payload.duplicate(true))
 t0=Time.get_ticks_msec()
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
 if host:
  world._day_elapsed=450.;world.current_room.set_day_night(450.,true)
  world._publish_mission_state(world.objectives[0])
  if late:print("HOST_DAY_LATE_READY")
func send_expected(stage:int,phase_value:float,scope:String)->void:
 sent_at=Time.get_ticks_msec()
 nm.send_world_event("qa_day_phase",{"stage":stage,"phase":phase_value,"scope":scope})
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-t0>90000:push_error("day LAN timeout "+str(step));get_tree().quit(1);return
 if finish_at>0:
  if Time.get_ticks_msec()>=finish_at:finish()
  return
 if not late and step<CAMP_PHASES.size() and is_instance_valid(lobby):
  if lobby.players.size()<2:return
  var camp:=lobby.current_room as LobbyVietnamRoom
  if host and ack>=step-1 and sent_at==0:
   camp.set_lobby_day_elapsed(CAMP_PHASES[step],true);send_expected(step,CAMP_PHASES[step],"camp")
  elif host and ack>=step and sent_at>0:
   check(is_equal_approx(camp.darkness,DayNightCycle.darkness_at(CAMP_PHASES[step])),"actual camp phase "+str(CAMP_PHASES[step]))
   step+=1;sent_at=0
   if step==CAMP_PHASES.size():start_mission()
  elif not host and not expected.is_empty() and expected.scope=="camp" and int(expected.stage)==step:
   var p:=float(expected.phase)
   if absf(DayNightCycle.difference(camp.get_lobby_day_elapsed(),p))>.21:return
   check(absf(camp.darkness-DayNightCycle.darkness_at(p))<.02,"camp phase and tint "+str(p))
   nm.send_client_ping(Vector2(-10000.,float(step)));step+=1;expected={}
  return
 if not is_instance_valid(world):
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  freeze_mission();step=CAMP_PHASES.size();sent_at=0
 if host:
  if late:world._tick_reinforcement_flight(_delta)
  if world.players.size()<2:return
  var idx:=step-CAMP_PHASES.size()
  if idx>=MISSION_PHASES.size():finish_at=Time.get_ticks_msec()+400;return
  if sent_at==0:
   world._day_elapsed=MISSION_PHASES[idx];world.current_room.set_day_night(world._day_elapsed,true)
   # Do not publish HUD here: each actual snapshot must contain current phase.
   check(is_equal_approx(float(world.get_mission_state().day_elapsed),world._day_elapsed),"fresh packet phase "+str(world._day_elapsed))
   send_expected(step,world._day_elapsed,"mission")
  elif ack>=step:
   step+=1;sent_at=0
 else:
  if world.late_join_loading or world.mission_state.is_empty():return
  if expected.is_empty() or expected.scope!="mission" or int(expected.stage)!=step:return
  var p:=float(expected.phase)
  if absf(DayNightCycle.difference(float(world.mission_state.get("day_elapsed",-999.)),p))>.001:return
  if absf(DayNightCycle.difference(world._day_elapsed,p))>.21:return
  var atm:AtmosphereLayer=world.current_room.get_atmosphere()
  check(absf(atm.darkness-DayNightCycle.darkness_at(p))<.02,"received operation clock and visible tint "+str(p))
  check(atm._night_layer.color.is_equal_approx(Color.WHITE.lerp(Color(.50,.59,.80),atm.darkness)),"visible canvas tint applied immediately")
  nm.send_client_ping(Vector2(-10000.,float(step)));step+=1;expected={}
  if step==CAMP_PHASES.size()+MISSION_PHASES.size():finish_at=Time.get_ticks_msec()+800
func finish()->void:
 print("DAY_LAN_RESULT host=",host," late=",late," checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
