extends Node
const LEGACY:=preload("res://tests/fixtures/illustration_light_pre_r209.gdshader")
func _ready()->void:run.call_deferred()
func spawn_zombie()->CreatureBase:
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
	return z
func heat_is(rig:Node,wanted:float)->bool:
	for key in rig.ORDER:
		var art:Sprite2D=rig.get_part(key)
		if not is_equal_approx(float(art.get_instance_shader_parameter("heat")),wanted):return false
	return true
func make_view()->Array:
	var vp:=SubViewport.new()
	vp.size=Vector2i(256,256);vp.disable_3d=true;vp.transparent_bg=true
	vp.world_2d=World2D.new();vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root:=Node2D.new();vp.add_child(root)
	return [vp,root]
func clear(root:Node2D)->void:
	for child in root.get_children():root.remove_child(child);child.queue_free()
func copy_sprite(src:Sprite2D,root:Node2D,xf:Transform2D,mat:ShaderMaterial,heat:float)->void:
	var art:=Sprite2D.new()
	art.texture=src.texture;art.offset=src.offset;art.centered=src.centered
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	art.z_index=src.z_index;art.modulate=src.modulate;art.material=mat
	root.add_child(art);art.transform=xf*src.global_transform
	for key in ["wound_rect","surface_slot","wound","anatomy","jaw_cut"]:
		var value:Variant=src.get_instance_shader_parameter(key)
		if value!=null:art.set_instance_shader_parameter(key,value)
	art.set_instance_shader_parameter("heat",heat)
func run()->void:
	var rigs:Array[Node]=[]
	var failures:=0
	for i in 20:
		var z:=spawn_zombie()
		var rig:Node=z.visual_root._body_rig
		rigs.append(rig)
		rig.apply_trauma({"burn":1},false,Vector2.RIGHT)
		rig._cinders.set_process(false)
		rig._cinders._process(.01)
		if not heat_is(rig,1.):failures+=1
	await get_tree().process_frame
	var cold:=0
	var hot:=0
	for rig in rigs:
		if not is_instance_valid(rig._cinders):
			if heat_is(rig,0.):cold+=1
			else:failures+=1
		else:
			if heat_is(rig,1.):hot+=1
			else:failures+=1
	if cold!=8 or hot!=12:failures+=1
	var replacement:Node=rigs[19]
	var old:Node=replacement._cinders
	old.queue_free()
	replacement.apply_trauma({"burn":2},false,Vector2.RIGHT)
	if replacement._cinders==old:failures+=1
	replacement._cinders.set_process(false)
	replacement._cinders._process(.01)
	await get_tree().process_frame
	if not is_instance_valid(replacement._cinders) or not heat_is(replacement,1.):failures+=1
	replacement._cinders.left=0.
	replacement._cinders.motes.clear()
	replacement._cinders.tick=0.
	replacement._cinders._process(.1)
	await get_tree().process_frame
	if not heat_is(replacement,0.):failures+=1
	for rig in rigs:rig.get_parent().get_parent().queue_free()
	await get_tree().process_frame
	var a:=make_view();var b:=make_view()
	var ar:Node2D=a[1];var br:Node2D=b[1]
	var z:=spawn_zombie()
	var rig:Node=z.visual_root._body_rig
	var old_mat:=ShaderMaterial.new();old_mat.shader=LEGACY
	var new_mat:=GameGroundShadow.illustration_material()
	for mat in [old_mat,new_mat]:
		GameGroundShadow.set_illustration_light(mat,Vector2(128,108),Vector2(36,52),{"source":Vector2.ZERO,"strength":0.,"light":null})
	var visible:=0
	var changed:=0
	var worst:=0.
	for skin in ["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]:
		if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):failures+=1;continue
		rig.reset_life_pose()
		rig.set_gait_identity(17,"normal",2)
		for dir in [0,3]:
			clear(ar);clear(br)
			var facing:=Vector2.from_angle(dir*PI*.25)
			for i in 4:rig.update_pose(dir,facing,facing*70.,false,false,.033,Color.WHITE)
			var state:Dictionary={"burn":3 if dir==3 else 2,"jaw":1}
			var hand:Sprite2D=rig.get_part("forearm_left")
			rig.record_hit(state,"forearm_left",hand.to_global(hand.get_rect().get_center()),true,1.)
			rig.apply_trauma(state,false,Vector2.RIGHT)
			if is_instance_valid(rig._cinders):rig._cinders.set_process(false)
			var pages:Variant=z.visual_root._illustration_light.get_shader_parameter("surface_pages")
			if pages:
				old_mat.set_shader_parameter("surface_pages",pages)
				new_mat.set_shader_parameter("surface_pages",pages)
			var xf:=Transform2D(0.,Vector2(2.25,2.25),0.,Vector2(128,155))*z.visual_root.global_transform.affine_inverse()
			var heat:=1. if dir==3 else 0.
			for item in rig.illustration_sprites():
				var art:=item as Sprite2D
				if not is_instance_valid(art) or not art.texture or not art.is_visible_in_tree():continue
				copy_sprite(art,ar,xf,old_mat,heat)
				copy_sprite(art,br,xf,new_mat,heat)
			await RenderingServer.frame_post_draw
			var before:Image=a[0].get_texture().get_image()
			var after:Image=b[0].get_texture().get_image()
			var n:=0;var d:=0
			for y in 256:
				for x in 256:
					var ca:=before.get_pixel(x,y);var cb:=after.get_pixel(x,y)
					if maxf(ca.a,cb.a)<=.015:continue
					n+=1
					var err:=maxf(absf(ca.a-cb.a),maxf(absf(ca.r-cb.r),maxf(absf(ca.g-cb.g),absf(ca.b-cb.b))))
					if err>.025:d+=1
			if n<50:failures+=1
			visible+=n;changed+=d;worst=maxf(worst,float(d)/maxi(1,n))
	if worst>.01 or visible<10000:failures+=1
	print("CINDER_HEAT_EXACT cold=",cold," hot=",hot," visible=",visible," significant_diff=",changed," worst_fraction=",worst," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
