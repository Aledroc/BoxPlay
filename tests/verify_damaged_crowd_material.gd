extends Node2D
# Real native bodies in all eight directions and three permanent scorch
# stages. Exactly the same material can use analytic or precomputed field.
const ZOMBIE:=preload("res://entities/zombie.tscn")
const VISUAL:=preload("res://assets/characters/boxhead_visual.gd")
var failed:=false
var actors:Array[ZombieEntity]=[]
func ck(ok:bool,label:String)->void:
 print("DAMAGED_PIXEL ",label," ok=",ok)
 if not ok:failed=true
func _ready()->void:run.call_deferred()
func snapshot()->Image:
 for i in 3:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 return get_viewport().get_texture().get_image()
func paint(a:ZombieEntity,batched:bool,shape:bool=false)->void:
 var v:=a.visual_root
 var cast:=v._actor_sky_shadow as Polygon2D
 var size:Vector2=cast.get_meta("cast_scale")
 GameGroundShadow.update_actor_art_light(cast,v._body_rig,v._body_rig.illustration_sprites(),v._illustration_light,size.y,size.x,cast.get_meta("shadow_ground_anchor"),shape,false,batched)
func compare(a:Image,b:Image)->Dictionary:
 var aa:=a.get_data();var bb:=b.get_data()
 var changed:=0;var max_delta:=0
 for i in aa.size():
  if aa[i]==bb[i]:continue
  changed+=1;max_delta=maxi(max_delta,absi(int(aa[i])-int(bb[i])))
 return {"changed":changed,"max":max_delta}
# Copy the actual authored body layers and exact world transforms into
# independent viewports. Both render on one engine frame: no TIME drift,
# scene/background changes or comparison of unrelated actors.
func make_view()->SubViewport:
 var vp:=SubViewport.new()
 vp.size=Vector2i(1280,720);vp.disable_3d=true;vp.transparent_bg=true
 vp.world_2d=World2D.new();vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(vp)
 var scene:=Node2D.new();vp.add_child(scene)
 var mats:Dictionary={}
 for a in actors:
  for source in a.visual_root._body_rig.illustration_sprites():
   if not source is Sprite2D or not source.is_visible_in_tree() or not source.texture:continue
   var art:=source as Sprite2D
   var copy:=Sprite2D.new()
   copy.texture=art.texture;copy.centered=art.centered;copy.offset=art.offset
   copy.flip_h=art.flip_h;copy.flip_v=art.flip_v;copy.region_enabled=art.region_enabled;copy.region_rect=art.region_rect
   copy.texture_filter=art.texture_filter;copy.self_modulate=art.self_modulate
   var tint:=art.modulate
   var node:=art.get_parent()
   while node is CanvasItem:
    tint*=node.modulate;node=node.get_parent()
   copy.modulate=tint
   copy.z_index=art.z_index
   if art.material is ShaderMaterial:
    var id:=art.material.get_instance_id()
    if not mats.has(id):
     var mat:=art.material.duplicate() as ShaderMaterial
     mats[id]=mat
    copy.material=mats[id]
   scene.add_child(copy);copy.global_transform=art.global_transform
   for key in ["wound_rect","wound","anatomy","heat","jaw_cut","surface_slot","crowd_field_slot"]:
    var value:Variant=art.get_instance_shader_parameter(key)
    if value!=null:copy.set_instance_shader_parameter(key,value)
 return vp
func run()->void:
 GameGroundShadow._crowd_batch_allowed=1
 var before:Array=[]
 for col in 8:
  var a:=ZOMBIE.instantiate() as ZombieEntity
  a.set_meta("gait_visual_id",col+31);a.set_meta("appearance_biome",(col%4)+1)
  a.position=Vector2(350.+col*82.,340.)
  add_child(a);a.set_physics_process(false);a.visual_root.set_process(false)
  a.facing_direction=Vector2.from_angle(float(col)*TAU/8.)
  a.visual_root._sync_visuals(.016)
  var rig=a.visual_root._body_rig
  var state:Dictionary={"burn":3}
  for key in ["head","torso","forearm_left","shin_right"]:
   var art:Sprite2D=rig.get_part(key)
   var rect:=art.get_rect()
   rig.record_hit(state,key,art.to_global(rect.position+rect.size*Vector2(.44,.55)),key=="torso",.2)
  a.sync_trauma(state,false,Vector2.ZERO)
  a.apply_limb_mask(2 if col%2==0 else 4,false)
  actors.append(a)
 for item in get_tree().get_nodes_in_group("active_infected_cinders"):item.queue_free()
 await get_tree().process_frame
 for a in actors:
  for art in a.visual_root._body_rig.illustration_sprites():art.set_instance_shader_parameter("heat",0.)
  paint(a,false,true)
  var rig=a.visual_root._body_rig
  var zones:Array=[]
  for key in rig.ORDER:
   var z=rig._zones[key]
   zones.append([z._enabled,z.shape_node.shape,z.shape_node.position])
  before.append([a.visual_root._actor_sky_shadow.polygon,zones,rig.trauma.duplicate(true),a.limb_mask])
 # Same-frame private/batched body render. Do not animate the pose between
 # the two material selections. The old contour path remains synchronous.
 var old_vp:=make_view()
 var all_ok:=true
 for i in actors.size():
  var a:=actors[i]
  var rig=a.visual_root._body_rig
  paint(a,true,true)
  var zones:Array=[]
  for key in rig.ORDER:
   var z=rig._zones[key]
   zones.append([z._enabled,z.shape_node.shape,z.shape_node.position])
  all_ok=all_ok and before[i][0]==a.visual_root._actor_sky_shadow.polygon and before[i][1]==zones and before[i][2]==rig.trauma and before[i][3]==a.limb_mask
  all_ok=all_ok and rig.get_part("torso").material==GameGroundShadow._crowd_field_material
  all_ok=all_ok and not rig.get_part("upper_arm_left" if i%2==0 else "upper_arm_right").is_visible_in_tree()
 var fast_vp:=make_view()
 for i in 4:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var old:=old_vp.get_texture().get_image();var fast:=fast_vp.get_texture().get_image()
 var d:=compare(old,fast)
 print("DAMAGED_PIXEL_SAME_FRAME ",d)
 ck(old.get_used_rect().size.x>0 and fast.get_used_rect().size.x>0 and d.changed==0,"real missing-arm bodies: exact same-frame pixels")
 ck(all_ok,"same persistent masks, visible parts, contour polygon and exact hit-zone shape/state")
 old_vp.queue_free();fast_vp.queue_free()
 # Actual visual caller with crowd size 200. Preserve detached material
 # after the living body re-enters the shared field.
 var a:=actors[0]
 var rig=a.visual_root._body_rig
 var torso:Sprite2D=rig.get_part("torso")
 VISUAL._vis_enemy_count=200
 a.visual_root._sync_visuals(.0)
 ck(torso.material==GameGroundShadow._crowd_field_material,"normal visual caller admits damaged living rig")
 a.apply_limb_mask(6,true,Vector2.RIGHT,a.global_position)
 ck(torso.material==a.visual_root._illustration_light,"actual detach restores private material before copy")
 var loose:DetachedLimbEffect
 for node in get_tree().get_nodes_in_group("detached_limbs"):
  if node is DetachedLimbEffect:loose=node
 var loose_ok:=is_instance_valid(loose)
 var copies:=0
 if loose_ok:
  loose.set_process(false)
  for child in loose.get_children():
   if child is Sprite2D and child.material is ShaderMaterial:
    copies+=1;loose_ok=loose_ok and child.material==a.visual_root._illustration_light
 a.global_position+=Vector2(32.,-12.)
 paint(a,false)
 var exact_center:Vector2=a.visual_root._illustration_light.get_shader_parameter("art_center")
 var exact_extent:Vector2=a.visual_root._illustration_light.get_shader_parameter("art_half_extent")
 paint(a,true)
 ck(loose_ok and copies>0 and torso.material==GameGroundShadow._crowd_field_material and a.visual_root._illustration_light.get_shader_parameter("art_center")==exact_center and a.visual_root._illustration_light.get_shader_parameter("art_half_extent")==exact_extent,"detached private field retains exact former updates when living body batches")
 # Original local light, emergence and corpse restrictions.
 var lamp:=PointLight2D.new();lamp.texture=GameGroundShadow.BEAM_ART;lamp.texture_scale=.88;lamp.offset=Vector2(140.8,0.);lamp.energy=1.
 add_child(lamp);lamp.global_position=a.global_position-Vector2(65.,10.);lamp.add_to_group(GameGroundShadow.CHEST_LIGHTS)
 GameGroundShadow._light_frame=-1;paint(a,true)
 ck(torso.material==a.visual_root._illustration_light,"local light preserves private material")
 lamp.enabled=false;GameGroundShadow._light_frame=-1;paint(a,true)
 ck(torso.material==GameGroundShadow._crowd_field_material,"local-light exit rejoins shared")
 a.start_emerge("ground",1.)
 a.visual_root._sync_visuals(.0)
 ck(torso.material==a.visual_root._illustration_light,"ground emergence private material unchanged")
 a._finish_emerge();a.visual_root._sync_visuals(.0)
 ck(torso.material==GameGroundShadow._crowd_field_material,"emergence completion rejoins shared")
 a.set_meta("network_visual_puppet",true);a.apply_replica_death_visual(true);a.visual_root._sync_visuals(.0)
 ck(torso.material==a.visual_root._illustration_light,"corpse restores private material")
 var dir:=OS.get_environment("STYLE_WORLD_OUTPUT")
 if not dir.is_empty():
  old.save_png(dir+"/damaged_exact_old.png");fast.save_png(dir+"/damaged_exact_new.png")
 print("DAMAGED_PIXEL_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
