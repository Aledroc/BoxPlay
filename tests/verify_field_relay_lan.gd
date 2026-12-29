extends Node
const PORT:=17996
var host:=true
var nm:Node
var w:MissionWorld
var start:=0
var step:=0
var ack:=-1
var sent_at:=0
var ready_at:=0
var failures:=0
var uid:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_relay":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("RELAY_LAN ", "HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("RELAY_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func press()->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>100000:push_error("RELAY_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(22,7,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0;ready_at=now
  for p in w.players:p.set_physics_process(false);p.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_relay",0)
 var m:=w.field_relays
 if host:
  if step>=2 and now-sent_at>180:
   sent_at=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0 and now-ready_at>1500 and w._trophy_drop_nav_available():
   for z in w.enemies():z.set_physics_process(false);z.global_position+=Vector2(700,700)
   var base:=w._trophy_drop_anchor(w.landing_pos);var origin:=Vector2.INF
   for radius in [120.,260.,330.,480.,600.]:
    for i in 12:
     var candidate:Vector2=base+Vector2.from_angle(TAU*i/12.)*float(radius)
     if not w.is_spawn_pos_walkable(candidate,12.) or not w.rescue_point_walkable(candidate):continue
     p.global_position=candidate
     if w.field_packs._context(p) and not m._route_for(candidate).is_empty():origin=candidate;break
    if origin.is_finite():break
   if not origin.is_finite():
    if now-ready_at<10000:return
    print("RELAY_LAN_SETUP ",base," context=",w.field_packs._context(p)," phase=",w.phase," locked=",p.input_locked," airlift=",p.airlift_active," nav=",w._trophy_drop_nav_available()," candidate=",p.global_position," route=",m._route_for(p.global_position));check(false,"reachable actual LAN relay route");finish();return
   uid=m.deliver(origin,{"branch_id":"b","pack_level":3});p.global_position=m.records[uid].pos
   w.squad_support_ids.append("shared_focus");press()
   if not m.records[uid].active:print("RELAY_LAN_DIAG ",m.action_for(p)," route=",m._route_for(m.records[uid].pos));check(false,"real session activation");finish();return
   p.global_position=m.records[uid].points[0];q.global_position=m.records[uid].points[1]
   press()
   w.mission_state["qa_relay_phase"]=1;step=2
  elif step==2 and ack>=1 and m.sessions.has(2):
   check(m.sessions.has(1) and int(m.sessions[1].point)==0 and int(m.sessions[2].point)==1,"actual independent confirmations")
   w.mission_state["qa_relay_phase"]=2;step=3
  elif step==3 and ack>=2:
   m.tick(2.2)
   check(not m.records[uid].active and int(m.records[uid].charges)==1 and w.shared_focus_ready==20. and w.active_pings.size()==2,"single authority completion and shared focus")
   w.mission_state["qa_relay_phase"]=3;step=4
  elif step==4 and ack>=3:finish()
 else:
  var stage:=int(w.mission_state.get("qa_relay_phase",0));m.tick(0.)
  if step==1 and stage==1 and m.records.size()==1:
   uid=int(m.records.keys()[0]);w._update_minimap(1.)
   check(m.posts.size()==2 and w._hud.tactical_map.objective_data.any(func(row):return str(row.get("codename",""))=="СВЕРКА Б"),"guest receives both physical posts and map annotations")
   nm.send_client_weapon_action("field_relay",0);nm.send_client_weapon_action("qa_relay",1);step=2
  elif step==2 and stage==2 and m.sessions.has(2):
   check(m.sessions.has(1) and w._get_player_by_index(2).is_aiding_ally(),"guest sees both confirmation poses")
   nm.send_client_weapon_action("qa_relay",2);step=3
  elif step==3 and stage==3 and not m.records[uid].active and w.active_pings.size()==2:
   check(int(m.records[uid].charges)==1 and m.sessions.is_empty() and m.posts.is_empty() and w.active_pings.all(func(pg):return pg.kind=="ground"),"guest receives confirmed ground-only route and exact stock")
   nm.send_client_weapon_action("qa_relay",3);step=4;set_process(false);await get_tree().create_timer(.7).timeout;finish()
