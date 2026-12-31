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
  a.visual_root._illustration_light.set_shader_parameter("scorch_lut_enabled",false)
 var old:=await snapshot()
 for a in actors:a.visual_root._illustration_light.set_shader_parameter("scorch_lut_enabled",true)
 var fast:=await snapshot()
 var d:=compare(old,fast)
 print("SCORCH_PIXEL_PRIVATE ",d)
 ck(d.changed==0,"private material, all bytes match")
 for a in actors:paint(a,true)
 var shared:ShaderMaterial=GameGroundShadow._crowd_field_material
 ck(is_instance_valid(shared),"actual shared material")
 shared.set_shader_parameter("scorch_lut_enabled",false)
 var old_shared:=await snapshot()
 shared.set_shader_parameter("scorch_lut_enabled",true)
 var fast_shared:=await snapshot()
 d=compare(old_shared,fast_shared)
 print("SCORCH_PIXEL_SHARED ",d)
 ck(d.changed==0,"shared material, all bytes match")
 var dir:=OS.get_environment("STYLE_WORLD_OUTPUT")
 if not dir.is_empty():
  old.save_png(dir+"/scorch_exact_old.png");fast.save_png(dir+"/scorch_exact_new.png")
 print("SCORCH_PIXEL_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
