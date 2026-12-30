extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
const ART:=preload("res://assets/factions/vietnam/vietnam_human_art.gd")
const CONCEPT:=preload("res://assets/factions/vietnam/vietnam_bamboo_concept.gd")
var dst:=""
var checks:=0
var failures:=0
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:failures+=1;push_error("BAMBOO_STYLE_FAIL "+label)
func _ready()->void:run.call_deferred()
func capture(id:String)->void:
 for i in 6:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 ck(img!=null and not img.is_empty(),id+" real frame")
 if img and not img.is_empty():ck(img.save_png(dst+"/"+id+".png")==OK,id+" saved")
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://bamboo-style")
 DirAccess.make_dir_recursive_absolute(dst)
 # Scenario 1: the two art keys are original and renderable in all five
 # authored views; no changes to the existing held property texture.
 for variant in ["A","B"]:
  for view in ["front","front3","side","back3","back"]:
   for part in ["head","hat","scarf","torso","role_outer","upper","fore","trouser","boot"]:
    var tex:=CONCEPT.texture(variant,view,part,"shin_left" if part=="trouser" else part,0)
    ck(is_instance_valid(tex) and tex.get_width()==96,variant+" "+view+" "+part)
 ck(CONCEPT.texture("A","front","hat","hat",0)!=CONCEPT.texture("B","front","hat","hat",0),"independent hats")
 # Scenario 2: actual game entry, two units with concept metadata (QA only)
 # beside existing native player, no changes to simulation, zones or loadout.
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
   for offset in [Vector2(-75,0),Vector2.ZERO,Vector2(75,0),Vector2(-75,-30),Vector2(0,-30),Vector2(75,-30)]:
    if w.is_spawn_pos_walkable(c+offset):score+=1
    if not w.current_room.is_ground_mark_surface(c+offset,18.):score-=4
   for record in w.current_room._tree_draw_records.values():
    var canopy:Vector2=record.xf.origin
    if Rect2(c-Vector2(150,90),Vector2(300,180)).has_point(canopy):score-=2
   if score>best:center=c;best=score
 p.global_position=center+Vector2(-75,0)
 var actors:Array[VietnamUnit]=[]
 for i in 2:
  var actor:=w.spawn_vietnam(center+Vector2(i*75.,0.),"vn_bamboo")
  ck(is_instance_valid(actor) and actor.supports_limb_damage(),"actual Bamboo rig")
  if not is_instance_valid(actor):continue
  actor.set_physics_process(false);actor.visual_root.set_process(false);actor.velocity=Vector2.ZERO;actor._appearance_variant=0
  actor.visual_root.set_meta("bamboo_style_candidate","A" if i==0 else "B")
  actors.append(actor)
 if actors.size()!=2:get_tree().quit(1);return
 var cam:=Camera2D.new();cam.position=center+Vector2(0,-22);cam.zoom=Vector2.ONE;get_tree().root.add_child(cam);cam.make_current();cam.force_update_scroll()
 # Scenario 3: front, diagonal, back: native scale GL captures, plus one actual
 # camera zoom (not a mockup). All original art parts remain correctly visible.
 for item in [{"id":"front","dir":Vector2.DOWN},{"id":"diagonal","dir":Vector2(.707,.707)},{"id":"back","dir":Vector2.UP}]:
  var dir:Vector2=item.dir
  p.facing_direction=dir;p.current_aim_direction=dir
  if p.visual_root.has_method("_sync_visuals"):p.visual_root._sync_visuals(0.)
  for actor in actors:
   actor.facing_direction=dir;actor.visual_root._last_direction=dir;actor.visual_root._last_pose=[];actor.visual_root.refresh_human_pose();actor.visual_root.queue_redraw()
   var rig:=actor.visual_root._body_rig
   ck(rig.get_part("head").visible and rig.get_part("rain_hood").visible and rig.get_part("bamboo_scarf").visible,"head, separate hat and scarf "+str(item.id))
   ck(not rig._zones.has("rain_hood") and not rig._zones.has("bamboo_scarf"),"decorative overlays have no hit zones")
   ck(rig.get_part("rain_hood").get_index()>rig.get_part("head").get_index(),"hat layers above intact head")
   ck(rig.get_part("bamboo_scarf").get_index()>rig.get_part("forearm_right").get_index() and rig.get_part("bamboo_scarf").get_index()>rig.get_part("forearm_left").get_index(),"scarf tail remains visible")
   if str(item.id)!="back":ck(rig.get_part("equipment").texture==ART.texture("vn_bamboo","front" if str(item.id)=="front" else "front3","equipment",0),"existing held prop exact texture")
   ck(rig._zones.size()==12,"original segmented zone count unchanged")
  var ar:=actors[0].visual_root._body_rig;var br:=actors[1].visual_root._body_rig
  ck(ar.get_part("rain_hood").scale.x>ar.get_part("head").scale.x*1.6,"A hat brim wider than 160 percent head")
  ck(br.get_part("rain_hood").scale.x>br.get_part("head").scale.x*1.25,"B soft hat brim visibly wider")
  for part in ar._zones:
   ck(ar._zones[part].get_meta("dims")==br._zones[part].get_meta("dims"),"unchanged dimensions "+part)
  await capture("bamboo_"+str(item.id))
  if str(item.id)=="diagonal":
   cam.zoom=Vector2.ONE*1.85;cam.force_update_scroll();await capture("bamboo_close")
   cam.zoom=Vector2.ONE;cam.force_update_scroll()
 print("BAMBOO_STYLE_RESULT checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
