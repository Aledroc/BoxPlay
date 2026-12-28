extends Node
const Fixture=preload("res://tests/survey_fixture.gd")
const PORT:=17986
var host:=true
var nm:Node
var w:MissionWorld
var start:=0
var step:=0
var ack:=-1
var phase_at:=0
var ready_at:=0
var failures:=0
var uid:=0
var target:Dictionary={}
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_survey":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("SURVEY_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("SURVEY_LAN_RESULT host=",host," failures=",failures);get_tree().quit(1 if failures else 0)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>100000:push_error("SURVEY_LAN timeout host=%s step=%d"%[host,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(22,7,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0;ready_at=now
  for p in w.players:p.set_physics_process(false);p.input_locked=false
  if not host:step=1;nm.send_client_weapon_action("qa_survey",0)
 var mgr:=w.field_packs;var survey=mgr.survey
 if host:
  if step>=2 and now-phase_at>180:
   phase_at=now;w._broadcast_world_snapshot()
  var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
  if not is_instance_valid(q):return
  if step==1 and ack>=0:
   if not w._trophy_drop_nav_available() or now-ready_at<1200:return
   for e in w.enemies():e.set_physics_process(false)
   var origin:Vector2=Fixture.origin(w,q)
   if not origin.is_finite():
    if now-ready_at<8000:return
    print("SURVEY_SETUP_DIAG jobs=",w.side_jobs.size()," mask=",w._side_intel_mask()," diff=",w.difficulty_index," actor eligible=",mgr._eligible(q)," phase=",w.phase," q lock=",q.input_locked," air=",q.airlift_active);check(false,"reachable actual hidden district");finish();return
   p.global_position=origin+Vector2(12,0);q.global_position=origin;w._refresh_side_intel()
   uid=mgr.deliver("pack_survey",origin,{"branch_id":"a","pack_level":3})
   w.mission_state["qa_survey_phase"]=1;step=2
  elif step==2 and ack>=1 and mgr._owned(2)==uid:
   check(int(mgr.packs[uid].charges)==4,"guest pickup reaches host")
   w.mission_state["qa_survey_phase"]=2;step=3
  elif step==3 and survey.pending.has(2):
   target=survey.pending[2].duplicate()
   var still_hidden:bool=not w._side_intel_is_known(int(target.index)) if target.kind=="side" else not bool(target.node.map_discovered)
   var wire:PackedFloat32Array=survey.pending_state()
   check(still_hidden and wire.size()==9 and Vector2(wire[2],wire[3]).distance_to(Vector2(target.target_pos))>300. and int(mgr.packs[uid].charges)==4,"only intermediate landmark is published, no resource spent or discovery")
   w.mission_state["qa_survey_phase"]=3;step=4
  elif step==4 and ack>=3:
   p.global_position=target.pos
   var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
   check(mgr.sessions.has(1) and int(survey.pending[2].checker)==1,"host teammate E starts confirmation of guest's record")
   w.mission_state["qa_survey_phase"]=4;step=5
  elif step==5 and ack>=4:
   mgr.tick(2.);var known:bool=w._side_intel_is_known(int(target.index)) if target.kind=="side" else bool(target.node.map_discovered)
   check(known and int(mgr.packs[uid].charges)==3 and survey.pending.is_empty() and survey.memories.has(2),"host commits one discovery and owner's recorded route")
   w.mission_state["qa_survey_phase"]=5;step=6
  elif step==6 and ack>=5:finish()
 else:
  var stage:=int(w.mission_state.get("qa_survey_phase",0))
  if step==1 and stage==1 and mgr.packs.size()==1:
   uid=int(mgr.packs.keys()[0]);check(mgr.art.has(uid),"ground SVG replica received")
   nm.send_client_weapon_action("field_pack",0);nm.send_client_weapon_action("qa_survey",1);step=2
  elif step==2 and stage==2 and mgr._owned(2)==uid:
   check(str(w._get_player_by_index(2).get_meta("operation_backwear",""))=="pack_survey","actual wearable state received")
   nm.send_client_weapon_action("field_pack",0);step=3
  elif step==3 and stage==3 and survey.pending.has(2):
   var row:Dictionary=survey.pending[2];check(not row.has("target_pos") and not row.has("index") and survey.visual.has(2),"visitor sees only intermediate landmark, not target")
   nm.send_client_weapon_action("qa_survey",3);step=4
  elif step==4 and stage==4 and mgr.sessions.has(1):
   check(mgr.sessions[1].has("survey_owner") and w._get_player_by_index(1).is_aiding_ally(),"teammate's confirmation pose synchronized")
   nm.send_client_weapon_action("qa_survey",4);step=5
  elif step==5 and stage==5 and survey.memories.has(2):
   w._update_minimap(1.)
   var memory:Dictionary=survey.memories[2]
   var course:bool=w._hud.tracked_side_index==int(memory.index) if memory.kind=="side" else not w._hud.tracked_find_id.is_empty()
   if not course:return
   check(course and int(mgr.packs[uid].charges)==3 and survey.pending.is_empty() and not mgr.sessions.has(1),"actual shared discovery and owner's persistent local cursor replicated")
   nm.send_client_weapon_action("qa_survey",5);step=6;await get_tree().create_timer(.6).timeout;finish()
