extends Node
const PORT:=18035
var host:=true
var nm:Node
var w:MissionWorld
var car:JeepM151
var id:=0
var step:=0
var ack:=0
var started:=0
var sent:=0
var ready_at:=0
var failures:=0
func ck(ok:bool,msg:String)->void:
 print("CABIN_AID_LAN host=",host," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("CABIN_AID_LAN_RESULT host=",host," failures=",failures)
 get_tree().quit(1 if failures else 0)
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,action,value):if action=="qa_cabin_aid":ack=maxi(ack,int(value)))
 started=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func press()->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true;e.alt_pressed=true
 w._input(e)
func _process(_dt:float)->void:
 if step==8:return
 var now:=Time.get_ticks_msec()
 if now-started>90000:ck(false,"timeout step "+str(step));finish();return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.operation_loadouts={1:["shotgun","pistol","signal_decoy"],2:["shotgun","pistol","signal_decoy"]};nm.operation_ready={1:true,2:true};nm.operation_preparing=true
  nm.start_operation(777,4,nm.operation_loadouts)
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";ready_at=now
  for a in w.players:a.set_physics_process(false);a.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_cabin_aid",1)
 var p:=w._get_player_by_index(1)
 var q:=w._get_player_by_index(2)
 if not is_instance_valid(p) or not is_instance_valid(q):return
 if host:
  if step>=2 and now-sent>100:sent=now;w._broadcast_world_snapshot()
  if step==1 and ack>=1 and now-ready_at>1500:
   for z in w.enemies():z.set_physics_process(false)
   var at:=w.landing_pos
   for i in 16:
    var candidate:=w.landing_pos+Vector2.from_angle(TAU*i/16.)*170.
    if w.is_spawn_pos_walkable(candidate,20.):at=candidate;break
   car=w.spawn_equipment_drop("jeep_m151",at) as JeepM151;car.set_physics_process(false)
   p.global_position=car.global_position;q.global_position=car.global_position
   ck(car.enter(p) and car.enter(q),"actual seated crew")
   p.health=p.max_health*.4;q.medkits=2
   id=car.get_instance_id();w.mission_state["qa_cabin_id"]=id;step=2
  elif step==2 and ack>=2 and w._aid_sessions.has(2):
   w._tick_ally_aid(.35)
   ck(q.is_aiding_ally() and q.medkits==2 and p.health<p.max_health and q in car.riders and p in car.riders,"guest Alt+E validated on host while both riders remain")
   w.mission_state["qa_cabin_phase"]=1;step=3
  elif step==3 and ack>=3:
   w._tick_ally_aid(2.)
   ck(q.medkits==1 and p.health==p.max_health and not q.is_aiding_ally() and q in car.riders and p in car.riders,"host applies exactly one completed game aid")
   w.mission_state["qa_cabin_phase"]=2;step=4
  elif step==4 and ack>=4:finish()
 else:
  id=int(w.mission_state.get("qa_cabin_id",0));car=w._replica_jeeps.get(id)
  var phase:=int(w.mission_state.get("qa_cabin_phase",0))
  if step==1 and is_instance_valid(car) and q in car.riders and p in car.riders and p.health<p.max_health and q.medkits==2:
   w._update_ally_aid_prompt(q)
   ck(w._aid_prompt!=null and w._aid_prompt.visible and w._aid_prompt.text.contains("ALT+E"),"guest sees actual cabin aid prompt")
   press();nm.send_client_weapon_action("qa_cabin_aid",2);step=2
  elif step==2 and phase==1 and q.is_aiding_ally():
   ck(q.medkits==2 and p.health<p.max_health and q in car.riders,"guest sees active treatment and unspent kit")
   nm.send_client_weapon_action("qa_cabin_aid",3);step=3
  elif step==3 and phase==2 and q.medkits==1 and p.health==p.max_health and not q.is_aiding_ally():
   ck(q in car.riders and p in car.riders and not q.visible and not p.visible,"guest sees confirmed treatment while still seated")
   nm.send_client_weapon_action("qa_cabin_aid",4);step=8
   await get_tree().create_timer(.6).timeout
   finish()
