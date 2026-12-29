extends Node
## Real authenticated ENet host and guest, actual E pickups in a seeded
## mission. Six distinct field packs over three pairs; drawing-only checks.
const PORT:=18018
const KINDS=["pack_supply","pack_medical","pack_repair","pack_survey","pack_courier","pack_screen"]
var host:=true
var nm:Node
var w:MissionWorld
var start:=0
var step:=0
var round_no:=0
var ack:=-1
var sent:=0
var phase_at:=0
var failures:=0
var ids:Array[int]=[]
var observed:Dictionary={}
var board_ids:Dictionary={}
var ages:Dictionary={}
var ready_at:=0
var legacy_skins:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args();legacy_skins="--legacy-skins" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");nm.local_player_skin="gijoe";get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):if id=="qa_pack_fit":ack=maxi(ack,int(value)))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
 print("PACK_FIT_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("PACK_FIT_LAN_RESULT host=",host," failures=",failures)
 get_tree().quit(1 if failures else 0)
func press()->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
func sync()->void:
 w._publish_mission_state(null);w._broadcast_world_snapshot()
func announce(stage:int)->void:
 w.mission_state["qa_fit_round"]=round_no;w.mission_state["qa_fit_stage"]=stage
 phase_at=Time.get_ticks_msec();sync()
func watch(p:PlayerEntity,kind:String)->void:
 var v:=p.visual_root;var slot:=p.player_index
 if v.is_fitting_backwear() and is_instance_valid(v._backwear_board) and v._backwear_id==kind:
  var board:Node2D=v._backwear_board
  if not observed.has(slot):
   check(board.legacy_fitting==legacy_skins,"expected fitting rig for slot %d"%slot)
   check(board.bag.visible and board.pack_id==kind and not p.is_fitting_backwear() if p.is_remote_controlled or p.is_network_puppet else board.bag.visible and board.pack_id==kind,"correct transient art and remote input remains unblocked slot %d %s"%[slot,kind])
   observed[slot]=true
   board_ids[slot]=board.get_instance_id()
   ages[slot]=v._backwear_age
  else:
   if board_ids[slot]!=board.get_instance_id() or v._backwear_age<float(ages[slot])-.001:
    check(false,"duplicate snapshot restarted the fitting")
   ages[slot]=v._backwear_age
func fitted(p:PlayerEntity,kind:String)->bool:
 var v:=p.visual_root
 return v._backwear_id==kind and is_instance_valid(v._backwear_board) and not v.is_fitting_backwear() and v._backwear_board.wear.visible and not v._backwear_board.bag.visible
func check_final(p:PlayerEntity,q:PlayerEntity)->void:
 check(observed.size()==2 and fitted(p,KINDS[round_no*2]) and fitted(q,KINDS[round_no*2+1]) and p.visual_root._backwear_board.get_instance_id()==board_ids.get(1,-1) and q.visual_root._backwear_board.get_instance_id()==board_ids.get(2,-1),"both fitted, same boards, no visual replay round %d"%round_no)
 var mgr:=w.field_packs
 check(mgr._owned(1)==ids[0] and mgr._owned(2)==ids[1] and not mgr.art.has(ids[0]) and not mgr.art.has(ids[1]),"one worn prop each and no duplicate on ground")
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>110000:push_error("PACK_FIT_LAN timeout host=%s round=%d step=%d"%[host,round_no,step]);get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(22,4,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0;w.field_terminals_enabled=false;ready_at=now
  for actor in w.players:
   actor.set_physics_process(false);actor.input_locked=false;actor.skin_id=("chief" if actor.player_index==1 else "deadpool") if legacy_skins else "gijoe";actor.visual_root.character_skin="auto"
  if not host:step=1;nm.send_client_weapon_action("qa_pack_fit",0)
 if not w.is_inside_tree():return
 var p:=w._get_player_by_index(1);var q:=w._get_player_by_index(2)
 if not is_instance_valid(p) or not is_instance_valid(q):return
 var mgr:=w.field_packs
 if host:
  if step>=2 and now-sent>100:sent=now;sync()
  if step==1 and ack>=(0 if round_no==0 else (round_no-1)*10+4) and now-ready_at>1000:
   for z in w.enemies():z.set_physics_process(false)
   var origin:=w.landing_pos+Vector2(140,0)
   ids=[mgr.deliver(KINDS[round_no*2],origin,{}),mgr.deliver(KINDS[round_no*2+1],origin+Vector2(80,0),{})]
   p.global_position=mgr.packs[ids[0]].pos;q.global_position=mgr.packs[ids[1]].pos
   p.velocity=Vector2.ZERO;q.velocity=Vector2.ZERO
   w.camera.global_position=(p.global_position+q.global_position)*.5;w.camera.force_update_scroll()
   observed.clear();board_ids.clear();ages.clear();announce(1);step=2
  elif step==2 and ack>=round_no*10+1:
   press();announce(2);step=3
  elif step==3:
   watch(p,KINDS[round_no*2]);watch(q,KINDS[round_no*2+1])
   if now-phase_at>5200 and observed.size()!=2:
    check(false,"both authoritative animations observed");finish();return
   if ack>=round_no*10+2 and observed.size()==2:
    if round_no==2:
     q.velocity=Vector2(110,0);p.velocity=Vector2(110,0)
    announce(3);step=4
  elif step==4:
   watch(p,KINDS[round_no*2]);watch(q,KINDS[round_no*2+1])
   if round_no==2 and now-phase_at>400 and now-phase_at<2000:
    if not q.visual_root.is_fitting_backwear() and q.visual_root._backwear_board.wear.visible:
     observed["cancel"]=true
   if now-phase_at>2750 and ack>=round_no*10+3:
    if round_no==2:check(observed.has("cancel"),"running guest replica interrupts on host")
    observed.erase("cancel");check_final(p,q)
    if round_no==2:
     announce(4);step=6;return
    mgr.drop_for(p);mgr.drop_for(q)
    mgr.packs.erase(ids[0]);mgr.packs.erase(ids[1]);mgr._sync_art()
    announce(4);step=5
  elif step==5 and ack>=round_no*10+4:
   round_no+=1;ready_at=now-1200;step=1
  elif step==6 and ack>=round_no*10+4:finish()
 else:
  var r:=int(w.mission_state.get("qa_fit_round",-1));var stage:=int(w.mission_state.get("qa_fit_stage",0))
  if r!=round_no:return
  if step==1 and stage==1 and mgr.packs.size()==2 and mgr.art.size()==2:
   ids=[];for id in mgr.packs.keys():ids.append(int(id))
   ids.sort()
   if int(mgr.packs[ids[0]].owner)!=0 or int(mgr.packs[ids[1]].owner)!=0:return
   q.global_position=mgr.packs[ids[1]].pos;p.global_position=mgr.packs[ids[0]].pos
   p.velocity=Vector2.ZERO;q.velocity=Vector2.ZERO
   w.camera.global_position=(p.global_position+q.global_position)*.5;w.camera.force_update_scroll()
   observed.clear();board_ids.clear();ages.clear()
   check(mgr.action_for(q).get("action","")=="take","guest has actual E prompt on replicated ground bag")
   press();nm.send_client_weapon_action("qa_pack_fit",round_no*10+1);step=2
  elif step==2:
   watch(p,KINDS[round_no*2]);watch(q,KINDS[round_no*2+1])
   if stage>=2 and observed.size()==2:
    nm.send_client_weapon_action("qa_pack_fit",round_no*10+2);step=3
  elif step==3:
   watch(p,KINDS[round_no*2]);watch(q,KINDS[round_no*2+1])
   if stage==3:
    if phase_at==0:phase_at=now
    if round_no==2 and now-phase_at>300 and now-phase_at<2000 and p.velocity.length()>22. and not p.visual_root.is_fitting_backwear():
     observed["cancel"]=true
    if now-phase_at>2800:
     if round_no==2:check(observed.has("cancel"),"running host replica interrupts on guest")
     observed.erase("cancel");check_final(p,q)
     nm.send_client_weapon_action("qa_pack_fit",round_no*10+3);step=4;phase_at=0
  elif step==4 and stage==4:
   if round_no==2:
    # First/late packet restoration exercised on the real authenticated
    # guest using its last host-owned wire, not a third actual peer.
    var wire:PackedFloat32Array=mgr.pack_state()
    mgr.packs.clear()
    for actor in [p,q]:
     actor.set_meta("operation_backwear","");actor.set_meta("operation_backwear_animate",false);actor.visual_root._clear_backwear_visual()
    mgr.apply_state(wire,PackedFloat32Array())
    p.visual_root._sync_visuals(.05);q.visual_root._sync_visuals(.05)
    check(fitted(p,KINDS[4]) and fitted(q,KINDS[5]),"first packet containing already worn packs shows fitted art, no historical gesture")
    nm.send_client_weapon_action("qa_pack_fit",round_no*10+4);step=5;set_process(false);await get_tree().create_timer(.6).timeout;finish()
   elif mgr.packs.is_empty():
    check(mgr._owned(1)==0 and mgr._owned(2)==0,"drop and cleanup snapshot")
    nm.send_client_weapon_action("qa_pack_fit",round_no*10+4);round_no+=1;step=1
