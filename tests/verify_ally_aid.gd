extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("ALLY_AID ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.strict_operation_slots=true;add_child(w)
 await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false)
 var patient:=w._spawn_player_for_slot(2);patient.set_physics_process(false)
 var spot:=w.landing_pos
 # Real clearing, away from field-terminal or vehicle interaction.
 for radius in [130.,180.,240.]:
  for i in 12:
   var at:=w.landing_pos+Vector2.from_angle(float(i)*TAU/12.)*float(radius)
   if w.is_spawn_pos_walkable(at,8.) and w.is_spawn_pos_walkable(at+Vector2(28,0),8.):
    spot=at;break
  if spot!=w.landing_pos:break
 p.global_position=spot;patient.global_position=spot+Vector2(28,0)
 w._hud.set_insertion_hud_alpha(1.)
 w._update_ally_aid_prompt(p)
 var healthy:=not is_instance_valid(w._nearest_ally_patient(p))
 patient.health=patient.max_health*.4
 patient.apply_status(DamageSystem.STATUS_POISON,8.)
 w._update_ally_aid_prompt(p)
 var offered:bool=w._aid_prompt!=null and w._aid_prompt.visible and w._aid_prompt.text.contains("[E]")
 var key:=InputEventKey.new();key.keycode=KEY_E;key.pressed=true
 var before:=p.medkits;var old_hp:=p.health
 w._input(key);w._tick_ally_aid(.68);w._update_ally_aid_prompt(p)
 var active:bool=p.is_aiding_ally() and w._aid_sessions.has(p.player_index) and patient.health<patient.max_health and p.medkits==before
 w.camera.global_position=(p.global_position+patient.global_position)*.5;w.camera.reset_smoothing();w.camera.force_update_scroll();p.reset_physics_interpolation();patient.reset_physics_interpolation()
 for i in 12:await get_tree().process_frame
 var visual:=p.get_node_or_null("VisualRoot")
 var hand_item=visual.get("_weapon_sprite") if is_instance_valid(visual) else null
 var pose:bool=is_instance_valid(hand_item) and is_instance_valid(hand_item.texture) and String(hand_item.texture.resource_path).ends_with("field_supply_satchel.svg") and hand_item.visible
 if OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/ally-aid.png")
 w._tick_ally_aid(.9)
 check(healthy and offered and active and pose and p.medkits==before-1 and p.health==old_hp and patient.health==patient.max_health and not patient.is_poisoned() and not p.is_aiding_ally(),"E starts real animated aid, spend one on completed other-player treatment")
 patient.health=patient.max_health*.5
 var started:=w._request_ally_aid(p)
 var stock:=p.medkits
 p.global_position=spot-Vector2(22,0);w._tick_ally_aid(.2)
 var moved:bool=started and not p.is_aiding_ally() and p.medkits==stock and patient.health<patient.max_health
 p.global_position=spot
 var again:=w._request_ally_aid(p)
 w._input(key)
 check(moved and again and not p.is_aiding_ally() and p.medkits==stock and patient.health<patient.max_health,"walking away or E cancellation never spends the kit")
 var peer:=w._spawn_player_for_slot(3);peer.set_physics_process(false);peer.global_position=patient.global_position+Vector2(0,28)
 var first:=w._request_ally_aid(p)
 var rejected:=not w._request_ally_aid(peer)
 patient.is_dead=true;w._tick_ally_aid(.4)
 var dead_cancel:bool=first and rejected and p.medkits==stock and not p.is_aiding_ally() and w._aid_sessions.is_empty()
 p.health=p.max_health;p.apply_status(DamageSystem.STATUS_POISON,8.)
 var own:=p.try_use_medkit();p._update_medkit(PlayerEntity.MEDKIT_USE_DURATION+.1)
 check(dead_cancel and own and not p.is_poisoned() and p.medkits==stock-1,"one helper per patient, death cancels, self kit also clears game poison")
 print("ALLY_AID_RESULT failures=",failures," offered=",offered," active=",active," pose=",pose)
 get_tree().quit(1 if failures else 0)
