extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var w:MissionWorld
var checks:=0
var failures:=0
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:failures+=1;push_error("DELTA_RUNTIME_FAIL "+label)
 else:print("DELTA_RUNTIME_PASS "+label)
func _ready()->void:run.call_deferred()
func setup()->void:
 get_node("/root/SoundManager").sound_active=false
 w=WORLD.instantiate() as MissionWorld
 w.mission_seed=FactionRegistry.mark_seed(777,VietnamFaction.ID);w.difficulty_index=7
 get_tree().root.add_child(w);get_tree().current_scene=w
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 for e in w.enemies():e.queue_free()
 for p in w.players:
  p.set_physics_process(false);p.spawn_invulnerability_timer=0.;p.lobby_invulnerable=false
 await get_tree().process_frame
func run()->void:
 var args:=OS.get_cmdline_user_args()
 var scenario:=int(args[args.size()-1]) if not args.is_empty() else 1
 await setup()
 ck(w.is_vietnam_operation() and w.plan.faction==VietnamFaction.ID,"actual third front mission")
 var p:=w._get_local_player()
 var center:=p.global_position+Vector2(300.,0.)
 if scenario==1:
  var group:Array=w.spawn_director.pick_encounter_squad(7,"jungle",false,14)
  ck(not group.is_empty() and group.size()<=4 and group.all(func(id):return VietnamFaction.is_unit(id)),"actual faction director encounter")
  ck(w.spawn_director._get_max_alive(w)<30,"bounded actor pressure")
  for i in VietnamFaction.IDS.size():
   var z:=w.spawn_vietnam(center+Vector2(i*45.,0.),VietnamFaction.IDS[i])
   ck(is_instance_valid(z) and z.is_in_group("vietnam_units") and z.supports_limb_damage(),"actual unit and body "+VietnamFaction.IDS[i])
   if not is_instance_valid(z):continue
   z.set_physics_process(false)
   var rig=z.visual_root._body_rig
   ck(rig._zones.size()==12 and rig._parts.size()>=12,"twelve aligned body areas")
   for k in 8:
    z.facing_direction=Vector2.from_angle(k*TAU/8.)
    z.visual_root._last_direction=z.facing_direction;z.visual_root.refresh_human_pose()
    ck(rig.get_part("head").visible and rig.get_part("foot_left").visible and rig.get_part("foot_right").visible,"all parts visible in game direction")
   z.max_health=400.;z.health=400.
   var arm:Sprite2D=rig.get_part("forearm_left")
   z.take_localized_damage(15.,p,Vector2.ZERO,"arm_left",arm.global_position,Vector2.RIGHT,"bullet",true,"forearm_left")
   ck(int(z.trauma_state.get("forearm_left@cells",0))!=0,"persistent visible wound")
   z.apply_status(DamageSystem.STATUS_BURN,4.)
   z._update_statuses(.5)
   ck(z.is_burning() and int(z.trauma_state.get("burn",0))>0,"burn state applied to actual unit")
   z.apply_limb_mask(16,true,Vector2.RIGHT,z.global_position)
   ck(z.has_lost_limb("leg_right") and not rig.get_part("foot_right").visible and z.is_crawling(),"limb visibility and crawl state")
 elif scenario==2:
  var room=w.current_room
  var anchor:=Vector2.INF
  for record in room._tree_draw_records.values():
   var xf:Transform2D=record.xf
   var candidate:Vector2=room.delta_game_anchor(room.to_global(xf.origin))
   if candidate.is_finite():anchor=candidate;break
  ck(anchor.is_finite(),"real generated tree anchor")
  if anchor.is_finite():
   p.global_position=anchor+Vector2(13.,0.)
   var weaver:=w.spawn_vietnam(anchor,"vn_weaver")
   weaver.set_physics_process(false);weaver.current_target=p;weaver.target_clock=1.;weaver.action_clock=0.
   weaver._physics_process(.02)
   ck(weaver.event_kind=="trap" and weaver.warning_left>0.,"trap role prefers actual scenery interaction")
   ck(not p.has_status(DamageSystem.STATUS_SLOW),"warning does not apply effect early")
   weaver._physics_process(1.2)
   var traps:=get_tree().get_nodes_in_group("delta_game_traps")
   ck(not traps.is_empty(),"actual persistent native trap object after warning")
   if not traps.is_empty():traps[0]._process(.2)
   ck(p.has_status(DamageSystem.STATUS_SLOW),"visible game trap ends with status")
   p.clear_status(DamageSystem.STATUS_SLOW)
   var waiting:=w.spawn_delta_trap(anchor+Vector2(80.,0.),weaver)
   waiting._process(.2);ck(not waiting.spent and waiting.remaining>0. and not p.has_status(DamageSystem.STATUS_SLOW),"actual trap persists without nearby player")
   p.global_position=waiting.global_position;waiting._process(.2)
   ck(waiting.spent and p.has_status(DamageSystem.STATUS_SLOW),"later player entry triggers once")
   var shadow:=w.spawn_vietnam(anchor,"vn_shadow")
   shadow.set_physics_process(false);shadow.current_target=p;shadow.target_clock=1.;shadow.action_clock=0.
   shadow._physics_process(.02);ck(shadow.event_kind=="tree" and shadow.warning_left>0.,"tree role chooses actual environment")
  var gong:=w.spawn_vietnam(center,"vn_gong");gong.set_physics_process(false)
  p.global_position=center+Vector2(10.,0.);p.health=p.max_health;var hp:=p.health
  gong.current_target=p;gong.target_clock=1.;gong.action_clock=0.;gong._physics_process(.02)
  ck(gong.event_kind=="gong" and gong.warning_left>1. and p.health==hp,"clearly warned game event")
  p.global_position=center+Vector2(140.,0.);gong._physics_process(1.4)
  ck(gong.is_dead and p.health==hp,"leaving marked game area avoids damage")
  ck(get_tree().get_node_count_in_group("delta_game_bursts")>0,"actual native boom visual")
  var magpie:=w.spawn_vietnam(center+Vector2(70.,0.),"vn_magpie");magpie.set_physics_process(false)
  var ally:=w.spawn_vietnam(center+Vector2(75.,0.),"vn_bamboo");ally.set_physics_process(false);ally.action_clock=2.
  magpie._begin_warning("support",magpie.global_position,.8);magpie._complete_game_event()
  ck(ally.role_buff_active(),"magpie actual local support on allied NPC")
  var elder:=w.spawn_vietnam(center+Vector2(80.,0.),"vn_elder");elder.set_physics_process(false)
  elder._begin_warning("command",elder.global_position,.8);elder._complete_game_event()
  ck(ally.action_clock<=.6,"elder actual distinct team game signal")
  var heavy:=w.spawn_vietnam(center+Vector2(85.,0.),"vn_thunder");heavy.set_physics_process(false);heavy.role_clock=0.;heavy.health=heavy.max_health*.5
  heavy.take_damage(5.,p);ck(heavy.role_guard_active(),"heavy visible temporary game brace")
  for id in ["gong_1","gong_2","gong_3","call_1","call_2","call_3","hurt_1","hurt_2","tree","trap","finish"]:
   var audio:=load("res://assets/factions/vietnam/audio/"+id+".wav") as AudioStream
   ck(is_instance_valid(audio) and audio.get_length()>.1,"imported unique draft cue "+id)
 print("DELTA_RUNTIME_RESULT scenario=",scenario," checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
