extends Node
const PORT:=18010
var host:=true
var nm:Node
var w:MissionWorld
var obj:MissionObjective
var start:=0
var step:=0
var ack:=-1
var sent_at:=0
var ready_at:=0
var last_diag:=0
var failures:=0
var uid:=0
var seed_value:=5
var first:Dictionary={}
var job:RefCounted
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_courier_diary":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("COURIER_DIARY_LAN ", "HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("COURIER_DIARY_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>100000:push_error("COURIER_DIARY_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(seed_value,2,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.field_terminals_enabled=false;ready_at=now
  for p in w.players:p.set_physics_process(not host and p!=w._get_local_player());p.input_locked=false
  for task in w.objectives:
   if task.mode=="search":obj=task;break
  if not is_instance_valid(obj):check(false,"generated search");finish();return
  for j in w.side_jobs:
   if j.id=="side_sam":job=j;break
  if not is_instance_valid(job):check(false,"generated diary");finish();return
  w.station_index=obj.index
  if not host:step=1;nm.send_client_weapon_action("qa_courier_diary",0)
 if not is_instance_valid(w) or not w.is_inside_tree():return
 var m:=w.field_packs;var c:RefCounted=m.courier
 if host:
  if step>=2 and now-sent_at>180:
   sent_at=now;w._publish_mission_state(null);w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0 and now-ready_at>1500 and w._trophy_drop_nav_available():
   job.tick(.5)
   if not job.ready:return
   for z in w.enemies():z.set_physics_process(false);z.global_position+=Vector2(700,700)
   p.global_position=obj.zone;w._tick_station(0.)
   for i in 6:
    if obj.stage>=obj.route.size():break
    p.global_position=obj.checkpoint;obj.tick(float(obj.route[obj.stage][3])+.1)
    for enemy in w.enemies():enemy.set_physics_process(false);enemy.global_position+=Vector2(700,700)
    if obj.stage<obj.route.size():p.global_position=obj.checkpoint;obj.tick(.1)
   if obj.cargo.size()<2 or obj.stage<obj.route.size():check(false,"real search cargo stage");finish();return
   first=obj.cargo[0]
   w.field_terminals_enabled=true
   p.global_position=job.zone;check(w._request_archive_action(p),"explicit weather post");job.tick(4.1)
   if job.stage!=1:check(false,"real revealed diary");finish();return
   var origin:Vector2=first.box.global_position+Vector2(62,0)
   for i in 12:
    var candidate:Vector2=first.box.global_position+Vector2.from_angle(TAU*i/12.)*62.
    if w.is_spawn_pos_walkable(candidate,12.):origin=candidate;break
   uid=m.deliver("pack_courier",origin,{"branch_id":"b","pack_level":3});q.global_position=m.packs[uid].pos;p.global_position=w.landing_pos
   w.mission_state["qa_courier_diary_phase"]=1;step=2
  elif step==2 and ack>=1 and m._owned(2)==uid:
   q.set_meta("operation_backwear_animate",false)
   if q.visual_root.is_fitting_backwear():q.visual_root._backwear_age=-1.
   q.global_position=first.box.global_position;obj.tick(.1)
   q.global_position=job.book_pos;job.tick(.1)
   if first.carrier!=q or not q.carrying_cargo or not job.book.visible:check(false,"actual hand pickup and journal discovery");finish();return
   w._refresh_net_registry();w.mission_state["qa_courier_diary_phase"]=2;step=3
  elif step==3 and ack>=2 and int(m.packs[uid].charges)==0:
   check(first.carrier==q and job.carrier==q and job.courier_id==uid and not job.book.visible,"actual authority secondary cargo")
   p.global_position=q.global_position+Vector2(15,0);w.mission_state["qa_courier_diary_phase"]=3;step=4
  elif step==4 and ack>=3 and m.sessions.has(2):
   var duration:float=m.sessions[2].duration
   check(is_equal_approx(duration,.9),"branch applied to guest authenticated pack")
   m.tick(1.0)
   check(first.carrier==q and job.carrier==p and job.courier_id==0 and p.carrying_cargo and p.cargo_texture==job.DIARY and q.carrying_cargo and int(m.packs[uid].charges)==1,"transfer of same quest record, both ordinary hands intact")
   w.mission_state["qa_courier_diary_phase"]=4;step=5
  elif step==5 and ack>=4:
   p.global_position=job.receiver_pos;q.global_position=obj.dropoff;obj.tick(.1);m.tick(.1)
   check(w._request_archive_action(p),"original archive receipt");job.tick(2.1)
   check(int(obj.state.delivered)==1 and job.done and not p.carrying_cargo and not q.carrying_cargo and w._side_bonus()==job.bonus_xp,"two actual independent deliveries, no duplicate")
   w.mission_state["qa_courier_diary_phase"]=5;step=6
  elif step==6 and ack>=5:finish()
 else:
  var stage:=int(w.mission_state.get("qa_courier_diary_phase",0));var q:=w._get_player_by_index(2)
  if step==1 and stage==1 and m.packs.size()==1:
   w.field_terminals_enabled=true
   uid=int(m.packs.keys()[0]);nm.send_client_weapon_action("field_pack",0);nm.send_client_weapon_action("qa_courier_diary",1);step=2
  elif step==2 and stage==2 and m._owned(2)==uid and q.carrying_cargo:
   var a:Dictionary=m.action_for(q)
   if str(a.get("action",""))!="courier_load" or not str(a.caption).contains("ЖУРНАЛ"):return
   check(q.get_meta("operation_backwear","")=="pack_courier" and job.book.visible and job.stage==1,"guest sees real discovered second document and pack")
   nm.send_client_weapon_action("field_pack",0);nm.send_client_weapon_action("qa_courier_diary",2);step=3
  elif step==3 and stage==3 and int(m.packs[uid].charges)==0:
   var a:Dictionary=m.action_for(q)
   if str(a.get("action",""))!="courier_transfer":
    if now-last_diag>3000:
     last_diag=now;var partner:=w._get_player_by_index(1);print("COURIER_DIARY_LAN_TRANSFER_DIAG ",a," distance=",q.global_position.distance_to(partner.global_position)," free=",c._free_recipient(partner,q)," local=",q.global_position," remote=",partner.global_position," puppet=",partner._puppet_target_pos," context=",c._context(q))
    return
   check(q.carrying_cargo and q.has_meta("operation_courier_loaded") and job.courier_id==-1 and not job.book.visible,"guest sees actual additional slot and hand")
   nm.send_client_weapon_action("field_pack",0);nm.send_client_weapon_action("qa_courier_diary",3);step=4
  elif step==4 and stage==4 and int(m.packs[uid].charges)==1 and w._get_player_by_index(1).carrying_cargo:
   check(q.carrying_cargo and not q.has_meta("operation_courier_loaded") and job.carrier_slot==1 and job.courier_id==0,"guest sees transfer without losing own primary")
   nm.send_client_weapon_action("qa_courier_diary",4);step=5
  elif step==5 and stage==5 and not q.carrying_cargo and not w._get_player_by_index(1).carrying_cargo:
   check(int(m.packs[uid].charges)==1 and job.done and job.book.visible,"both ordinary cargo states clear, original journal remains at desk")
   nm.send_client_weapon_action("qa_courier_diary",5);step=6;set_process(false);await get_tree().create_timer(.7).timeout;finish()
