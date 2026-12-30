extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
const ART:=preload("res://assets/factions/vietnam/vietnam_human_art.gd")
var dst:=""
var checks:=0
var failures:=0
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:failures+=1;push_error("DELTA_NATIVE_LAYERS_FAIL "+label)
func _ready()->void:run.call_deferred()
func capture(id:String)->void:
 for i in 5:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 ck(img!=null and not img.is_empty(),id+" real frame")
 if img and not img.is_empty():ck(img.save_png(dst+"/"+id+".png")==OK,id+" saved")
func pose(actor:VietnamUnit,dir:Vector2,speed:float,phase:float)->void:
 actor.facing_direction=dir;actor.velocity=dir*speed;actor.visual_root._last_direction=dir;actor.visual_root._phase=phase;actor.visual_root._last_pose=[];actor.visual_root.refresh_human_pose();actor.visual_root.queue_redraw()
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://delta-native-layer-review")
 DirAccess.make_dir_recursive_absolute(dst)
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
 p.global_position=center+Vector2(-150,-65);p.facing_direction=Vector2(.707,.707);p.current_aim_direction=p.facing_direction
 if p.visual_root.has_method("_sync_visuals"):p.visual_root._sync_visuals(0.)
 var positions:=[Vector2(-100,-65),Vector2(-44,-65),Vector2(12,-65),Vector2(68,-65),Vector2(124,-65),Vector2(-45,46),Vector2(58,46)]
 var actors:Array[VietnamUnit]=[]
 var directions:Array[Vector2]=[Vector2.DOWN,Vector2(.707,.707),Vector2.RIGHT,Vector2(.707,-.707),Vector2.UP,Vector2(-.707,-.707),Vector2.LEFT,Vector2(-.707,.707)]
 var hats:=["vn_bamboo","vn_weaver","vn_magpie","vn_thunder"]
 for i in VietnamFaction.IDS.size():
  var actor:=w.spawn_vietnam(center+positions[i],VietnamFaction.IDS[i])
  ck(is_instance_valid(actor) and actor.supports_limb_damage(),"actual art rig "+VietnamFaction.IDS[i])
  if not is_instance_valid(actor):continue
  actor.set_physics_process(false);actor.visual_root.set_process(false)
  # Four habitat outfits, eight actual actor poses, two gait samples.
  for habitat in 4:
   actor._appearance_variant=habitat
   for dir in directions:
    pose(actor,dir,55.,PI*.5)
    var rig=actor.visual_root._body_rig
    ck(rig._zones.size()==12 and rig.get_part("head").visible,"12 existing base zones")
    ck(rig.get_part("bamboo_scarf").visible and not rig._zones.has("bamboo_scarf"),"decorative scarf no zone")
    if actor.role_id in hats or habitat==2:ck(rig.get_part("rain_hood").visible and not rig._zones.has("rain_hood"),"decorative hat no zone")
    elif is_instance_valid(rig.get_part("rain_hood")):ck(not rig.get_part("rain_hood").visible,"unused hat removed")
    var foot:Vector2=rig.get_part("foot_left").position
    pose(actor,dir,130.,PI*1.5)
    ck(foot.distance_to(rig.get_part("foot_left").position)>.3,"actual segmented gait moves")
    var expected_head:=24.7 if actor.role_id=="vn_weaver" else 21.3
    var hd:Sprite2D=rig.get_part("head")
    ck(is_equal_approx(absf(hd.scale.x)*hd.texture.get_width(),expected_head*.83),"unchanged head zone width")
    # Original hit-zone dimensions derive from the same existing sprite size.
    var first:Dictionary={}
    for key in rig.ORDER:first[key]=rig._zones[key].get_meta("dims")
    pose(actor,dir,0.,0.)
    for key in rig.ORDER:ck(first[key]==rig._zones[key].get_meta("dims"),"unchanged base part dimensions through gait")
  actor._appearance_variant=0;pose(actor,Vector2(.707,.707),0.,0.)
  actors.append(actor)
 var cam:=Camera2D.new();cam.position=center+Vector2(0,-32);cam.zoom=Vector2.ONE*1.72;get_tree().root.add_child(cam);cam.make_current();cam.force_update_scroll()
 await capture("delta_integrated")
 if actors.size()==7:
  # Real game visual gait, not disconnected illustrations.
  for i in actors.size():pose(actors[i],Vector2(.707,.707),130.,PI*.5 if i%2==0 else PI*1.5)
  await capture("delta_moving")
  for actor in actors:pose(actor,Vector2(.707,.707),0.,0.)
  # Persistent burn tint reaches all cosmetic layers; no decorative wound row.
  var bamboo:=actors[0];var br=bamboo.visual_root._body_rig
  bamboo.sync_trauma({"burn":3},false,Vector2.ZERO);bamboo.apply_status(DamageSystem.STATUS_BURN,4.)
  ck(br.get_part("head").self_modulate==br.get_part("rain_hood").self_modulate and br.get_part("head").self_modulate==br.get_part("bamboo_scarf").self_modulate and br.get_part("rain_hood").self_modulate!=Color.WHITE,"burn tint on all clothing")
  # Head loss hides separate hat, scarf and face in every later direction.
  var weaver:=actors[2];var wr=weaver.visual_root._body_rig
  weaver.apply_limb_mask(1,true,Vector2.RIGHT,weaver.global_position)
  for dir in directions:
   pose(weaver,dir,0.,0.)
   ck(not wr.get_part("head").visible and not wr.get_part("rain_hood").visible and not wr.get_part("bamboo_scarf").visible,"no hanging hat or scarf after head detach")
  pose(weaver,Vector2(.707,.707),0.,0.)
  var gong:=actors[5];var gr=gong.visual_root._body_rig
  gong.apply_limb_mask(6,false)
  pose(gong,Vector2(.707,.707),0.,0.)
  ck(not gr.get_part("forearm_left").visible and not gr.get_part("forearm_right").visible and not gr.get_part("equipment").visible,"arm loss hides carried visual prop")
  ck(gr.get_part("bamboo_scarf").visible,"remaining intact head scarf attached")
  # Death through real unit lifecycle. Cosmetics remain with intact corpse;
  # no detached overlays or phantom collision areas.
  var magpie:=actors[3];var mr=magpie.visual_root._body_rig
  magpie.sync_trauma({"burn":2},false,Vector2.ZERO)
  magpie.die()
  await get_tree().create_timer(.30).timeout
  ck(magpie.is_dead and absf(magpie.visual_root.rotation)>.5,"actual corpse pose")
  ck(mr.get_part("rain_hood").visible and mr.get_part("bamboo_scarf").visible,"intact corpse retains art")
  ck(mr.get_part("rain_hood").self_modulate==mr.get_part("head").self_modulate,"corpse tint stays")
  for zone in mr._zones.values():ck(not zone._enabled,"dead base zone disabled")
  await capture("delta_effects")
 print("DELTA_NATIVE_LAYERS_RESULT checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
