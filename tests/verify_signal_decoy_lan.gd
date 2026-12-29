extends Node
const PORT:=18026
var host:=true
var nm:Node
var w:MissionWorld
var start:=0
var stage:=0
var ack:=-1
var sent:=0
var ready_at:=0
var failures:=0
var count:=0
var beeps:=0
func ck(ok:bool,msg:String)->void:
 print("ECHO_LAN host=",host," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("ECHO_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_echo":ack=maxi(ack,int(value)))
 get_node("/root/SoundManager").sound_played.connect(func(id:String,_pos:Vector2):if id=="Field.Echo.Beep.wav":beeps+=1)
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(dt:float)->void:
 if stage==5:return
 var now:=Time.get_ticks_msec()
 if now-start>90000:push_error("ECHO LAN timeout "+str(stage));get_tree().quit(1);return
 if host and stage==0 and nm.players_info.size()==2:
  stage=1;nm.operation_loadouts={1:["shotgun","pistol","signal_decoy"],2:["shotgun","pistol","signal_decoy"]};nm.operation_ready={1:true,2:true};nm.operation_preparing=true
  nm.start_operation(777,4,nm.operation_loadouts)
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";ready_at=now
  for p in w.players:
   p.set_physics_process(false);p.input_locked=false
   p.configure_operation_slots(["shotgun","pistol","signal_decoy"])
  if host:
   for z in w.enemies():z.set_physics_process(false)
  else:stage=1;nm.send_client_weapon_action("qa_echo",0)
 var p:=w._get_player_by_index(2)
 if not is_instance_valid(p):return
 var m:=w.field_devices
 m.tick(minf(dt,.1))
 if host:
  if now-sent>160:sent=now;w._broadcast_world_snapshot()
  if stage==1 and ack>=0 and now-ready_at>1400:
   count=p.operation_grenade.ammo;w.mission_state["qa_echo_phase"]=1;stage=2
  elif stage==2 and p.operation_selection_seq>=2 and not m.devices.is_empty():
   ck(p.operation_grenade.ammo==count-1 and m.devices.size()==1,"guest selection and confirmed use: one charge, one marker")
   stage=3
  elif stage==3 and ack>=2:
   ck(beeps>0,"authority audible signal")
   m.tick(14.);w.mission_state["qa_echo_phase"]=3;stage=4
  elif stage==4 and ack>=3:finish()
 else:
  if stage==1 and int(w.mission_state.get("qa_echo_phase",0))==1:
   count=p.operation_grenade.ammo;w._request_grenade_selection(p,true);stage=2
  elif stage==2 and p.operation_selection_seq>=1 and not p.operation_selection_pending:
   w._confirm_grenade_selection(p);stage=3
  elif stage==3 and m.devices.size()==1 and m.devices.values()[0].active and beeps>0:
   ck(p.operation_grenade.ammo==count-1 and m.art.size()==1,"guest gets same count, active art and sound")
   nm.send_client_weapon_action("qa_echo",2);stage=4
  elif stage==4 and int(w.mission_state.get("qa_echo_phase",0))==3 and m.devices.is_empty():
   ck(m.art.is_empty(),"expiry removes replicated marker")
   nm.send_client_weapon_action("qa_echo",3);stage=5;await get_tree().create_timer(.6).timeout;finish()
