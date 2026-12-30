extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
const BOARD:=preload("res://screens/screen_operation.tscn")
var dst:=""
var failures:=0
var checks:=0
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:failures+=1;push_error("DELTA_VISUAL_FAIL "+label)
func _ready()->void:run.call_deferred()
func capture(id:String)->void:
 for i in 5:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 ck(img!=null and not img.is_empty(),id+" real frame")
 if img and not img.is_empty():ck(img.save_png(dst+"/"+id+".png")==OK,id+" saved")
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://delta-real-review")
 DirAccess.make_dir_recursive_absolute(dst)
 var board:=BOARD.instantiate() as ScreenOperation
 add_child(board);await get_tree().process_frame
 var lobby:=LobbyWorld.new();lobby.selected_difficulty=6;lobby._faction_choice=VietnamFaction.ID
 var offers:=lobby._roll_operation_options();lobby.free()
 var distinct:Dictionary={}
 for row in offers:
  ck(FactionRegistry.from_seed(int(row.seed))==VietnamFaction.ID,"all offers use Delta identity")
  distinct[MapNoise.dominant_for(int(row.seed))]=true
 ck(offers.size()==4 and distinct.size()==4,"all four random regions")
 board.set_difficulty(6);board.open_operation(offers,true);board.set_selected_mission(0)
 await get_tree().process_frame
 ck(board._front_buttons.size()==3 and board._front_buttons[2].button_pressed and board._board_art.texture.resource_path.contains("vietnam"),"third front selected in actual board")
 ck(board._sector_caption.text.contains("Р-3"),"Delta title")
 await capture("delta_board")
 board.queue_free();await get_tree().process_frame
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=FactionRegistry.mark_seed(777,VietnamFaction.ID);w.difficulty_index=7;get_tree().root.add_child(w);get_tree().current_scene=w
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.skin_id="leon";p.use_mouse_aim=false;p.set_physics_process(false)
 for e in w.enemies():e.queue_free()
 var center:=p.global_position+Vector2(350.,0.);var best:=-10000
 for rad in [320.,420.,570.,760.,950.]:
  for i in 24:
   var c:=p.global_position+Vector2.from_angle(float(i)*TAU/24.)*float(rad)
   var score:=0
   for offset in [Vector2(-150,-70),Vector2(-92,-70),Vector2(-34,-70),Vector2(24,-70),Vector2(82,-70),Vector2(140,-70),Vector2(-125,55),Vector2(0,55),Vector2(125,55)]:
    if w.is_spawn_pos_walkable(c+offset):score+=1
    if not w.current_room.is_ground_mark_surface(c+offset,18.):score-=4
   for record in w.current_room._tree_draw_records.values():
    var canopy:Vector2=record.xf.origin
    if Rect2(c-Vector2(180,120),Vector2(360,220)).has_point(canopy):score-=2
   if score>best:center=c;best=score
 p.global_position=center+Vector2(-150,-65);p.facing_direction=Vector2(.707,.707)
 var positions:=[Vector2(-100,-65),Vector2(-44,-65),Vector2(12,-65),Vector2(68,-65),Vector2(124,-65),Vector2(-45,46),Vector2(58,46)]
 var actors:Array[VietnamUnit]=[]
 for i in VietnamFaction.IDS.size():
  var actor:=w.spawn_vietnam(center+positions[i],VietnamFaction.IDS[i])
  ck(is_instance_valid(actor) and actor.supports_limb_damage(),"actual art rig "+VietnamFaction.IDS[i])
  if not is_instance_valid(actor):continue
  actor.set_physics_process(false);actor.visual_root.set_process(false);actor.velocity=Vector2.ZERO;actor.facing_direction=Vector2(.707,.707);actor.visual_root._last_direction=actor.facing_direction;actor.visual_root.refresh_human_pose();actor.visual_root.queue_redraw()
  actors.append(actor)
 var cam:=Camera2D.new();cam.position=center+Vector2(0,-32);cam.zoom=Vector2.ONE*1.72;get_tree().root.add_child(cam);cam.make_current();cam.force_update_scroll()
 await capture("delta_integrated")
 # Style fixture: existing game props and matching Delta props at their actual world scale.
 for actor in actors:actor.hide()
 var prop_fixtures:Array[Sprite2D]=[]
 var props:Array[String]=[
  "res://assets/missions/route_marker_idle.svg",
  "res://assets/factions/vietnam/trail_marker.svg",
  "res://assets/factions/vietnam/trail_marker_work.svg",
  "res://assets/factions/vietnam/trail_marker_ready.svg",
  "res://assets/missions/dispatch_desk_0.svg",
  "res://assets/factions/vietnam/trail_desk.svg",
  "res://assets/factions/vietnam/trap_marker.svg"
 ]
 var prop_offsets:Array[Vector2]=[Vector2(-94,-66),Vector2(-24,-66),Vector2(45,-66),Vector2(115,-66),Vector2(-94,42),Vector2(-24,42),Vector2(90,42)]
 for i in props.size():
  var tex:=load(props[i]) as Texture2D
  ck(is_instance_valid(tex),"real resource for props "+props[i])
  if not is_instance_valid(tex):continue
  var prop:=w.spawn_prop("samples",center+prop_offsets[i]) as Sprite2D
  ck(is_instance_valid(prop),"real world prop sprite "+props[i])
  if not is_instance_valid(prop):continue
  prop_fixtures.append(prop)
  prop.texture=tex
  prop.scale=Vector2.ONE*(43./float(tex.get_width()))
  prop.offset.y=-tex.get_height()*.26
  if props[i].contains("/vietnam/trail_"):
   DeltaTrailObjective.refresh_marker_shadow(prop)
   var cast:=prop.get_node_or_null("ProjectedCastShadow") as Polygon2D
   var fp:=GameGroundShadow.footprint(tex)
   ck(is_instance_valid(cast) and cast.get_meta("art_rect",Rect2())==fp.rect and cast.get_meta("alpha_origin",Vector2.ZERO)==fp.anchor,"correct replacement contour "+props[i])
   DeltaTrailObjective.refresh_marker_shadow(prop)
   ck(prop.get_node_or_null("ProjectedCastShadow")==cast,"idempotent shadow update")
  else:
   GameGroundShadow.clear(prop);prop.material=null;GameGroundShadow.attach(prop,prop,"samples",-2)
 await capture("delta_props")
 if prop_fixtures.size()==7:
  var source:=prop_fixtures[1]
  var replica:=w.spawn_prop("samples",source.global_position) as Sprite2D
  for texture_path in [props[1],props[2],props[3]]:
   source.texture=load(texture_path) as Texture2D
   DeltaTrailObjective.refresh_marker_shadow(source)
   var snapshot:Variant=w._net_object_extra(source,"mission_prop:samples")
   w._apply_net_object_state(replica,"mission_prop:samples",source.global_position,[0,0,0,0,snapshot])
   var cast:=replica.get_node_or_null("ProjectedCastShadow") as Polygon2D
   var fp:=GameGroundShadow.footprint(source.texture)
   ck(replica.texture.resource_path==texture_path and is_instance_valid(cast) and cast.get_meta("art_rect",Rect2())==fp.rect and cast.get_meta("alpha_origin",Vector2.ZERO)==fp.anchor,"actual replica replacement shadow")
   w._apply_net_object_state(replica,"mission_prop:samples",source.global_position,[0,0,0,0,snapshot])
   ck(replica.get_node_or_null("ProjectedCastShadow")==cast,"repeated replica snapshot no rebuild")
  replica.queue_free()
 for prop in prop_fixtures:prop.queue_free()
 for actor in actors:actor.show()
 await get_tree().process_frame
 if actors.size()==7:
  var gong:=actors[5];var weaver:=actors[2];var shadow:=actors[1]
  gong._begin_warning("gong",gong.global_position,1.35);weaver._begin_warning("trap",weaver.global_position,1.10);shadow._begin_warning("tree",shadow.global_position,1.10)
  shadow.visual_root.set_process(true);shadow.warning_left=.56
  var hurt:=actors[0];hurt.max_health=400.;hurt.health=400.
  var art:Sprite2D=hurt.visual_root._body_rig.get_part("forearm_left");hurt.take_localized_damage(15.,p,Vector2.ZERO,"arm_left",art.global_position,Vector2.RIGHT,"bullet",true,"forearm_left")
  hurt.apply_limb_mask(16,true,Vector2.RIGHT,hurt.global_position);hurt.apply_status(DamageSystem.STATUS_BURN,4.)
  await capture("delta_effects")
 print("DELTA_VISUAL_RESULT checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
