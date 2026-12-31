extends Node2D
# Real native bodies in all eight directions and three permanent scorch
# stages. Exactly the same material can use analytic or precomputed field.
const ZOMBIE:=preload("res://entities/zombie.tscn")
var failed:=false
var actors:Array[ZombieEntity]=[]
func ck(ok:bool,label:String)->void:
 print("SCORCH_PIXEL ",label," ok=",ok)
 if not ok:failed=true
func _ready()->void:run.call_deferred()
func snapshot()->Image:
 for i in 3:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 return get_viewport().get_texture().get_image()
func paint(a:ZombieEntity,batched:bool)->void:
 var v:=a.visual_root
 var cast:=v._actor_sky_shadow as Polygon2D
 var size:Vector2=cast.get_meta("cast_scale")
 GameGroundShadow.update_actor_art_light(cast,v._body_rig,v._body_rig.illustration_sprites(),v._illustration_light,size.y,size.x,cast.get_meta("shadow_ground_anchor"),false,batched)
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
func make_view(enabled:bool)->SubViewport:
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
     mat.set_shader_parameter("scorch_lut_enabled",enabled);mats[id]=mat
    copy.material=mats[id]
   scene.add_child(copy);copy.global_transform=art.global_transform
   for key in ["wound_rect","wound","anatomy","heat","jaw_cut","surface_slot","crowd_field_slot"]:
    var value:Variant=art.get_instance_shader_parameter(key)
    if value!=null:copy.set_instance_shader_parameter(key,value)
 return vp
func same_frame_pair()->Array:
 var old:=make_view(false);var fast:=make_view(true)
 for i in 4:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var a:=old.get_texture().get_image();var b:=fast.get_texture().get_image()
 old.queue_free();fast.queue_free()
 return [a,b]
func run()->void:
 GameGroundShadow._crowd_batch_allowed=1
 for row in 3:
  for col in 8:
   var a:=ZOMBIE.instantiate() as ZombieEntity
   a.set_meta("gait_visual_id",col+31);a.set_meta("appearance_biome",row+1)
   a.position=Vector2(350.+col*82.,250.+row*100.)
   add_child(a);a.set_physics_process(false);a.visual_root.set_process(false)
   a.facing_direction=Vector2.from_angle(float(col)*TAU/8.)
   a.visual_root._sync_visuals(.016)
   var rig=a.visual_root._body_rig
   var state:Dictionary={"burn":row+1}
   for key in ["head","torso","forearm_left","shin_right"]:
    var art:Sprite2D=rig.get_part(key)
    var rect:=art.get_rect()
    rig.record_hit(state,key,art.to_global(rect.position+rect.size*Vector2(.44,.55)),key=="torso",.2)
   a.sync_trauma(state,false,Vector2.ZERO)
   actors.append(a)
 for item in get_tree().get_nodes_in_group("active_infected_cinders"):item.queue_free()
 await get_tree().process_frame
 for a in actors:
  for art in a.visual_root._body_rig.illustration_sprites():art.set_instance_shader_parameter("heat",0.)
  paint(a,false)
 var pair:Array=await same_frame_pair()
 var old:Image=pair[0];var fast:Image=pair[1]
 var d:=compare(old,fast)
 print("SCORCH_PIXEL_PRIVATE ",d)
 ck(d.changed==0,"private material, same-frame bytes match")
 for a in actors:paint(a,true)
 var shared:ShaderMaterial=GameGroundShadow._crowd_field_material
 ck(is_instance_valid(shared),"actual shared material")
 pair=await same_frame_pair()
 d=compare(pair[0],pair[1])
 print("SCORCH_PIXEL_SHARED ",d)
 ck(d.changed==0,"shared material, same-frame bytes match")
 var lut:=GameGroundShadow.SCORCH_FIELD_LUT.get_image()
 var max_error:=0.
 for y in range(0,128,3):
  for x in range(0,640,3):
   var k:=floori(float(x)/128.)
   var qx:=float(x%128)/127.*4.+float(k)*.17
   var qy:=float(y)/127.*5.
   var f:=.25*sin(2.4*qx+qy)+.22*cos(2.7*qy-qx)+.16*sin(4.2*(qx+qy))
   var got:=lut.get_pixel(x,y).r*1.26-.63
   max_error=maxf(max_error,absf(got-f))
 print("SCORCH_PIXEL_LUT decoded_max_error=",max_error," size=",lut.get_size())
 ck(max_error<.004,"imported LUT channel has expected linear values")
 var dir:=OS.get_environment("STYLE_WORLD_OUTPUT")
 if not dir.is_empty():
  old.save_png(dir+"/scorch_exact_old.png");fast.save_png(dir+"/scorch_exact_new.png")
 print("SCORCH_PIXEL_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
