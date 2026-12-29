extends Node
const PORT:=18002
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
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_mist":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("MIST_LAN ", "HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("MIST_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func press()->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>85000:push_error("MIST_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(22,4,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.field_terminals_enabled=false;w.station_index=0;ready_at=now
  for p in w.players:p.set_physics_process(not host and p!=w._get_local_player());p.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_mist",0)
 var m:=w.field_signal_mists
 if host:
  if step>=2 and now-sent>180:
   sent=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0 and now-ready_at>1500:
   p.global_position=w.landing_pos+Vector2(140,0)
   uid=m.deliver(p.global_position,{"branch_id":"b","pack_level":3})
   if uid<=0:check(false,"real delivery");finish();return
   p.global_position=m.records[uid].pos;q.global_position=p.global_position+Vector2(34,0)
   w.squad_support_ids.append("shared_focus")
   press();check(int(m.records[uid].request)==1 and w.active_pings.size()==1,"first E requests and publishes rally location")
   # First cancels, then requests again. No stale or duplicate mark.
   press();check(int(m.records[uid].request)==0 and w.active_pings.is_empty(),"cancel retracts requested mark")
   press();m.tick(.8);w.mission_state["qa_mist_phase"]=1;step=2
  elif step==2 and ack>=1 and bool(m.records[uid].marked):
   check(w.active_pings.size()==1 and w.active_pings[0].kind=="signal" and is_equal_approx(float(w.active_pings[0].ttl),34.) and w.shared_focus_ready==20.,"guest confirms same mark, no duplicate, actual boost")
   w.mission_state["qa_mist_phase"]=2;step=3
  elif step==3 and ack>=2:
   m.tick(40.)
   check(m.records.is_empty() and not p.has_meta("operation_signal_mist") and not q.has_meta("operation_signal_mist"),"ended veil does not change player visibility")
   w.mission_state["qa_mist_phase"]=3;step=4
  elif step==4 and ack>=3:finish()
 else:
  var stage:=int(w.mission_state.get("qa_mist_phase",0));var q:=w._get_player_by_index(2)
  if step==1 and stage==1 and m.records.size()==1:
   uid=int(m.records.keys()[0]);w._update_minimap(1.)
   if str(m.action_for(q).get("action",""))!="confirm":return
   check(q.has_meta("operation_signal_mist") and m.art.has(uid) and w._hud.tactical_map.objective_data.any(func(row):return bool(row.get("signal_area",false))) and w.active_pings.size()==1,"guest sees B1 map field, request and local visibility state")
   nm.send_client_weapon_action("field_signal_mist",0);nm.send_client_weapon_action("qa_mist",1);step=2
  elif step==2 and stage==2 and bool(m.records[uid].marked):
   check(w.active_pings.size()==1 and is_equal_approx(float(w.active_pings[0].ttl),34.) and m.action_for(q).is_empty(),"guest receives confirmed finite mark")
   nm.send_client_weapon_action("qa_mist",2);step=3
  elif step==3 and stage==3 and m.records.is_empty():
   check(not q.has_meta("operation_signal_mist") and m.art.is_empty(),"guest veil cleared, mark still available independently")
   nm.send_client_weapon_action("qa_mist",3);step=4;set_process(false);await get_tree().create_timer(.7).timeout;finish()
