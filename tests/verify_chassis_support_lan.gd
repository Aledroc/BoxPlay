extends Node
## Real ENet peers. Guest brings the game repair pack; host drives.
const PORT:=18011
var host:=true
var nm:Node
var w:MissionWorld
var start:=0
var step:=0
var ack:=-1
var phase_at:=0
var failures:=0
var uid:=0
var car:FurryMech
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_chassis":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("CHASSIS_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("CHASSIS_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>90000:push_error("CHASSIS_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(22,4,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
  for p in w.players:p.set_physics_process(false);p.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_chassis",0)
 var mgr:=w.field_packs
 if host:
  if step>=2 and now-phase_at>180:
   phase_at=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0:
   for e in w.enemies():e.set_physics_process(false)
   p.global_position=w.landing_pos+Vector2(140,0);q.global_position=p.global_position+Vector2(55,0)
   car=w.spawn_equipment_drop("furry_mech",p.global_position) as FurryMech;car.set_physics_process(false);car.health=car.max_health*.2;car.enter(p);car.velocity=Vector2.ZERO
   uid=mgr.deliver("pack_repair",q.global_position,{"branch_id":"b","pack_level":3});w.squad_support_ids.assign(["crew_vehicle"])
   w.mission_state["qa_chassis_phase"]=1;step=2
  elif step==2 and ack>=1 and mgr._owned(2)==uid:
   check(int(mgr.packs[uid].charges)==3,"guest pickup reaches host")
   w.mission_state["qa_chassis_phase"]=2;step=3
  elif step==3 and mgr.repair_requests.has(2):
   mgr._update_prompt()
   check(not mgr.sessions.has(2) and is_equal_approx(car.health,car.max_health*.2) and int(mgr.packs[uid].charges)==3 and mgr.prompt.visible and mgr.prompt.text.contains("SHIFT+E"),"no service or charge spent before driver approval; actual prompt")
   # Actual local input (Shift+E) confirms instead of exiting the vehicle.
   var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;e.shift_pressed=true;w._input(e)
   var d:float=mgr.sessions.get(2,{}).get("duration",0.)
   check(is_equal_approx(d,2.2*.75*.85) and car.driver==p,"real host driver input starts joint service")
   w.mission_state["qa_chassis_phase"]=3;step=4
  elif step==4 and ack>=3:
   mgr.tick(2.);check(is_equal_approx(car.health,car.max_health*.45) and int(mgr.packs[uid].charges)==3 and mgr.packs[uid].rebated,"host applies game HP only and one-time rebate")
   w.mission_state["qa_chassis_phase"]=4;step=5
  elif step==5 and ack>=4:finish()
 else:
  var stage:=int(w.mission_state.get("qa_chassis_phase",0))
  if step==1 and stage==1 and mgr.packs.size()==1 and get_tree().get_nodes_in_group("vehicles").any(func(v):return v is FurryMech):
   uid=int(mgr.packs.keys()[0]);check(mgr.art.has(uid),"ground repair pack received")
   nm.send_client_weapon_action("field_pack",0);nm.send_client_weapon_action("qa_chassis",1);step=2
  elif step==2 and stage==2 and mgr._owned(2)==uid:
   check(str(w._get_player_by_index(2).get_meta("operation_backwear",""))=="pack_repair","guest wearable displayed")
   nm.send_client_weapon_action("field_pack",0);step=3
  elif step==3 and stage==3 and mgr.sessions.has(2):
   check(mgr.sessions[2].has("pos") and w._get_player_by_index(2).is_aiding_ally(),"host confirms and client receives active service pose")
   nm.send_client_weapon_action("qa_chassis",3);step=4
  elif step==4 and stage==4 and get_tree().get_nodes_in_group("vehicles").any(func(v):return v is FurryMech):
   var replica:FurryMech
   for v in get_tree().get_nodes_in_group("vehicles"):
    if v is FurryMech:replica=v;break
   if not is_instance_valid(replica):return
   if not is_equal_approx(replica.health,replica.max_health*.45):return
   check(int(mgr.packs[uid].charges)==3 and not mgr.sessions.has(2) and not w._get_player_by_index(2).is_aiding_ally(),"final HP and stock replicated, assistance pose cleared")
   nm.send_client_weapon_action("qa_chassis",4);step=5;await get_tree().create_timer(.6).timeout;finish()
