extends Node2D
# Real native sprite parts, lighting, wound uniforms, painter order and
# original material fallback. Fixed poses isolate pixel equivalence.
const ZOMBIE:=preload("res://entities/zombie.tscn")
var failed:=0
func _ready()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	print("CROWD_MATERIAL ",label," ok=",ok)
	if not ok:failed+=1

func paint(z:ZombieEntity,batched:bool)->void:
	var v:=z.visual_root
	var cast:=v._actor_sky_shadow as Polygon2D
	var size:Vector2=cast.get_meta("cast_scale")
	GameGroundShadow.update_actor_art_light(cast,v._body_rig,v._body_rig.illustration_sprites(),v._illustration_light,size.y,size.x,cast.get_meta("shadow_ground_anchor"),false,batched)

func snapshot()->Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func pixel_signature(label:String,img:Image)->void:
	var region:=img.get_region(Rect2i(490,280,175,135))
	print("LIGHT_EXACT ",label," digest=",region.get_data().hex_encode().sha256_text())

func run()->void:
	GameGroundShadow._crowd_batch_allowed=1
	var actors:Array[ZombieEntity]=[]
	for i in 2:
		var actor:=ZOMBIE.instantiate() as ZombieEntity
		actor.position=Vector2(560+i*30,360+i*6)
		add_child(actor)
		actor.set_physics_process(false)
		actor.visual_root.set_process(false)
		actor.facing_direction=Vector2.RIGHT if i==0 else Vector2.DOWN
		actor.visual_root._sync_visuals(.016)
		actor.visual_root._body_rig.get_part("torso").set_instance_shader_parameter("wound",Vector4(.45,.5,1.,0.))
		actors.append(actor)
		paint(actor,false)
	var original:=await snapshot()
	pixel_signature("private_sky",original)
	var before_layers:Array[int]=[]
	for a in actors:
		for art in a.visual_root._body_rig.illustration_sprites():before_layers.append(art.z_index)
	for a in actors:paint(a,true)
	var updated:=await snapshot()
	pixel_signature("shared_sky",updated)
	var max_delta:=0.
	var changed:=0
	for y in range(280,415):
		for x in range(490,665):
			var a:=original.get_pixel(x,y);var b:=updated.get_pixel(x,y)
			var d:=maxf(maxf(absf(a.r-b.r),absf(a.g-b.g)),absf(a.b-b.b))
			max_delta=maxf(max_delta,d)
			if d>2./255.:changed+=1
	var after_layers:Array[int]=[]
	for a in actors:
		for art in a.visual_root._body_rig.illustration_sprites():after_layers.append(art.z_index)
	var torso0:Sprite2D=actors[0].visual_root._body_rig.get_part("torso")
	var torso1:Sprite2D=actors[1].visual_root._body_rig.get_part("torso")
	check(torso0.material==torso1.material and torso0.material==GameGroundShadow._crowd_field_material and torso0.get_instance_shader_parameter("crowd_field_slot")!=torso1.get_instance_shader_parameter("crowd_field_slot"),"shared material distinct exact actor field")
	check(before_layers==after_layers and changed<=3,"same visible pose/paint and layer depths")
	print("CROWD_MATERIAL_PIXEL max_delta=",max_delta," changed_above_two_levels=",changed)
	var lamp:=PointLight2D.new()
	lamp.texture=GameGroundShadow.BEAM_ART
	lamp.texture_scale=.88
	lamp.offset=Vector2(140.8,0.)
	lamp.energy=1.
	add_child(lamp);lamp.global_position=actors[0].global_position-Vector2(65.,10.);lamp.add_to_group(GameGroundShadow.CHEST_LIGHTS)
	GameGroundShadow._light_frame=-1
	paint(actors[0],true)
	check(torso0.material==actors[0].visual_root._illustration_light and torso0.get_instance_shader_parameter("wound")==Vector4(.45,.5,1.,0.),"local light restores private material and wound unchanged")
	var lit:=await snapshot()
	pixel_signature("local_light",lit)
	# Native baked char parameters on all body parts, no transient heat.
	var burned_rig=actors[0].visual_root._body_rig
	burned_rig.trauma={"burn":4}
	burned_rig.paint_trauma()
	var charred:=await snapshot()
	pixel_signature("local_charred",charred)
	var lit_region:=lit.get_region(Rect2i(490,280,175,135))
	var char_region:=charred.get_region(Rect2i(490,280,175,135))
	var delta_count:=0
	for y in range(lit_region.get_height()):
		for x in range(lit_region.get_width()):
			if lit_region.get_pixel(x,y)!=char_region.get_pixel(x,y):delta_count+=1
	print("CHARRED_CHANGED ",delta_count)
	check(delta_count>0,"visible charred test genuinely changes painted pixels")
	burned_rig.trauma={}
	burned_rig.paint_trauma()
	torso0.set_instance_shader_parameter("wound",Vector4(.45,.5,1.,0.))
	lamp.enabled=false;GameGroundShadow._light_frame=-1
	paint(actors[0],true)
	check(torso0.material==GameGroundShadow._crowd_field_material,"unlit actor rejoins batch")
	actors[0].apply_limb_mask(int(CreatureBase.LIMB_BITS["arm_left"]),true,Vector2.RIGHT)
	check(torso0.material==actors[0].visual_root._illustration_light and not actors[0].visual_root._body_rig.get_part("upper_arm_left").is_visible_in_tree(),"detached part uses original actor material and genuine limb visibility")
	print("CROWD_MATERIAL_RESULT failures=",failed)
	get_tree().quit(0 if failed==0 else 1)
