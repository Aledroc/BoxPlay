extends Node
## Real peers; controlled peaceful document states only; stop at archive
## handoff. No action in existing game finale.
const PORT:=18272
const SEED:=3
var host:=true
var disconnect_case:=false
var late:=false
var nm:Node
var w:MissionWorld
var obj:MissionObjective
var first:=false
var step:=-1
var ack:=-2
var expected:Dictionary={}
var received:=0
var ready_sent:=0
var start:=0
var finish_at:=0
var checks:=0
var failures:=0
var disconnect_at:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1
 print("ARCHIVE_LAN ","host" if host else "client"," ",msg," ok=",ok)
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 disconnect_case=OS.get_cmdline_user_args().has("--disconnect")
 late=OS.get_cmdline_user_args().has("--late")
 nm=get_node("/root/NetworkManager")
 nm.register_player_profile("QA ARCHIVE HOST" if host else "QA ARCHIVE CLIENT","boxhead")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 nm.world_event_received.connect(func(id,payload):
  if id=="qa_archive":expected=payload.duplicate(true);received=Time.get_ticks_msec())
 start=Time.get_ticks_msec()
 var port:=PORT+int(disconnect_case)+int(late)*2
 if host:
  assert(nm.host_game(port)==OK)
  if late:call_deferred("start_late");first=true
 else:assert(nm.join_game("127.0.0.1",port)==OK)
func start_late()->void:
 nm.start_operation(SEED,2,{1:["pistol"]})
func freeze()->void:
 w.set_process(false);w._end_intro();w.phase="station"
 for n in w.entities.get_children():
  if n is CreatureBase and not n is PlayerEntity:n.set_process(false);n.set_physics_process(false)
 for o in w.objectives:
  if o.mode=="boss":obj=o;break
 assert(obj!=null)
 if host and nm.client_ping_requested.is_connected(w._on_client_ping_requested):
  nm.client_ping_requested.disconnect(w._on_client_ping_requested)
 if host and late:
  open_archive(w.players[0])
  var points:Array=obj.state.archive_points
  w.players[0].global_position=points[2];obj.tick(float(obj.route[2][3])/6.)
  print("ARCHIVE_LATE_READY")
func open_archive(p:PlayerEntity)->void:
 p.global_position=obj.zone;w._tick_station(0.)
 p.global_position=obj.checkpoint;obj.tick(float(obj.route[0][3])+.1)
 if obj.cargo.is_empty():return
 p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
 p.global_position=obj.dropoff;obj.tick(.1)
func _process(delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>100000:push_error("archive LAN timeout");finish(true);return
 if finish_at>0:
  if now>=finish_at:finish()
  return
 if host and not first and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  first=true;nm.start_operation(SEED,2,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  freeze()
 w._update_commander_visuals()
 if host:
  if late:w._tick_reinforcement_flight(delta)
  if disconnect_case and step==1:
   if disconnect_at==0:disconnect_at=now
   if nm.get_connected_peer_count()==0 and w.players.size()==1:
    finish_disconnected();return
   if now-disconnect_at>22000:finish(true)
   return
  if w.players.size()<2:return
  if late and (w.reinforcement_in_flight() or w.get_alive_players().size()<2):return
  var end:=3 if late else 5
  if ack==step and step<end:
   step+=1;advance(step)
  elif ack==end:finish_at=now+600
 else:
  if w.late_join_loading:return
  if step==-1 and expected.is_empty() and now-ready_sent>450:
   ready_sent=now;nm.send_client_ping(Vector2(-10000.,-1.))
  if expected.is_empty() or now-received<900:return
  var records:=w._archive_role_records()
  var marks:Array=[]
  if is_instance_valid(obj.station_prop):
   var art=obj.station_prop.get_node_or_null("CommanderArchiveVisual")
   if is_instance_valid(art):marks=art.archive_marks
  var desired:Array=expected.roles
  var match_records:=records.size()==desired.size()
  for d in desired:
   var found:=false
   for r in records:
    if int(r.task)==int(d.task) and int(r.entry)==int(d.entry) and Vector2(r.pos).distance_to(Vector2(d.pos))<.26 and absf(float(r.progress)-float(d.progress))<.005:found=true;break
   match_records=match_records and found
  if not match_records and now-received<8500:return
  ck(match_records,"separate authoritative records "+str(expected.sample))
  var match_marks:=marks.size()==desired.size()
  if marks.size()==3 and desired.size()==3:
   for d in desired:match_marks=match_marks and absf(float(marks[int(d.entry)])-float(d.progress))<.005
  ck(match_marks,"correct illustrated marks "+str(expected.sample))
  step=int(expected.sample);expected={};nm.send_client_ping(Vector2(-10000.,float(step)))
  if disconnect_case and step==1:
   await get_tree().create_timer(.25).timeout
   nm.disconnect_network();finish();return
  if step==(3 if late else 5):finish_at=now+600
func advance(n:int)->void:
 var h:=w.players[0] as PlayerEntity;var c:=w.players[1] as PlayerEntity
 var far:=obj.zone+Vector2(250.,180.)
 var per:=float(obj.route[2][3])/3.
 h.global_position=far;c.global_position=far
 if late:
  var p:Array=obj.state.archive_points
  match n:
   0:ck(obj.state.archive_times==[0.,0.,per*.5],"existing partial before admission")
   1:
    h.global_position=p[0];c.global_position=p[2];obj.tick(per*.5)
    ck(obj.state.archive_times==[per*.5,0.,per],"late participant resumes existing record")
   2:
    h.global_position=p[0];c.global_position=p[1];obj.tick(per*.5)
    ck(obj.state.archive_times==[per,per*.5,per],"other records independent")
   3:
    c.global_position=p[1];obj.tick(per*.5);ck(obj.stage==3,"archive handoff only")
 else:
  match n:
   0:
    open_archive(h);ck(obj.stage==2,"ordinary documents opened")
   1:
    var p:Array=obj.state.archive_points;h.global_position=p[0];c.global_position=p[2];obj.tick(per*.5)
    ck(obj.state.archive_times==[per*.5,0.,per*.5],"two simultaneous records")
   2:
    var p:Array=obj.state.archive_points;h.global_position=p[1];c.global_position=p[1];obj.tick(per*.25)
    ck(obj.state.archive_times==[per*.5,per*.25,per*.5],"shared position not doubled")
   3:
    obj.tick(2.);ck(obj.state.archive_times==[per*.5,per*.25,per*.5],"partial state while away")
   4:
    var p:Array=obj.state.archive_points;h.global_position=p[2];c.global_position=p[0];obj.tick(per*.5)
    ck(obj.state.archive_step==2,"both independently completed")
   5:
    h.global_position=obj.state.archive_points[1];obj.tick(per*.75);ck(obj.stage==3,"archive handoff only")
 w._update_commander_visuals();w._publish_mission_state(obj)
 nm.send_world_event("qa_archive",{"sample":n,"roles":w._archive_role_records()})
func finish_disconnected()->void:
 var h:=w.players[0] as PlayerEntity
 var p:Array=obj.state.archive_points
 var per:=float(obj.route[2][3])/3.
 ck(obj.state.archive_times==[per*.5,0.,per*.5],"real disconnect preserves both partials")
 for i in [2,0,1]:
  h.global_position=p[i];obj.tick(per)
 ck(obj.stage==3 and w._archive_role_records().is_empty(),"remaining player finishes ordinary archive")
 finish()
func finish(bad:=false)->void:
 print("ARCHIVE_COOP_LAN_RESULT host=",host," disconnect=",disconnect_case," late=",late," checks=",checks," failures=",failures)
 get_tree().quit(1 if failures or bad else 0)
