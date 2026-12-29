extends Node
const PORT:=17999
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
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_screen":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("SCREEN_LAN ", "HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("SCREEN_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>85000:push_error("SCREEN_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(22,4,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.field_terminals_enabled=false;w.station_index=0;ready_at=now
  for p in w.players:p.set_physics_process(not host and p!=w._get_local_player());p.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_screen",0)
 var m:=w.field_packs
 if host:
  if step>=2 and now-sent>180:
   sent=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0 and now-ready_at>1500:
   p.global_position=w.landing_pos+Vector2(140,0);q.global_position=p.global_position+Vector2(60,0)
   uid=m.deliver("pack_screen",p.global_position,{"branch_id":"b","pack_level":3});p.global_position=m.packs[uid].pos;q.global_position=p.global_position+Vector2(54,0)
   var took:bool=m.interact(p);p.set_meta("operation_backwear_animate",false)
   if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
   var on:bool=m.interact(p)
   check(took and on and m.screen.active.get(uid,0)==1 and is_equal_approx(p.cargo_speed_factor(),.93),"owner E activation and B1")
   w.mission_state["qa_screen_phase"]=1;step=2
  elif step==2 and ack>=1 and m.screen.active.get(uid,0)==2:
   check(not q.is_network_puppet and q.has_meta("operation_screen_effect"),"guest consent and authority")
   q.spawn_invulnerability_timer=0.;q.lobby_invulnerable=false;var hp:=q.health;q.take_damage(20.)
   check(is_equal_approx(hp-q.health,11.) and int(m.packs[uid].charges)==51,"guest real HP and stock")
   w.mission_state["qa_screen_phase"]=2;step=3
  elif step==3 and ack>=2 and not m.screen.active.has(uid):
   check(not q.has_meta("operation_screen_effect") and not p.has_meta("operation_screen_speed") and is_equal_approx(float(m.packs[uid].cooldown),.4),"guest leaves, B3 and no effect")
   w.mission_state["qa_screen_phase"]=3;step=4
  elif step==4 and ack>=3:finish()
 else:
  var stage:=int(w.mission_state.get("qa_screen_phase",0));var q:=w._get_player_by_index(2)
  if step==1 and stage==1 and m.packs.size()==1:
   uid=int(m.packs.keys()[0])
   if str(m.action_for(q).get("action",""))!="screen_join":return
   check(q.global_position.distance_to(w._get_player_by_index(1).global_position)>46.,"B2 visible wider acceptance")
   nm.send_client_weapon_action("field_pack",0);nm.send_client_weapon_action("qa_screen",1);step=2
  elif step==2 and stage==2 and m.screen.active.get(uid,0)==2:
   check(int(m.packs[uid].charges)==51 and m.screen.marks.has(2) and str(m.action_for(q).get("action",""))=="screen_leave","recipient and stock replicated")
   nm.send_client_weapon_action("field_pack",0);nm.send_client_weapon_action("qa_screen",2);step=3
  elif step==3 and stage==3 and m.screen.active.is_empty():
   check(not m.screen.marks[2].visible,"replica removes marker")
   nm.send_client_weapon_action("qa_screen",3);step=4;set_process(false);await get_tree().create_timer(.7).timeout;finish()
