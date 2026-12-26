extends Node
## Confirmed ordinary E and neutral NPC ownership on real ENet peers.
## Existing navigation and virtual state only; no damage or combat action.
const PORT:=18308
const SEED:=4242
var nm:Node
var w:MissionWorld
var obj:MissionObjective
var host:=true
var late:=false
var disconnect_case:=false
var first:=false
var step:=0
var checks:=0
var failures:=0
var ack:=0
var expected:Dictionary={}
var started:=0
var finish_at:=0
var last_e:=0
var sent:=false
var last_report:=0
var last_sample:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1
 print("RESCUE_OWNER_LAN ","host" if host else "client"," ",msg," ok=",ok)
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 late=OS.get_cmdline_user_args().has("--late")
 disconnect_case=OS.get_cmdline_user_args().has("--disconnect")
 nm=get_node("/root/NetworkManager")
 nm.register_player_profile("QA FOLLOW HOST" if host else "QA FOLLOW CLIENT","boxhead")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 nm.world_event_received.connect(func(id,payload):
  if id=="qa_rescue_owner":expected=payload.duplicate(true))
 started=Time.get_ticks_msec()
 var port:=PORT+int(disconnect_case)+int(late)*2
 if host:
  assert(nm.host_game(port)==OK)
  if late:first=true;call_deferred("start_late")
 else:assert(nm.join_game("127.0.0.1",port)==OK)
func start_late()->void:nm.start_operation(SEED,2,{1:["pistol"]})
func press_e()->void:
 var event:=InputEventKey.new();event.keycode=KEY_E;event.pressed=true
 w._input(event)
func freeze()->void:
 w.set_process(false);w._end_intro();w.phase="station"
 for n in w.entities.get_children():
  if n is CreatureBase and not n is PlayerEntity:n.set_process(false);n.set_physics_process(false)
 for o in w.objectives:
  if o.mode=="rescue":obj=o;break
 assert(obj!=null)
 if host and nm.client_ping_requested.is_connected(w._on_client_ping_requested):
  nm.client_ping_requested.disconnect(w._on_client_ping_requested)
 if host:
  var h:=w._get_player_by_index(1)
  h.global_position=obj.zone;w._tick_station(0.)
  h.global_position=obj.checkpoint;obj.tick(float(obj.route[0][3])+.1)
  h.global_position=obj.checkpoint;obj.tick(.1)
  h.global_position=obj.zone;obj.tick(2.1)
  assert(obj.state.prisoners.size()==2)
  h.global_position=obj.state.prisoners[0].node.global_position
  press_e();ck(int(obj.state.prisoners[0].owner)==1,"actual host E")
  w._refresh_net_registry();w._publish_mission_state(obj)
  if late:
   h.global_position=w.landing_pos
   print("RESCUE_OWNER_LATE_READY spawn=",w.late_join_spawn_position())
func ahead(from:Vector2)->Vector2:
 var nav:=w.current_room.nav_region.get_navigation_map()
 var path:=NavigationServer2D.map_get_path(nav,from,w.extract_pos,true)
 var remaining:=300.;var previous:=from
 for point in path:
  var distance:=previous.distance_to(point)
  if distance>remaining:return previous.move_toward(point,remaining)
  remaining-=distance;previous=point
 return previous
func sample_state(n:int)->void:
 w._refresh_net_registry();w._publish_mission_state(obj)
 var values:Array=[]
 for record in obj.state.prisoners:
  values.append({"variant":int(record.node.get_meta("mission_prop_variant",0)),"owner":int(record.owner),"running":bool(record.running)})
 nm.send_world_event("qa_rescue_owner",{"stage":n,"records":values})
func replica_states()->Array:
 var values:Array=[]
 for node in get_tree().get_nodes_in_group("mission_network_props"):
  if is_instance_valid(node) and node.get_meta("mission_prop_kind","")=="prisoner":
   values.append({"variant":int(node.get_meta("mission_prop_variant",0)),"owner":int(node.get_meta("rescue_owner_slot",0)),"running":bool(node.get_meta("rescue_running",false))})
 return values
func matches(values:Array,want:Array)->bool:
 if values.size()!=want.size():return false
 for e in want:
  var found:=false
  for v in values:
   if v==e:found=true;break
  if not found:return false
 return true
func _process(delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-last_report>5000 and late:
  last_report=now
  if is_instance_valid(w):
   print("RESCUE_LATE_STATUS host=",host," connected=",nm.get_connected_peer_count()," roster=",nm.players_info.size()," players=",w.players.size()," alive=",w.get_alive_players().size()," flight=",w.reinforcement_in_flight()," loading=",w.late_join_loading," phase=",w.phase," reserve=",w.reinforcements_left," pending=",nm._late_join_pending.size()," stage=",step)
  else:print("RESCUE_LATE_WAIT host=",host," connected=",nm.get_connected_peer_count()," roster=",nm.players_info.size()," scene=",get_tree().current_scene)
 if now-started>110000:push_error("rescue owner LAN timeout "+str(step));finish(true);return
 if finish_at>0:
  if now>=finish_at:finish()
  return
 if host and not first and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  first=true;nm.start_operation(SEED,2,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  freeze()
 if host:
  if late:w._tick_reinforcement_flight(delta)
  if disconnect_case and step==2:
   if nm.get_connected_peer_count()>0:return
   obj.tick(.1)
   var rec:Dictionary=obj.state.prisoners[1];var h:=w._get_player_by_index(1)
   ck(int(rec.owner)==0 and int(obj.state.prisoners[0].owner)==1,"actual departure releases only its own survivor")
   h.global_position=rec.node.global_position;press_e()
   ck(int(rec.owner)==1,"remaining operative can reclaim by E")
   finish();return
  if w.players.size()<2 or (late and (w.reinforcement_in_flight() or w.get_alive_players().size()<2)):return
  var h:=w._get_player_by_index(1);var c:=w._get_player_by_index(2)
  var a:Dictionary=obj.state.prisoners[0];var b:Dictionary=obj.state.prisoners[1]
  if step==0:
   c.global_position=b.node.global_position
   if not sent or (late and now-last_sample>1500):
    sample_state(1);sent=true;last_sample=now
   if int(b.owner)==2:
    ck(int(a.owner)==1 and int(b.owner)==2,"actual client E selects second, independent owners")
    sample_state(2);step=1;sent=false
  elif step==1 and ack>=2:
   if disconnect_case:step=2;return
   if late:finish_at=now+600;return
   var p0:Vector2=a.node.global_position;var p1:Vector2=b.node.global_position
   var goal0:=ahead(p0);var goal1:=ahead(p1)
   h.set_physics_process(false);c.set_physics_process(false)
   for i in 4:
    h.global_position=goal0;c.global_position=goal1
    h.velocity=Vector2(110.,0.);c.velocity=Vector2(190.,0.)
    h.is_sprinting=false;c.is_sprinting=true
    obj.tick(.25)
   var walk:=p0.distance_to(a.node.global_position);var run:=p1.distance_to(b.node.global_position)
   print("RESCUE_PACE actual_walk=",walk," actual_run=",run)
   ck(run>walk+8. and bool(b.running) and not bool(a.running),"confirmed different ordinary walk/run travel")
   sample_state(3);step=3
  elif step==3 and ack>=3:finish_at=now+600
 else:
  if w.late_join_loading or expected.is_empty():return
  var stage:=int(expected.stage)
  if stage==1:
   if step==0 and matches(replica_states(),expected.records):
    ck(true,"existing host-owned and unclaimed survivor state before E");step=1
   var p:=w._get_local_player()
   if is_instance_valid(p) and not w._nearest_rescue_target(p).is_empty() and now-last_e>500:
    last_e=now;press_e()
  elif stage>=2 and matches(replica_states(),expected.records):
   ck(true,"confirmed owner/pace metadata stage "+str(stage))
   expected={};nm.send_client_ping(Vector2(-10000.,float(stage)))
   if disconnect_case and stage==2:
    await get_tree().create_timer(.25).timeout
    nm.disconnect_network();finish();return
   if (late and stage==2) or stage==3:finish_at=now+600
func finish(bad:=false)->void:
 print("RESCUE_OWNER_LAN_RESULT host=",host," disconnect=",disconnect_case," late=",late," checks=",checks," failures=",failures)
 get_tree().quit(1 if failures or bad else 0)
