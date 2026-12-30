extends Node
const PORT:=18049
var host:=true
var nm:Node
var w:MissionWorld
var obj:SovietPowerObjective
var step:=0
var start:=0
var sent:=false
func pick_seed()->int:
 for i in range(1,80):
  var value:=SovietFaction.mark_seed(i,true)
  var summary:=MissionGenerator.generate_summary(value,8)
  for row in summary.stations:
   if row.objective.mode=="sov_power":return value
 return -1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-start>70000:push_error("POWER LAN timeout step "+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(pick_seed(),8,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.phase="station"
  for task in w.objectives:
   if task is SovietPowerObjective:obj=task
   elif host:task.done=true
  if not host:step=1
  if not is_instance_valid(obj):push_error("missing power objective");get_tree().quit(1);return
 if host and step==1 and w.players.size()==2:
  w._end_intro()
  for p in w.players:p.set_physics_process(false)
  var p:=w._get_player_by_index(1)
  p.global_position=obj.zone;w._tick_station(0.)
  p.global_position=obj.points[0]
  # Authoritative host begins the first puzzle's result; solo fixture
  # verifies the actual restore UI, guest solves the second actual panel.
  if not obj.confirm_field_terminal("sov_power_a"):return
  w._get_player_by_index(2).global_position=obj.points[1]
  w.mission_state["qa_power_pos"]=obj.points[1]
  w.mission_state["qa_power_stage"]=1
  step=2
 elif host and step==2 and obj.started[1]:
  if obj.timers[0]<=0. or obj.timers[1]<=0.:push_error("timers not parallel");get_tree().quit(1);return
  var a:=w._get_player_by_index(1);var b:=w._get_player_by_index(2)
  a.global_position=obj.zone;b.global_position=obj.zone
  obj.tick(12.)
  if not obj.ready[0] or not obj.ready[1] or obj.received[0] or obj.received[1]:push_error("premature receipts");get_tree().quit(1);return
  a.global_position=obj.points[0];b.global_position=obj.points[1];obj.tick(.1)
  if obj.received!=[true,true]:push_error("parallel physical receipts");get_tree().quit(1);return
  b.global_position=obj.zone
  w.mission_state["qa_power_pos"]=obj.zone
  w.mission_state["qa_power_stage"]=2
  step=3
 elif host and step==3 and obj.done:
  print("SOV_POWER_LAN_HOST_PASS");w.mission_state["qa_power_stage"]=3;step=4
  await get_tree().create_timer(1.).timeout;get_tree().quit()
 elif not host and step==1 and int(w.mission_state.get("qa_power_stage",0))==1:
  var actor:=w._get_local_player()
  if not is_instance_valid(actor):return
  actor.set_physics_process(false);actor.finish_airlift();actor.input_locked=false;actor.global_position=w.mission_state.qa_power_pos
  var offer:=w._available_field_terminal_offer(obj)
  if str(offer.get("key",""))!="sov_power_b":return
  if not w._open_field_terminal(actor):return
  var panel:Control=w._field_terminal
  for i in 2:
   panel._timing_position=(float(panel.puzzle.target[i])+1.)/5.;panel.command("confirm")
  step=2
 elif not host and step==2 and int(w.mission_state.get("qa_power_stage",0))==2:
  var actor:=w._get_local_player();actor.global_position=w.mission_state.qa_power_pos;actor.input_locked=false
  var offer:=w._available_field_terminal_offer(obj)
  if str(offer.get("key",""))!="sov_power_receipt" or offer.get("target",[])!=[0,1]:return
  if not w._open_field_terminal(actor):return
  var panel:Control=w._field_terminal;panel.command("confirm")
  step=3
 elif not host and step==3 and int(w.mission_state.get("qa_power_stage",0))==3:
  print("SOV_POWER_LAN_CLIENT_PASS");get_tree().quit()
