extends Node
## A real host/guest visual event and vehicle snapshot, without weapons/AI.
const PORT:=18034
var host:=true
var nm:Node
var w:MissionWorld
var car:JeepM151
var id:=0
var step:=0
var ack:=0
var start:=0
var sent:=0
var ready_at:=0
var failures:=0
var saw_jump:=false
var saw_hit:=false
func ck(ok:bool,msg:String)->void:
 print("EJECT_LAN host=",host," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("EJECT_LAN_RESULT host=",host," failures=",failures)
 get_tree().quit(1 if failures else 0)
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,action,value):if action=="qa_eject":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_dt:float)->void:
 if step==8:return
 var now:=Time.get_ticks_msec()
 if now-start>85000:ck(false,"timeout step "+str(step));finish();return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.operation_loadouts={1:["shotgun","pistol","signal_decoy"],2:["shotgun","pistol","signal_decoy"]};nm.operation_ready={1:true,2:true};nm.operation_preparing=true
  nm.start_operation(777,4,nm.operation_loadouts)
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";ready_at=now
  for a in w.players:a.set_physics_process(false);a.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_eject",1)
 var p:=w._get_player_by_index(1)
 var q:=w._get_player_by_index(2)
 if not is_instance_valid(p) or not is_instance_valid(q):return
 if host:
  if step>=2 and now-sent>90:sent=now;w._broadcast_world_snapshot()
  if step==1 and ack>=1 and now-ready_at>1500:
   for z in w.enemies():z.set_physics_process(false)
   var at:=w.landing_pos
   for i in 16:
    var candidate:=w.landing_pos+Vector2.from_angle(TAU*i/16.)*170.
    if w.is_spawn_pos_walkable(candidate,20.):at=candidate;break
   car=w.spawn_equipment_drop("jeep_m151",at) as JeepM151
   car.set_physics_process(false)
   p.global_position=car.global_position;q.global_position=car.global_position
   p.grant_spawn_invulnerability(10.);q.grant_spawn_invulnerability(10.)
   ck(car.enter(p) and car.enter(q),"both actual seats claimed")
   id=car.get_instance_id();w.mission_state["qa_eject_id"]=id;step=2
  elif step==2 and ack>=2:
   var z:=w.spawn_zombie(car.to_global(Vector2(0,42)),"normal",false)
   z.set_physics_process(false);z._find_nearest_target()
   z._check_melee_attack()
   var hp:=car.health;var ph:=p.health;var qh:=q.health
   z._physics_process(.10);z._physics_process(.10)
   ck(z.current_target==car and car.health<hp and p.health==ph and q.health==qh,"host infected strikes hull, not seated teammates")
   z.queue_free();step=5;w._broadcast_world_snapshot()
  elif step==5 and ack>=3:
   car.die()
   ck(car.ejection_pending() and p.jeep_eject_active and q.jeep_eject_active,"host releases both before destruction")
   step=3;w._broadcast_world_snapshot()
  elif step==3 and ack>=4 and not is_instance_valid(car):
   ck(not p.jeep_eject_active and not q.jeep_eject_active and p.visible and q.visible and not p.input_locked and not q.input_locked,"host crew restored after animation")
   step=4;w.mission_state["qa_eject_done"]=true
  elif step==4 and ack>=5:finish()
 else:
  id=int(w.mission_state.get("qa_eject_id",0))
  car=w._replica_jeeps.get(id)
  if step==1 and is_instance_valid(car) and q in car.riders and p in car.riders:
   ck(not p.visible and not q.visible,"guest sees both passengers seated")
   nm.send_client_weapon_action("qa_eject",2);step=2
  elif step==2 and is_instance_valid(car) and car.health<car.max_health-.01:
   saw_hit=true
   ck(not q.visible and not p.visible,"guest sees confirmed hull HP loss while crew stays seated")
   nm.send_client_weapon_action("qa_eject",3);step=5
  elif step==5 and q.jeep_eject_active and p.jeep_eject_active:
   saw_jump=true
   ck(is_instance_valid(car) and car.ejection_pending() and p.visible and q.visible,"confirmed event shows both jumping while hull remains")
   nm.send_client_weapon_action("qa_eject",4);step=3
  elif step==3 and w.mission_state.get("qa_eject_done",false):
   ck(saw_hit and saw_jump and not is_instance_valid(car) and p.visible and q.visible and not p.jeep_eject_active and not q.jeep_eject_active and not q.input_locked,"replica returns control and destroys hull after leap")
   nm.send_client_weapon_action("qa_eject",5);step=8
   await get_tree().create_timer(.6).timeout
   finish()
