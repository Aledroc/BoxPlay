extends Node
const PORT:=18001
var host:=true
var nm:Node
var w:MissionWorld
var start:=0
var step:=0
var ack:=-1
var sent:=0
var ready_at:=0
var failures:=0
var uid:=0
var entered_at:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_crossing":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("CROSSING_LAN ", "HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("CROSSING_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func press()->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
func origin_for()->Vector2:
 for river in w.plan.rivers:
  var ps:PackedVector2Array=river.points
  for i in range(2,ps.size()-2,3):
   var a:=ps[i]+(ps[i+1]-ps[i-1]).normalized().orthogonal()*(RiverGenerator.width_at(river,i)*.65+25.)
   if not w.field_crossings._route_for(a).is_empty():return a
 return Vector2.INF
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>85000:push_error("CROSSING_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(777,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.field_terminals_enabled=false;w.station_index=0;ready_at=now
  for p in w.players:p.set_physics_process(not host and p!=w._get_local_player());p.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_crossing",0)
 var m:=w.field_crossings
 if host:
  if step>=2 and now-sent>180:
   sent=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0 and now-ready_at>1500:
   for z in w.enemies():z.set_physics_process(false);z.global_position+=Vector2(650,650)
   var origin:=origin_for()
   if not origin.is_finite():check(false,"generated route");finish();return
   uid=m.deliver(origin,{"branch_id":"b","pack_level":3})
   if uid<=0:check(false,"delivery");finish();return
   p.global_position=m.records[uid].a;q.global_position=m.records[uid].b
   w.squad_support_ids.append("shared_focus");press()
   w.mission_state["qa_crossing_phase"]=1;step=2
  elif step==2 and ack>=1 and m.sessions.has(2):
   check(m.sessions.has(1) and int(m.sessions[1].point)==0 and int(m.sessions[2].point)==1 and is_equal_approx(float(m.sessions[2].duration),1.05),"real B1 pair and independent banks")
   m.tick(3.)
   check(int(m.records[uid].mode)==1 and int(m.records[uid].charges)==6 and w.shared_focus_ready==20.,"authority opens single route and shared focus")
   w.mission_state["qa_crossing_phase"]=2;step=3
  elif step==3 and ack>=2:
   q.move_and_collide(Vector2(m.records[uid].center)-q.global_position);entered_at=now;step=4
  elif step==4 and now-entered_at>220:
   m.tick(.1)
   check(is_equal_approx(q.terrain_mobility_mult(),.78) and int(m.records[uid].charges)==5,"guest actual physical entry and one passage")
   w.mission_state["qa_crossing_phase"]=3;step=5
  elif step==5 and ack>=3:
   m.tick(45.)
   check(int(m.records[uid].mode)==2 and not q.has_meta("operation_crossing_speed") and is_equal_approx(q.terrain_mobility_mult(),.25),"expiry leaves guest safe in normal water")
   w.mission_state["qa_crossing_phase"]=4;step=6
  elif step==6 and ack>=4:finish()
 else:
  var stage:=int(w.mission_state.get("qa_crossing_phase",0));var q:=w._get_player_by_index(2)
  if step==1 and stage==1 and m.records.size()==1:
   uid=int(m.records.keys()[0])
   w._update_minimap(1.)
   check(m.art.has(uid) and w._hud.tactical_map.objective_data.any(func(row):return str(row.get("codename",""))=="ПЕРЕПРАВА Б"),"guest receives both physical marks")
   nm.send_client_weapon_action("field_crossing",0);nm.send_client_weapon_action("qa_crossing",1);step=2
  elif step==2 and stage==2 and int(m.records[uid].mode)==1:
   check(m.art[uid].get_node("Strip").visible and int(m.records[uid].charges)==6,"guest receives active strip")
   nm.send_client_weapon_action("qa_crossing",2);step=3
  elif step==3 and stage==3 and m.records[uid].users.has(2):
   if not q.has_meta("operation_crossing_speed"):return
   check(int(m.records[uid].charges)==5,"guest receives admitted slot and exact stock")
   nm.send_client_weapon_action("qa_crossing",3);step=4
  elif step==4 and stage==4 and int(m.records[uid].mode)==2:
   check(not q.has_meta("operation_crossing_speed") and not m.art[uid].get_node("Strip").visible,"guest sees ordinary water restored")
   nm.send_client_weapon_action("qa_crossing",4);step=5;set_process(false);await get_tree().create_timer(.7).timeout;finish()
