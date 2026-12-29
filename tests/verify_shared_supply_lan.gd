extends Node
const PORT:=18031
var host:=true
var nm:Node
var w:MissionWorld
var step:=0
var ack:=0
var sent:=0
var ready_at:=0
var begin:=0
var failures:=0
var depot:SupplyPickup
func ck(ok:bool,msg:String)->void:
 print("SHARED_SUPPLY_LAN host=",host," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:print("SHARED_SUPPLY_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_shared_supply":ack=maxi(ack,int(value)))
 begin=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func pick()->SupplyPickup:
 for n in w.entities.get_children():
  if n is SupplyPickup and n.shared_stock>0 and not n.is_queued_for_deletion():return n
 return null
func press(share:bool=false)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true;e.alt_pressed=share;w._input(e)
func _process(_dt:float)->void:
 if step==6:return
 var now:=Time.get_ticks_msec()
 if now-begin>90000:push_error("shared supply LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.operation_loadouts={1:["shotgun","pistol","signal_decoy"],2:["shotgun","pistol","signal_decoy"]};nm.operation_ready={1:true,2:true};nm.operation_preparing=true
  nm.start_operation(777,4,nm.operation_loadouts)
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";ready_at=now
  for a in w.players:a.set_physics_process(false);a.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_shared_supply",1)
 if host:
  if step>=2 and now-sent>160:sent=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=1 and now-ready_at>1500:
   for z in w.enemies():z.set_physics_process(false)
   var at:=Vector2.INF
   for i in 16:
    var candidate:=w.landing_pos+Vector2.from_angle(TAU*i/16.)*170.
    if not w.is_spawn_pos_walkable(candidate,12.):continue
    q.global_position=candidate+Vector2(28,0);p.global_position=candidate+Vector2(58,0)
    if w.field_packs._context(q) and w.field_packs._context(p):at=candidate;break
   if not at.is_finite():ck(false,"safe shared delivery position");finish();return
   w.spawn_resupply_crate(at);depot=pick();q.global_position=depot.global_position+Vector2(28,0);p.global_position=depot.global_position+Vector2(58,0);p.medkits=0;q.medkits=0
   w.mission_state["qa_supply_phase"]=1;step=2
  elif step==2 and ack>=2 and depot.shared_stock==3:
   ck(q.medkits==q.MAX_MEDKITS and p.medkits==0 and depot.shared_claimed==2,"guest E draws only own portion")
   w.mission_state["qa_supply_phase"]=2;step=3
  elif step==3 and depot.shared_stock==2:
   ck(p.medkits==p.MAX_MEDKITS and depot.shared_claimed==3,"guest Alt+E transfers one to host without host input")
   w.mission_state["qa_supply_phase"]=3;step=4
  elif step==4 and ack>=4:finish()
 else:
  var phase:=int(w.mission_state.get("qa_supply_phase",0));var local:=w._get_local_player();var other:=w._get_player_by_index(1)
  if not is_instance_valid(local) or not is_instance_valid(other):return
  if step==1 and phase==1:
   depot=pick();if not is_instance_valid(depot) or local.medkits!=0:return
   ck(depot.shared_total==4 and depot.shared_stock==4 and depot.sprite.texture==SupplyPickup.SHARED_ART and depot.shared_reserved==3,"guest sees shared box, stock and reservation mask")
   press();nm.send_client_weapon_action("qa_shared_supply",2);step=2
  elif step==2 and phase==2 and depot.shared_stock==3 and local.medkits==local.MAX_MEDKITS:
   ck(other.medkits==0 and depot.shared_claimed==2,"confirmed individual claim on guest")
   press(true);step=3
  elif step==3 and phase==3 and depot.shared_stock==2 and other.medkits==other.MAX_MEDKITS:
   ck(depot.shared_claimed==3 and local.medkits==local.MAX_MEDKITS,"guest sees actual transfer result and remaining stock")
   nm.send_client_weapon_action("qa_shared_supply",4);step=6;await get_tree().create_timer(.6).timeout;finish()
