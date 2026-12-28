extends Node
## Two real ENet peers: client asks for ownership and supplies, host decides.
const PORT:=17983
var host:=true
var nm:Node
var w:MissionWorld
var start:=0
var step:=0
var ack:=-1
var phase_at:=0
var failures:=0
var uid:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_pack":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("PACK_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("PACK_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>90000:push_error("PACK_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(22,4,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
  for p in w.players:p.set_physics_process(false);p.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_pack",0)
 if host:
  if step>=2 and now-phase_at>180:
   phase_at=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0:
   for e in w.enemies():e.set_physics_process(false)
   p.global_position=w.landing_pos+Vector2(140,0);q.global_position=p.global_position+Vector2(26,0);p.medkits=0;q.medkits=0
   uid=w.field_packs.deliver("pack_supply",q.global_position,{"branch_id":"b","pack_level":3})
   w.mission_state["qa_pack_phase"]=1;step=2
  elif step==2 and ack>=1 and w.field_packs._owned(2)==uid:
   check(int(w.field_packs.packs[uid].charges)==3,"guest E accepted by host; stock unspent")
   w.mission_state["qa_pack_phase"]=2;step=3
  elif step==3 and w.field_packs.sessions.has(2):
   w.field_packs.tick(2.);check(p.medkits>0 and int(w.field_packs.packs[uid].charges)==3 and bool(w.field_packs.packs[uid].rebated),"ally gets actual item and one-time branch rebate")
   w.mission_state["qa_pack_phase"]=3;step=4
  elif step==4 and int(w.field_packs.packs[uid].owner)==0:
   check(int(w.field_packs.packs[uid].charges)==3,"guest drop conserves remaining stock")
   w.mission_state["qa_pack_phase"]=4;step=5
  elif step==5 and ack>=4:finish()
 else:
  var stage:=int(w.mission_state.get("qa_pack_phase",0));var mgr:=w.field_packs
  if step==1 and stage==1 and mgr.packs.size()==1:
   uid=int(mgr.packs.keys()[0]);check(mgr.art.has(uid) and int(mgr.packs[uid].owner)==0,"ground SVG replica received")
   nm.send_client_weapon_action("field_pack",0);nm.send_client_weapon_action("qa_pack",1);step=2
  elif step==2 and stage==2 and mgr._owned(2)==uid:
   check(str(w._get_player_by_index(2).get_meta("operation_backwear",""))=="pack_supply" and not mgr.art.has(uid),"wearable received, ground art removed")
   nm.send_client_weapon_action("field_pack",0);step=3
  elif step==3 and stage==3:
   check(int(mgr.packs[uid].charges)==3,"confirmed one-time rebate replicated")
   nm.send_client_weapon_action("field_pack",1);step=4
  elif step==4 and stage==4 and mgr.art.has(uid):
   check(mgr._owned(2)==0 and int(mgr.packs[uid].charges)==3,"dropped SVG and stock restored on both clients")
   nm.send_client_weapon_action("qa_pack",4);step=5;await get_tree().create_timer(.6).timeout;finish()
