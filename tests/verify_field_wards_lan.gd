extends Node
const PORT:=17988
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
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_ward":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("WARD_LAN ", "HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("WARD_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>100000:push_error("WARD_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(22,7,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0;ready_at=now
  for p in w.players:p.set_physics_process(false);p.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_ward",0)
 var m:=w.field_devices
 if host:
  if step>=2 and now-sent_at>180:
   sent_at=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0 and now-ready_at>1500:
   for z in w.enemies():z.set_physics_process(false)
   var origin:=p.global_position+Vector2(130,0)
   for i in 12:
    var candidate:=p.global_position+Vector2.from_angle(TAU*i/12.)*130.
    if w.is_spawn_pos_walkable(candidate,16.):origin=candidate;break
   uid=m.deliver("field_stasis",origin,{"branch_id":"b","pack_level":3});origin=m.devices[uid].pos
   p.global_position=origin+Vector2(15,0);q.global_position=origin
   w.mission_state["qa_ward_phase"]=1;step=2
  elif step==2 and ack>=1 and int(m.devices[uid].operator)==2:
   var confirmed:bool=m.interact(p);m.tick(.2)
   check(confirmed and m.devices[uid].active and m.art[uid].get_node("WardGround").active and int(m.devices[uid].reserve)==16,"guest starts, host confirms and adds four contacts")
   var z:=w.spawn_zombie(Vector2(m.devices[uid].pos)+Vector2(24,0),"normal",false);z.set_physics_process(false);var hp:=z.health;m.tick(.6)
   check(z.has_status(DamageSystem.STATUS_SLOW) and z.health<hp and int(m.devices[uid].reserve)==15,"one authoritative virtual contact effect")
   w.mission_state["qa_ward_phase"]=2;step=3
  elif step==3 and ack>=2:
   var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e);m.tick(8.)
   check(not m.devices[uid].active and int(m.devices[uid].reserve)==15,"host turns guest ward off without spending")
   w.mission_state["qa_ward_phase"]=3;step=4
  elif step==4 and ack>=3:finish()
 else:
  var stage:=int(w.mission_state.get("qa_ward_phase",0))
  if step==1 and stage==1 and m.devices.size()==1:
   uid=int(m.devices.keys()[0]);check(m.art.has(uid),"real ground prop received")
   nm.send_client_weapon_action("field_device",0);nm.send_client_weapon_action("qa_ward",1);step=2
  elif step==2 and stage==2 and m.devices[uid].active:
   if int(m.devices[uid].reserve)!=15:return
   check(m.art[uid].get_node("WardGround").active and m.art[uid].get_node("WardGround").charges==15,"guest sees active field and authoritative count")
   nm.send_client_weapon_action("qa_ward",2);step=3
  elif step==3 and stage==3 and not m.devices[uid].active:
   check(not m.art[uid].get_node("WardGround").active and int(m.devices[uid].reserve)==15,"guest sees host shutdown and same stock")
   nm.send_client_weapon_action("qa_ward",3);step=4;await get_tree().create_timer(.7).timeout;finish()
