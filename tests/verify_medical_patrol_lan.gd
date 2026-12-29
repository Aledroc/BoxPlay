extends Node
const PORT:=18008
var host:=true
var nm:Node
var w:MissionWorld
var job:RefCounted
var start:=0
var step:=0
var ack:=-1
var sent:=0
var ready_at:=0
var failures:=0
var seed_value:=2
var subject:Node2D
var car:JeepM151
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_medical_patrol":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("MED_PATROL_LAN ", "HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("MED_PATROL_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func press(shift:bool=false,alt:bool=false)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;e.shift_pressed=shift;e.alt_pressed=alt;w._input(e)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>100000:push_error("MED_PATROL_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(seed_value,2,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.field_terminals_enabled=false;ready_at=now
  for p in w.players:p.set_physics_process(not host and p!=w._get_local_player());p.input_locked=false
  for j in w.side_jobs:
   if j.id=="side_mia":job=j;break
  if not is_instance_valid(job):check(false,"generated patrol");finish();return
  if not host:step=1;nm.send_client_weapon_action("qa_medical_patrol",0)
 if not is_instance_valid(w) or not w.is_inside_tree():return
 var m:=w.field_medical_transport
 if host:
  if step>=2 and now-sent>180:
   sent=now;w._publish_mission_state(null);w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0 and now-ready_at>1500 and w._trophy_drop_nav_available():
   for z in w.enemies():z.set_physics_process(false);z.global_position+=Vector2(700,700)
   job.tick(.5)
   if not job.ready:return
   p.global_position=job.trace;job.tick(3.1)
   subject=job.scout;p.global_position=subject.global_position;press()
   check(job.stage==2 and job.follow_owner==1,"original clue and explicit E")
   var origin:=Vector2.INF;var safe_patient:=Vector2.INF
   for base in [subject.global_position,w.landing_pos+Vector2(140,0),w.landing_pos+Vector2(240,0),w.landing_pos+Vector2(0,200)]:
    var near:=w._trophy_drop_anchor(Vector2(base))
    if not w.is_spawn_pos_walkable(near,8.):continue
    for i in 16:
     var c:=near+Vector2.from_angle(TAU*float(i)/16.)*56.
     if w.field_medical_transport.placement_valid(c):origin=c;safe_patient=near;break
    if origin.is_finite():break
   if not origin.is_finite():check(false,"vehicle site");finish();return
   p.global_position=safe_patient;subject.global_position=safe_patient
   car=w.spawn_equipment_drop("transport_evacuator",origin,{"branch_id":"b","pack_level":3}) as JeepM151
   if not is_instance_valid(car):check(false,"real delivery");finish();return
   car.set_physics_process(false);q.global_position=car.global_position+Vector2(0,12.)
   car.health=car.max_health*.5;w.squad_support_ids.append("shared_focus")
   check(is_equal_approx(car.medical_drive_factor(),.925),"B1 actual speed multiplier on damaged variant")
   w._refresh_net_registry();w.mission_state["qa_medical_phase"]=1;step=2
  elif step==2 and ack>=1 and car.driver==q:
   press(true)
   check(car.medical_request_slot==1 and car.medical_loading<0 and int(job.follow_owner)==1,"escort submits separate request to guest driver")
   w.mission_state["qa_medical_phase"]=2;step=3
  elif step==3 and ack>=2 and car.medical_loading>=0:
   var r:Dictionary=m.records[car.get_instance_id()]
   check(is_equal_approx(float(r.pending.duration),.65),"guest confirms and B3 actual paired duration")
   m.tick(.8)
   check(car.medical_patient>0 and not subject.visible and int(job.follow_owner)==1 and w.shared_focus_ready==20.,"same NPC boards guest car, shared boost")
   w.mission_state["qa_medical_phase"]=3;step=4
  elif step==4 and ack>=3:
   check(car.medical_charges==3 and car.medical_patient_hp==-1,"no invented treatment or consumed portion")
   car.global_position=job.meeting;car._sync_riders();job.tick(.1);m.tick(.1)
   check(job.stage==2 and not job.done and not subject.visible,"guest-driven arrival does not grant receipt")
   w.mission_state["qa_medical_phase"]=4;step=5
  elif step==5 and ack>=4 and car.medical_patient==0:
   check(subject.visible and not subject.has_meta("medical_transport_car") and w.mission_cargo_ground_valid(subject.global_position) and int(job.follow_owner)==1,"guest unloads same patient safely")
   w.mission_state["qa_medical_phase"]=5;step=6
  elif step==6 and ack>=5:finish()
 else:
  var stage:=int(w.mission_state.get("qa_medical_phase",0));m.tick(0.)
  var p:=w._get_player_by_index(2)
  if step==1 and stage==1:
   car=m.nearby(p)
   if not is_instance_valid(car):return
   check(car.medical_variant and car.medical_charges==3 and car.first_free_seat()==0,"replica has medical variant and finite stock")
   nm.send_client_weapon_action("jeep",0);nm.send_client_weapon_action("qa_medical_patrol",1);step=2
  elif step==2 and stage==2 and car.medical_request_slot==1 and car.driver==p:
   check(str(m.action_for(p).get("action",""))=="approve","driver gets separate E confirmation, not exit")
   nm.send_client_weapon_action("field_medical_transport",0);nm.send_client_weapon_action("qa_medical_patrol",2);step=3
  elif step==3 and stage==3 and car.medical_patient>0:
   if job.scout.visible or not job.scout.has_meta("medical_transport_car"):return
   check(car.medical_owner_slot==1 and car.medical_patient_hp==-1 and car.driver==p and job.rings().size()==1,"guest sees original scout hidden and only meeting marker")
   nm.send_client_weapon_action("field_medical_transport",1);nm.send_client_weapon_action("qa_medical_patrol",3);step=4
  elif step==4 and stage==4:
   check(car.medical_charges==3 and str(m.action_for(p).get("action",""))=="unload" and job.stage==2,"guest sees exact reserve; arrival not completed")
   nm.send_client_weapon_action("field_medical_transport",0);nm.send_client_weapon_action("qa_medical_patrol",4);step=5
  elif step==5 and stage==5 and car.medical_patient==0:
   if not job.scout.visible or job.scout.has_meta("medical_transport_car"):return
   check(car.driver==p and car.medical_charges==3,"guest unloads actual scout and remains driver")
   nm.send_client_weapon_action("qa_medical_patrol",5);step=6;set_process(false);await get_tree().create_timer(.7).timeout;finish()
