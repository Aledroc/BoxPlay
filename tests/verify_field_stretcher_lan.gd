extends Node
const PORT:=17992
var host:=true
var nm:Node
var w:MissionWorld
var obj:MissionObjective
var start:=0
var step:=0
var ack:=-1
var sent_at:=0
var ready_at:=0
var failures:=0
var uid:=0
var seed_value:=-1
var subject:Node2D
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 for seed in range(1,81):
  if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="rescue"):seed_value=seed;break
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_cart":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("CART_LAN ", "HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("CART_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func press()->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>100000:push_error("CART_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(seed_value,2,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.field_terminals_enabled=false;ready_at=now
  for p in w.players:p.set_physics_process(false);p.input_locked=false
  for task in w.objectives:
   if task.mode=="rescue":obj=task;break
  if not is_instance_valid(obj):check(false,"generated rescue");finish();return
  w.station_index=obj.index
  if not host:step=1;nm.send_client_weapon_action("qa_cart",0)
 var m:=w.field_stretchers
 if host:
  if step>=2 and now-sent_at>180:
   sent_at=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0 and now-ready_at>1500:
   for z in w.enemies():z.set_physics_process(false);z.global_position+=Vector2(700,700)
   p.global_position=obj.zone;w._tick_station(0.)
   for i in range(5):
    if obj.stage>=obj.route.size():break
    p.global_position=obj.checkpoint;obj.tick(float(obj.route[obj.stage][3])+.1)
    for enemy in w.enemies():enemy.set_physics_process(false);enemy.global_position+=Vector2(700,700)
    if obj.stage<obj.route.size():p.global_position=obj.checkpoint;obj.tick(.1)
   p.global_position=obj.zone;obj.tick(2.1)
   if not obj.state.has("prisoners") or obj.state.prisoners.is_empty():check(false,"real release");finish();return
   subject=obj.state.prisoners[0].node
   for k in range(1,obj.state.prisoners.size()):obj.state.prisoners[k].node.global_position+=Vector2(180,180)
   p.global_position=subject.global_position;press()
   uid=m.deliver(subject.global_position,{"branch_id":"b","pack_level":3});p.global_position=subject.global_position
   press();m.tick(.8)
   check(int(m.records[uid].mode)==2 and obj.state.prisoners[0].owner==1,"host prepared actual assigned rescued character")
   q.global_position=subject.global_position+Vector2(16,0)
   w._refresh_net_registry();w.mission_state["qa_cart_phase"]=1;step=2
  elif step==2 and ack>=1 and int(m.records[uid].helper)==2:
   m.tick(.1)
   var pace:Dictionary=m.motion(subject,p)
   check(bool(pace.get("paired",false)) and m.records[uid].owner==1,"guest confirms helper on authority")
   w.mission_state["qa_cart_phase"]=2;step=3
  elif step==3 and ack>=2 and int(m.records[uid].helper)==0:
   m.tick(.1)
   check(not bool(m.motion(subject,p).get("paired",true)) and is_equal_approx(q.cargo_speed_factor(),1.),"guest releases without dropping owner")
   w.mission_state["qa_cart_phase"]=3;step=4
  elif step==4 and ack>=3:finish()
 else:
  var stage:=int(w.mission_state.get("qa_cart_phase",0));m.tick(0.)
  if step==1 and stage==1 and m.records.size()==1:
   uid=int(m.records.keys()[0])
   var found:Dictionary=m._target(m.records[uid],m._targets())
   if found.is_empty():return
   check(m.art.has(uid) and not found.node.get_node("Portrait").visible and m.art[uid].get_node("Patient").texture.resource_path.ends_with("field_stretcher_patient_body.svg") and m.art[uid].get_node("FrontRail").get_index()>m.art[uid].get_node("Patient").get_index(),"actual NPC replica replaced by loaded trolley")
   nm.send_client_weapon_action("field_stretcher",0);nm.send_client_weapon_action("qa_cart",1);step=2
  elif step==2 and stage==2 and int(m.records[uid].helper)==2:
   check(w._get_player_by_index(2).cargo_speed_factor()<1.,"guest sees its paired movement role")
   nm.send_client_weapon_action("field_stretcher",0);nm.send_client_weapon_action("qa_cart",2);step=3
  elif step==3 and stage==3 and int(m.records[uid].helper)==0:
   check(int(m.records[uid].owner)==1 and is_equal_approx(w._get_player_by_index(2).cargo_speed_factor(),1.),"guest restores own mobility and retains host escort")
   nm.send_client_weapon_action("qa_cart",3);step=4;set_process(false);await get_tree().create_timer(.7).timeout;finish()
