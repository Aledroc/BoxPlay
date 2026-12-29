extends Node
const RIG:=preload("res://assets/characters/enemy_reference_rig.gd")
var field:ImageTexture
func _ready()->void:run.call_deferred()
func make_view()->Array:
	var vp:=SubViewport.new()
	vp.size=Vector2i(256,256)
	vp.disable_3d=true
	vp.transparent_bg=true
	vp.world_2d=World2D.new()
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root:=Node2D.new()
	vp.add_child(root)
	return [vp,root]
func copy_sprite(src:Sprite2D,root:Node2D,xf:Transform2D,mat:ShaderMaterial,clip:Vector4,burn:float)->void:
	var art:=Sprite2D.new()
	art.texture=src.texture
	art.offset=src.offset
	art.centered=src.centered
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	art.z_index=src.z_index
	art.modulate=src.modulate
	art.material=mat
	root.add_child(art)
	art.transform=xf*src.global_transform
	var rect:=art.get_rect()
	art.set_instance_shader_parameter("wound_rect",Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
	art.set_instance_shader_parameter("wound",Vector4(0.,0.,0.,burn))
	art.set_instance_shader_parameter("art_clip_rect",clip)
	art.set_instance_shader_parameter("crowd_field_slot",0)
	for key in ["surface_slot","anatomy","jaw_cut","heat"]:
		var value:Variant=src.get_instance_shader_parameter(key)
		if value!=null:art.set_instance_shader_parameter(key,value)
func clear(root:Node2D)->void:
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
func run()->void:
	var a:=make_view()
	var b:=make_view()
	var ar:Node2D=a[1]
	var br:Node2D=b[1]
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
	var rig:Node=z.visual_root._body_rig
	var mat:ShaderMaterial=z.visual_root._illustration_light
	var img:=Image.create(1,1,false,Image.FORMAT_RGBAF)
	img.set_pixel(0,0,Color(128,108,36,52))
	field=ImageTexture.create_from_image(img)
	GameGroundShadow.set_illustration_light(mat,Vector2(128,108),Vector2(36,52),{"source":Vector2.ZERO,"strength":0.,"light":null})
	mat.set_shader_parameter("crowd_fields",field)
	var count:=0
	var clipped_count:=0
	var area_before:=0.
	var area_after:=0.
	var visible_pixels:=0
	var different:=0
	var worst_fraction:=0.
	var failures:=0
	for skin in ["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]:
		if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):failures+=1;continue
		rig.reset_life_pose()
		rig.set_gait_identity(17,"normal",2)
		for direction in [0,3,6]:
			clear(ar);clear(br)
			var facing:=Vector2.from_angle(direction*PI*.25)
			for i in 4:rig.update_pose(direction,facing,facing*70.,false,false,.033,Color.WHITE)
			if direction==3:
				var state:Dictionary={"burn":2,"jaw":1}
				var arm:Sprite2D=rig.get_part("forearm_left")
				rig.record_hit(state,"forearm_left",arm.to_global(arm.get_rect().get_center()),true,1.)
				rig.apply_trauma(state,false,Vector2.RIGHT)
			var xf:=Transform2D(0.,Vector2(2.25,2.25),0.,Vector2(128,155))*z.visual_root.global_transform.affine_inverse()
			mat.set_shader_parameter("crowd_field_enabled",direction==6)
			var burn:=3. if direction==3 else 0.
			for part in rig.illustration_sprites():
				var art:=part as Sprite2D
				if not is_instance_valid(art) or not art.texture or not art.is_visible_in_tree():continue
				var clip:Vector4=RIG.render_clip_rect(art)
				var rect:=art.get_rect()
				var full:=rect.get_area()
				var ratio:=1.
				if clip.z>clip.x and clip.w>clip.y:
					ratio=(clip.z-clip.x)*(clip.w-clip.y)/maxf(1.,full)
					clipped_count+=1
				var world_area:=full*absf(art.global_transform.determinant())
				area_before+=world_area;area_after+=world_area*ratio;count+=1
				copy_sprite(art,ar,xf,mat,Vector4.ZERO,burn)
				copy_sprite(art,br,xf,mat,clip,burn)
			await RenderingServer.frame_post_draw
			var before:Image=a[0].get_texture().get_image()
			var after:Image=b[0].get_texture().get_image()
			var n:=0
			var d:=0
			for y in 256:
				for x in 256:
					var ca:=before.get_pixel(x,y)
					var cb:=after.get_pixel(x,y)
					if maxf(ca.a,cb.a)<=.015:continue
					n+=1
					var err:=maxf(absf(ca.a-cb.a),maxf(absf(ca.r-cb.r),maxf(absf(ca.g-cb.g),absf(ca.b-cb.b))))
					if err>.025:d+=1
			if n<50:failures+=1
			visible_pixels+=n;different+=d
			worst_fraction=maxf(worst_fraction,float(d)/maxi(1,n))
			print("CLIP_CASE skin=",skin," dir=",direction," significant_diff=",d," visible=",n)
	if count<300 or clipped_count==0 or worst_fraction>.01:failures+=1
	print("CLIP_EXACT count=",count," clipped=",clipped_count," area_before=",area_before," area_after=",area_after," visible=",visible_pixels," significant_diff=",different," worst_fraction=",worst_fraction," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
