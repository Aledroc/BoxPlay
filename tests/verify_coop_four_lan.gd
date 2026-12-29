extends Node
const PORT:=18005
var host:=true
var nm:Node
var w:MissionWorld
var start:=0
var step:=0
var sent:=0
var ready_at:=0
var failures:=0
var uid:=0
var slot:=0
var acks:Dictionary={}
var ending:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 var sd:=get_node("/root/SaveData");sd.progress=sd._default_progress();sd.add_xp(int(ProgressionData.get_rank_entry(12).xp_required),false)
 nm=get_node("/root/NetworkManager");nm.load_local_profile();get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(peer,id,value):
  if id=="qa_coop_four":acks[int(nm.get_peer_slot(peer))]=int(value))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("COOP_FOUR ", "HOST" if host else "GUEST%d"%slot," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("COOP_FOUR_RESULT host=",host," slot=",slot," failures=",failures);get_tree().quit(1 if failures else 0)
func everyone(value:int)->bool:
 return int(acks.get(2,-1))>=value and int(acks.get(3,-1))>=value and int(acks.get(4,-1))>=value
func survivors(value:int)->bool:return int(acks.get(3,-1))>=value and int(acks.get(4,-1))>=value
func send(value:int)->void:nm.send_client_weapon_action("qa_coop_four",value)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>125000:push_error("COOP_FOUR timeout host=%s slot=%d step=%d acks=%s"%[host,slot,step,acks]);get_tree().quit(1);return
 if not host and ending:
  if not nm.operation_result.is_empty():
   var result:Dictionary=nm.operation_result
   check(int(result.coop_actions)==2 and int(result.coop_action_counts.get("aid",0))==2 and result.xp_by_slot.has(slot),"actual authority final report received")
   set_process(false);await get_tree().create_timer(2.5).timeout;finish()
  return
 if host and step==0 and nm.get_connected_peer_count()==3 and nm.players_info.size()==4:
  step=1;slot=1
  nm.start_operation(22,4,{1:["pistol"],2:["pistol"],3:["pistol"],4:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.field_terminals_enabled=false;w.station_index=0;ready_at=now
  for p in w.players:p.set_physics_process(not host and p!=w._get_local_player());p.input_locked=false
  if not host:slot=nm.get_local_player_index();step=1;send(0)
 var m:=w.field_packs
 if host:
  if step>=2 and now-sent>180:
   sent=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2);var third:=w._get_player_by_index(3);var fourth:=w._get_player_by_index(4)
  if not is_instance_valid(third) or not is_instance_valid(fourth):return
  if step==1 and everyone(0) and now-ready_at>1500 and is_instance_valid(q):
   check(w.players.size()==4 and w.reinforcements_max==20 and nm.get_connected_peer_count()==3,"four real authenticated operatives, twenty reserves")
   var origin:=w.landing_pos+Vector2(140,0)
   p.global_position=origin+Vector2(100,0);q.global_position=origin;third.global_position=origin+Vector2(18,0);fourth.global_position=origin+Vector2(60,0)
   third.health=third.max_health*.4
   uid=m.deliver("pack_medical",q.global_position,{"branch_id":"b","pack_level":3});q.global_position=m.packs[uid].pos;third.global_position=q.global_position+Vector2(18,0)
   w.mission_state["qa_four_phase"]=1;step=2
  elif step==2 and everyone(1) and m._owned(2)==uid:
   q.set_meta("operation_backwear_animate",false)
   if q.visual_root.is_fitting_backwear():q.visual_root._backwear_age=-1.
   w.mission_state["qa_four_phase"]=2;step=3
  elif step==3 and everyone(2) and m.sessions.has(2):
   m.tick(2.)
   check(third.health==third.max_health and int(m.packs[uid].charges)==2 and w.coop_actions==1,"slot 2 heals slot 3 exactly once and stock is shared")
   w.mission_state["qa_four_phase"]=3;step=4
  elif step==4 and everyone(3):
   fourth.health=fourth.max_health*.5;fourth.global_position=q.global_position+Vector2(18,0);third.global_position=q.global_position+Vector2(70,0)
   m.tick(1.);w.mission_state["qa_four_phase"]=4;step=5
  elif step==5 and everyone(4) and m.sessions.has(2):
   check(int(m.packs[uid].charges)==2 and w.coop_actions==1,"second incomplete transaction not counted")
   w.mission_state["qa_four_phase"]=5;step=6
  elif step==6 and not is_instance_valid(q) and nm.get_connected_peer_count()==2 and survivors(5):
   check(w.players.size()==3 and m.sessions.is_empty() and int(m.packs[uid].owner)==0 and int(m.packs[uid].charges)==2 and is_equal_approx(fourth.health,fourth.max_health*.5) and w.coop_actions==1 and w.reinforcements_max==20,"actual disconnect returns exact resource, cancels request, preserves squad")
   third.global_position=m.packs[uid].pos;fourth.global_position=third.global_position+Vector2(18,0)
   w.mission_state["qa_four_phase"]=6;step=7
  elif step==7 and survivors(6) and m._owned(3)==uid:
   third.set_meta("operation_backwear_animate",false)
   if third.visual_root.is_fitting_backwear():third.visual_root._backwear_age=-1.
   w.mission_state["qa_four_phase"]=7;step=8
  elif step==8 and survivors(7) and m.sessions.has(3):
   m.tick(2.)
   check(fourth.health==fourth.max_health and int(m.packs[uid].charges)==1 and w.coop_actions==2,"survivor reuses the same pack and heals slot 4; no duplication")
   w.mission_state["qa_four_phase"]=8;step=9
  elif step==9 and survivors(8):
   var summary:=w.build_mission_summary(false,false)
   var result:=w.network_mission_result()
   check(int(summary.coop_actions)==2 and int(result.coop_actions)==2 and int(result.coop_action_counts.aid)==2,"actual host result carries two confirmed actions, no canceled one")
   w._finished=true;w.is_game_over=true
   nm.send_match_ended("QA · ОПЕРАЦИЯ",0,0,-1,0,0,result)
   step=10;set_process(false);await get_tree().create_timer(1.2).timeout;nm.disconnect_network();finish()
 else:
  var stage:=int(w.mission_state.get("qa_four_phase",0));var local:=w._get_player_by_index(slot)
  if step==1 and stage==1 and m.packs.size()==1:
   uid=int(m.packs.keys()[0]);check(w.players.size()==4 and int(m.packs[uid].charges)==3,"full squad sees same three portions")
   if slot==2:nm.send_client_weapon_action("field_pack",0)
   send(1);step=2
  elif step==2 and stage==2 and m._owned(2)==uid:
   if slot==2:nm.send_client_weapon_action("field_pack",0)
   send(2);step=3
  elif step==3 and stage==3 and int(m.packs[uid].charges)==2:
   check(is_equal_approx(w._get_player_by_index(3).health,w._get_player_by_index(3).max_health),"first treatment state replicated")
   send(3);step=4
  elif step==4 and stage==4:
   if slot==2:nm.send_client_weapon_action("field_pack",0)
   send(4);step=5
  elif step==5 and stage==5 and m.sessions.has(2):
   check(int(m.packs[uid].charges)==2,"pending request costs nothing")
   send(5);step=6
   if slot==2:
    set_process(false);await get_tree().create_timer(.35).timeout
    nm.disconnect_network();await get_tree().create_timer(.4).timeout;finish()
  elif step==6 and stage==6 and m._owned(2)==0 and m.art.has(uid):
   check(int(m.packs[uid].charges)==2 and m.sessions.is_empty(),"disconnect safely restores ground item on both guests")
   if slot==3:nm.send_client_weapon_action("field_pack",0)
   send(6);step=7
  elif step==7 and stage==7 and m._owned(3)==uid:
   if slot==3:nm.send_client_weapon_action("field_pack",0)
   send(7);step=8
  elif step==8 and stage==8 and int(m.packs[uid].charges)==1:
   check(is_equal_approx(w._get_player_by_index(4).health,w._get_player_by_index(4).max_health),"surviving guests see second treatment and exact final stock")
   send(8);ending=true;step=9
