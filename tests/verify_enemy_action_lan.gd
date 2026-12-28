extends Node
## Real combat presentation on both ENet peers. No client gameplay methods.
const PORT:=18011
const KINDS:=["zombie","runner","devil","screamer","spitter","swamper","bomber","tank","queen"]
var host:=true
var capture:=false
var baseline:=false
var nm:Node
var mission:MissionWorld
var t0:=0
var ack:=-1
var step:=0
var actors:Array[CreatureBase]=[]
var ids:Array[int]=[]
var target:Node2D
var errors:=0
func check(ok:bool,msg:String)->void:
 print("PASS " if ok else "FAIL ",msg)
 if not ok:errors+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client");baseline=OS.get_cmdline_user_args().has("--baseline");capture=OS.get_cmdline_user_args().has("--capture")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,v):
  if id=="qa_enemy_action":ack=maxi(ack,int(v)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>75000:push_error("enemy action timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:step=1;nm.send_client_weapon_action("qa_enemy_action",0)
 if host:
  if step==1 and ack>=0:
   target=get_tree().get_first_node_in_group("players") as Node2D
   var center:=target.global_position+Vector2(-100.,-105.)
   for i in KINDS.size():
    var z:=load("res://entities/"+KINDS[i]+".tscn").instantiate() as CreatureBase;mission.entities.add_child(z)
    z.global_position=center+Vector2(float(i%3)*78.,float(i/3)*72.);z.facing_direction=Vector2.RIGHT;z.is_emerging=false;z.set_physics_process(false);actors.append(z)
   for z in actors:
    z.start_emerge("nest" if z is QueenEntity else ("water" if z is SwamperEntity else "ground"))
    z.emerge_timer=z.emerge_total*.62
   mission._refresh_net_registry(true)
   for z in actors:ids.append(int(z.get_meta("net_id")))
   mission.mission_state["qa_action_ids"]=ids;mission.mission_state["qa_action_center"]=center+Vector2(78.,72.);mission.mission_state["qa_action_phase"]=1;step=2
  elif step==2 and ack>=1:
   for z in actors:z._finish_emerge()
   var dummy:=Node2D.new();mission.entities.add_child(dummy);dummy.global_position=target.global_position
   (actors[0] as ZombieEntity).perform_attack(dummy);(actors[1] as ZombieEntity).perform_attack(dummy)
   (actors[2] as Devil)._start_attack_windup(Vector2.LEFT,false,target);(actors[2] as Devil).windup_timer=.18
   (actors[3] as ScreamerEntity).current_target=target;(actors[3] as ScreamerEntity).tick_scream(0.)
   (actors[4] as SpitterEntity).current_target=target;(actors[4] as SpitterEntity).tick_spit(0.)
   (actors[5] as SwamperEntity).set_submerged(true)
   (actors[6] as BomberEntity).start_fuse()
   (actors[7] as TankEntity).start_charge(Vector2.DOWN)
   (actors[8] as QueenEntity).begin_acid_charge(target.global_position);(actors[8] as QueenEntity).acid_charge_remaining=.15
   # Hold a single authentic action pose for an exact comparison on the
   # software-rendered peer; no gameplay logic runs during the capture.
   for z in actors:z.visual_root.set_process(false)
   check(actors[0].visual_root._attack_anim_timer>0. and actors[1].visual_root._attack_anim_timer>0. and actors[2].is_attacking and actors[3].scream_state=="screaming" and actors[4].spit_state=="windup" and actors[5].submerged and actors[6].fuse_active and actors[7].is_charging and actors[8].acid_charge_remaining>0.,"nine real host action paths entered")
   mission.mission_state["qa_action_phase"]=2;step=3
  elif step==3 and ack>=2:
   (actors[2] as Devil)._cancel_attack_windup();actors[3].scream_state="cooldown";actors[4].spit_state="cooldown";actors[5].set_submerged(false);actors[6].fuse_active=false;actors[7]._end_charge();actors[8].acid_charge_remaining=0.
   for z in actors:z.visual_root._attack_anim_timer=0.
   mission.mission_state["qa_action_phase"]=3;step=4
  elif step==4 and ack>=3:
   print("HOST_ACTION_RESULT failures=",errors);get_tree().quit(0 if errors==0 else 1)
 else:
  var phase:int=mission.mission_state.get("qa_action_phase",0);var target_ids:Array=mission.mission_state.get("qa_action_ids",[])
  if phase==1 and step==1 and target_ids.size()==KINDS.size():
   for id in target_ids:
    if not is_instance_valid(mission._net_enemies.get(id)):return
   for id in target_ids:
    if not mission._net_enemies[id].is_ground_emerging():return
   var sw:CreatureBase=mission._net_enemies[target_ids[5]]
   var queen:CreatureBase=mission._net_enemies[target_ids[8]]
   check(sw.emerge_source=="water" and queen.emerge_source=="nest" and queen.acid_charge_remaining==0. and not sw.submerged,"nine replicated births, special sources separate from combat")
   step=2
   if capture and DisplayServer.get_name()!="headless":
    var camera:=get_viewport().get_camera_2d()
    if camera:camera.global_position=mission.mission_state.qa_action_center;camera.zoom=Vector2.ONE*1.65;camera.reset_smoothing();camera.force_update_scroll()
   nm.send_client_weapon_action("qa_enemy_action",1)
  elif step==2 and phase==2:
   step=3
   for i in 4:await get_tree().process_frame
   var z:Array[CreatureBase]=[]
   for id in target_ids:z.append(mission._net_enemies[id])
   var count:=int(z[0].visual_root._attack_anim_timer>0.)+int(z[1].visual_root._attack_anim_timer>0.)+int(z[2].is_attacking)+int(z[3].scream_state=="screaming")+int(z[4].spit_state=="windup")+int(z[5].submerged)+int(z[6].fuse_active)+int(z[7].is_charging)+int(z[8].acid_charge_remaining>0.)
   var stages:=0
   for i in [2,3,4,6,7]:
    if not z[i].visual_root._body_rig._attack_stage.is_empty():stages+=1
   print("CLIENT_ACTION count=",count," actual_rig_stages=",stages)
   check(z.all(func(a):return not a.is_ground_emerging()),"all birth states clear before action")
   check(count==9 and stages==5,"nine remote action cues and five active rig poses")
   check(z.all(func(a):return not a.is_physics_processing()),"client never runs local creature AI")
   if capture and DisplayServer.get_name()!="headless":
    var camera:=get_viewport().get_camera_2d()
    if camera:camera.global_position=mission.mission_state.qa_action_center;camera.zoom=Vector2.ONE*1.65;camera.reset_smoothing();camera.force_update_scroll()
    for i in 3:await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/enemy-action-"+("before" if baseline else "after")+".png")
   nm.send_client_weapon_action("qa_enemy_action",2)
  elif step==3 and phase==3:
   step=4
   # A software GL peer can miss one LOD update between snapshots.
   # Allow a bounded presentation interval, not an instant frame promise.
   var cleared:=false
   var deadline:=Time.get_ticks_msec()+600
   while Time.get_ticks_msec()<deadline:
    await get_tree().process_frame
    cleared=true
    for id in target_ids:
     var z:CreatureBase=mission._net_enemies[id]
     if z.is_ground_emerging() or z.visual_root._attack_anim_timer>0. or not z.visual_root._body_rig._attack_stage.is_empty():cleared=false
    if cleared:break
   if not cleared:
    for id in target_ids:
     var z:CreatureBase=mission._net_enemies[id]
     print("ACTION_CLEAR ",z.monster_id," attack=",z.visual_root._attack_anim_timer," stage=",z.visual_root._body_rig._attack_stage," birth=",z.is_emerging)
   check(cleared,"action cancellation/exhaustion clears old poses")
   print("CLIENT_ACTION_RESULT failures=",errors);nm.send_client_weapon_action("qa_enemy_action",3)
   await get_tree().create_timer(.6).timeout;get_tree().quit(0 if baseline or errors==0 else 1)
