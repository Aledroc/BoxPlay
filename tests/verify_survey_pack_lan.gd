extends Node
const Fixture=preload("res://tests/survey_fixture.gd")
const PORT:=17991
var host:=true
var nm:Node
var w:MissionWorld
var start:=0
var step:=0
var ack:=-1
var sent:=0
var ready_at:=0
var failures:=0
var uid:=0
var extra:Array=[]
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_survey":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func ck(ok:bool,msg:String)->void:
 print("SURVEY_LAN host=",host," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:print("SURVEY_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func known()->int:
 var count:=0
 for i in w.side_jobs.size():count+=int(w._side_intel_is_known(i))
 for t in w._trophies:
  if is_instance_valid(t):count+=int(t.map_discovered)
 return count
func _process(_dt:float)->void:
 if step==6:return
 var now:=Time.get_ticks_msec()
 if now-start>90000:push_error("SURVEY LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.start_operation(22,7,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0;ready_at=now
  for p in w.players:p.set_physics_process(false);p.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_survey",0)
 var m:=w.field_packs;var survey=m.survey
 if host:
  if step>=2 and now-sent>180:sent=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0 and now-ready_at>1500 and w._trophy_drop_nav_available():
   for e in w.enemies():e.set_physics_process(false)
   var pair:=Fixture.pair(w,q,p)
   if pair.is_empty():
    if now-ready_at<10000:return
    print("PAIR_DIAG points=",Fixture.points(w).size()," side=",w.side_jobs.size()," mask=",w._side_intel_mask()," trophies=",w._trophies.size()," phase=",w.phase," p=",m._eligible(p)," q=",m._eligible(q))
    ck(false,"real separate survey sectors");finish();return
   q.global_position=pair[0];p.global_position=pair[1];w._refresh_side_intel()
   uid=m.deliver("pack_survey",q.global_position,{"branch_id":"b","pack_level":3});w.mission_state["qa_survey_phase"]=1;step=2
  elif step==2 and ack>=1 and m._owned(2)==uid:
   ck(int(m.packs[uid].charges)==3,"guest pickup reaches authority")
   q.set_meta("operation_backwear_animate",false)
   if q.visual_root.is_fitting_backwear():q.visual_root._backwear_age=-1.
   w.mission_state["qa_survey_phase"]=2;step=3
  elif step==3 and survey.pending.has(2):
   var own_keys:Array=survey._candidates(q.global_position,800.).slice(0,3).map(func(r):return r.key)
   extra=survey._candidates(p.global_position,900.).filter(func(r):return r.key not in own_keys)
   ck(m.sessions.has(2) and int(m.packs[uid].charges)==3 and survey.pending_state().size()==9,"guest starts one automatic scan without hidden coordinates")
   var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
   ck(int(survey.pending[2].checker)==1,"actual host E joins from remote sector")
   w.mission_state["qa_survey_phase"]=3;step=4
  elif step==4 and ack>=3:
   m.tick(4.);w._update_minimap(1.)
   ck(int(m.packs[uid].charges)==2 and extra.any(func(r):return not survey._target_unknown(r)) and survey.pending.is_empty(),"one guest charge, extra real discovery, no pending survey")
   w.mission_state["qa_survey_known"]=known();w.mission_state["qa_survey_phase"]=4;step=5
  elif step==5 and ack>=4:finish()
 else:
  var phase:=int(w.mission_state.get("qa_survey_phase",0))
  if step==1 and phase==1 and m.packs.size()==1:
   uid=int(m.packs.keys()[0]);nm.send_client_weapon_action("field_pack",0);nm.send_client_weapon_action("qa_survey",1);step=2
  elif step==2 and phase==2 and m._owned(2)==uid:
   nm.send_client_weapon_action("field_pack",0);step=3
  elif step==3 and phase==3 and survey.pending.has(2) and m.sessions.has(2):
   ck(int(survey.pending[2].checker)==1 and not survey.pending[2].has("target_pos") and int(m.packs[uid].charges)==3,"guest sees shared scan, no hidden target leak")
   nm.send_client_weapon_action("qa_survey",3);step=4
  elif step==4 and phase==4 and survey.pending.is_empty() and int(m.packs[uid].charges)==2:
   w._update_minimap(1.)
   if known()!=int(w.mission_state.get("qa_survey_known",-1)):return
   ck(not m.sessions.has(2) and known()>0,"both maps share discovered records and stock")
   nm.send_client_weapon_action("qa_survey",4);step=6;await get_tree().create_timer(.6).timeout;finish()
