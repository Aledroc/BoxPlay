extends Node
## Real ENet state transition on generated document-search preparation.
## No combat final or harmful action is exercised.
const PORT:=18001
var nm:Node
var world:MissionWorld
var search:MissionObjective
var prior:MissionObjective
var following:MissionObjective
var host:=true
var t0:=0
var step:=0
var ack:=0
var failures:=0
func check(ok:bool,label:String)->void:
 print("TIMEOUT_LAN ", "host" if host else "client"," ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 if not host and step==4:return
 if Time.get_ticks_msec()-t0>90000:push_error("objective timeout LAN timeout "+str(step));get_tree().quit(1);return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.start_operation(777,2,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(world):
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  world.set_process(false);world._end_intro();world.phase="station"
  for obj in world.objectives:
   if obj.mode=="search":search=obj;break
  for obj in world.objectives:
   if obj==search:continue
   if not is_instance_valid(prior):prior=obj
   elif not is_instance_valid(following):following=obj;break
  if not is_instance_valid(search) or not is_instance_valid(following):
   check(false,"actual generated fixture");finish();return
  if host:
   for node in world.entities.get_children():
    if node is CreatureBase and not node is PlayerEntity:node.set_physics_process(false);node.set_process(false)
   prior.done=true;prior.state["started"]=true
   search.state["started"]=true;search.elapsed=search.time_limit-5.
   world.station_index=search.index
   world.operation_time_remaining=.1;world._tick_operation_timer(.2)
   world._publish_mission_state(search);world.mission_state["qa_timeout_stage"]=1
  else:step=1
 if host:
  if step==1 and ack>=1:
   check(world.phase=="station" and not world.command_recall_triggered and not world._finished,"no overall recall")
   for p in world.players:p.global_position=search.checkpoint+Vector2(0.,-180.)
   search.elapsed=search.time_limit-.1
   world.station_modifier_states[search.index]["state"]="active"
   search.tick(.2)
   check(search.failed and not world._finished and prior.done and not following.failed and not following.done,"one failed, other tasks preserved")
   check(world.station_modifier_states[search.index].state=="failed" and world.earned_modifier_xp_bonus==0.,"no bonus from timed-out task")
   world._publish_mission_state(world.objectives[world.station_index]);world.mission_state["qa_timeout_stage"]=2
   world._update_minimap(.2)
   check(map_failure(),"host map marks the failed task separately")
   step=2
  elif step==2 and ack>=2:
   world._get_player_by_index(1).global_position=following.zone
   world._tick_station(0.)
   check(following.state.get("started",false) and not world._finished,"next existing task actually starts")
   world._publish_mission_state(following);world.mission_state["qa_timeout_stage"]=3;step=3
  elif step==3 and ack>=3:finish()
 else:
  var stage:=int(world.mission_state.get("qa_timeout_stage",0))
  if step==1 and stage==1:
   check(world.phase=="station" and world.operation_time_remaining==0. and world._hud.timer_label.visible and world._hud.timer_label.text=="00:05","client current local clock, no global recall")
   nm.send_client_ping(Vector2(-10000.,1.));step=2
  elif step==2 and stage==2:
   world._update_minimap(.2)
   check(search.failed and not world._finished and prior.done and not following.done and not following.failed,"client keeps prior and upcoming task")
   check(world._hud.station_rows[search.index].last_state=="failed" and world._hud.station_rows[search.index].last_status=="Время вышло" and not world._hud.timer_label.visible,"failed row and no stale timer synchronized")
   check(map_failure(),"client map marks failed task, not active")
   nm.send_client_ping(Vector2(-10000.,2.));step=3
  elif step==3 and stage==3:
   check(following.state.get("started",false) and search.failed and prior.done and world.phase=="station" and not world._finished,"client follows next actual task")
   nm.send_client_ping(Vector2(-10000.,3.));step=4
   await get_tree().create_timer(.6).timeout
   finish()
func map_failure()->bool:
 if not is_instance_valid(world._hud.tactical_map):return false
 var rows:Array=world._hud.tactical_map.objective_data
 if search.index>=rows.size():return false
 return bool(rows[search.index].get("failed",false)) and not bool(rows[search.index].get("active",true))
func finish()->void:
 print("TIMEOUT_LAN_RESULT host=",host," failures=",failures)
 get_tree().quit(1 if failures else 0)
