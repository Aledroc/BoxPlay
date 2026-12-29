extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
const SquadPreparation=preload("res://scripts/squad_preparation.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
 print("FIELD_STRETCHER ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func press(w:MissionWorld)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
func run()->void:
 var seed_value:=-1
 for seed in range(1,81):
  if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="rescue"):seed_value=seed;break
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=seed_value;w.difficulty_index=2;w.field_terminals_enabled=false;add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 for n in w.enemies():n.queue_free()
 await get_tree().process_frame
 var obj:MissionObjective
 for o in w.objectives:
  if o.mode=="rescue":obj=o;break
 if not obj:check(false,"real rescue");get_tree().quit(1);return
 w.station_index=obj.index
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 p.global_position=obj.zone;w._tick_station(0.)
 for i in range(5):
  if obj.stage>=obj.route.size():break
  p.global_position=obj.checkpoint;obj.tick(float(obj.route[obj.stage][3])+.1)
  for enemy in w.enemies():enemy.set_physics_process(false);enemy.global_position+=Vector2(700,700)
  if obj.stage<obj.route.size():p.global_position=obj.checkpoint;obj.tick(.1)
 p.global_position=obj.zone;obj.tick(2.1)
 print("CART_FIXTURE seed=",seed_value," stage=",obj.stage," route=",obj.route.size()," opened=",obj.state.get("cage_opened",false)," started=",obj.state.get("started",false))
 if not obj.state.has("prisoners") or obj.state.prisoners.is_empty():check(false,"prisoners released");get_tree().quit(1);return
 var a:Dictionary=obj.state.prisoners[0];var n:Node2D=a.node
 # Keep all other actual captives away from this interaction fixture;
 # they remain owned by the original rescue task, not deleted.
 for k in range(1,obj.state.prisoners.size()):obj.state.prisoners[k].node.global_position+=Vector2(180,180)
 p.global_position=n.global_position;press(w)
 var m:=w.field_stretchers
 w.spawn_equipment_drop("field_stretcher",n.global_position,{"branch_id":"a","pack_level":3})
 var id:int=m.records.keys()[0];var r:Dictionary=m.records[id];p.global_position=n.global_position
 press(w);m.tick(1.5)
 var motion:Dictionary=m.motion(n,p)
 check(int(a.owner)==p.player_index and int(r.mode)==2 and not n.get_node("Portrait").visible and m.art[id].get_node("Patient").texture.resource_path.ends_with("field_stretcher_patient_body.svg") and is_equal_approx(float(motion.get("speed",0.)),88.*1.12) and p.cargo_speed_factor()<1.,"ordinary E claim, real passenger, finite trolley and solo movement")
 var walker:=n.get_node_or_null("RescueWalkerVisual")
 var old_variant:int=int(walker.variant);walker.variant=1;m._sync_art(m._targets())
 check(m.art[id].get_node("Patient").texture.resource_path.ends_with("field_stretcher_patient_body_1.svg") and not n.get_node("Portrait").visible,"actual occupied cart uses the real NPC variant art")
 var layered:Node2D=m.art[id]
 var base:Sprite2D=layered.get_node("Cart");var body:Sprite2D=layered.get_node("Patient");var rail:Sprite2D=layered.get_node("FrontRail")
 var original_face:float=r.face;r.face=-1.;m._sync_art(m._targets())
 check(layered.get_parent()==w.entities and layered.z_index==0 and base.z_index==body.z_index and body.z_index==rail.z_index and base.texture.resource_path.ends_with("field_stretcher_base.svg") and rail.visible and base.get_index()<body.get_index() and body.get_index()<rail.get_index() and base.flip_h and body.flip_h and rail.flip_h,"three surfaces in the same scene-depth item; near rail always last, even flipped")
 r.face=original_face;walker.variant=old_variant;m._sync_art(m._targets())
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p);q.input_locked=false;q.global_position=n.global_position+Vector2(16,0)
 var joined:bool=m.interact(q);m.tick(.1);var pair:Dictionary=m.motion(n,p)
 w.squad_support_ids.append("recovery_team")
 var boosted:Dictionary=m.motion(n,p)
 var before:Vector2=n.global_position
 var nav:RID=w.current_room.nav_region.get_navigation_map()
 var path:=NavigationServer2D.map_get_path(nav,before,w.extract_pos,true)
 var remaining:=130.;var prev:=before;var target:=before
 for point in path:
  var d:=prev.distance_to(point)
  if d>remaining:target=prev.move_toward(point,remaining);break
  remaining-=d;prev=point;target=point
 p.global_position=target
 for i in 8:
  q.global_position=n.global_position+Vector2(16,0)
  obj.tick(.1);m.tick(.1)
 var followed:bool=n.global_position.distance_to(before)>4. and w.rescue_point_walkable(n.global_position)
 print("CART_PAIR_DIAG joined=",joined," pair=",pair," boost=",boosted," followed=",followed," before=",before," target=",target," current=",n.global_position," nav_count=",path.size()," valid=",w.rescue_point_walkable(n.global_position))
 check(joined and bool(pair.get("paired",false)) and is_equal_approx(float(boosted.get("speed",0.)),float(pair.get("speed",0.))*1.1) and followed and int(SquadPreparation.required_rank("recovery_team"))==8,"paired acceleration, real navigation and ranked boost")
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  # Frame the actual loaded passenger and two participants.
  p.global_position=n.global_position+Vector2(30,-15);q.global_position=n.global_position+Vector2(-30,18);p.reset_physics_interpolation();q.reset_physics_interpolation();m.tick(.1)
  w.camera.zoom=Vector2.ONE*2.7;w.camera.global_position=n.global_position;w.camera.reset_smoothing();w.camera.force_update_scroll();w._hud.set_insertion_hud_alpha(1.)
  for i in 8:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-field-stretcher.png")
 p.global_position=n.global_position;q.global_position=n.global_position+Vector2(15,0);m.tick(.1)
 var transfer:bool=m.interact(p);m.tick(.1)
 var took:bool=transfer and int(a.owner)==q.player_index and int(r.owner)==q.player_index and int(r.helper)==0
 q.is_dead=true;obj.tick(.1);m.tick(.1)
 print("CART_TRANSFER transfer=",transfer," took=",took," mode=",r.mode," owner=",a.owner," portrait=",n.get_node("Portrait").visible," pace=",p.cargo_speed_factor())
 check(took and int(r.mode)==0 and n.get_node("Portrait").visible and int(a.owner)==0 and is_equal_approx(p.cargo_speed_factor(),1.) and StratagemData.required_rank("field_stretcher")==7 and UpgradeManager.get_stratagem_modifiers("field_stretcher",3,"a").pack_level==3,"owner transfer and disappearance restore ordinary rescue; rank branch")
 print("FIELD_STRETCHER_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
