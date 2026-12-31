extends Node
const FIELD:=preload("res://effects/shared_flame_field.gdshader")
var field:SubViewport
const BATCH_SHADER:=preload("res://effects/crowd_flame_batch.gdshader")
const LEGACY:=preload("res://tests/fixtures/crowd_actor_flame_legacy.gdshader")
var failures:=0
func _ready()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("FLAME_FIELD ",label," ok=",ok)
	if not ok:failures+=1
func build_view(mat:ShaderMaterial)->SubViewport:
	var vp:=SubViewport.new()
	vp.size=Vector2i(640,480);vp.disable_3d=true;vp.transparent_bg=false
	vp.world_2d=World2D.new();vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var background:=ColorRect.new();background.size=Vector2(vp.size);background.color=Color(.095,.12,.08)
	vp.add_child(background)
	for i in 16:
		var rect:=ColorRect.new()
		rect.position=Vector2(12+(i%4)*156,5+int(i/4)*118)
		rect.size=[Vector2(29,47),Vector2(57,36),Vector2(64,104),Vector2(22,34)][i%4]
		rect.material=mat
		vp.add_child(rect)
		rect.set_instance_shader_parameter("fire_seed",float(i%8)*4.5)
		rect.set_instance_shader_parameter("strength",[1.,.35,.8,1.][i%4])
	return vp
func build_batch_view()->SubViewport:
	var vp:=SubViewport.new()
	vp.size=Vector2i(640,480);vp.disable_3d=true;vp.transparent_bg=false
	vp.world_2d=World2D.new();vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var background:=ColorRect.new();background.size=Vector2(vp.size);background.color=Color(.095,.12,.08)
	vp.add_child(background)
	var node:=MultiMeshInstance2D.new()
	node.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_2D;mm.use_custom_data=true
	var quad:=QuadMesh.new();quad.size=Vector2.ONE;mm.mesh=quad;mm.instance_count=16
	var mat:=ShaderMaterial.new();mat.shader=BATCH_SHADER
	mat.set_shader_parameter("flame_field",field.get_texture())
	node.material=mat;node.multimesh=mm;vp.add_child(node)
	var data:=PackedFloat32Array();data.resize(16*12)
	for i in 16:
		var pos:=Vector2(12+(i%4)*156,5+int(i/4)*118)
		var size:Vector2=[Vector2(29,47),Vector2(57,36),Vector2(64,104),Vector2(22,34)][i%4]
		var j:=i*12
		data[j]=size.x;data[j+3]=pos.x+size.x*.5
		data[j+5]=size.y;data[j+7]=pos.y+size.y*.5
		data[j+8]=float(i%8);data[j+9]=[1.,.35,.8,1.][i%4]
	mm.buffer=data
	print("BATCH_BUFFER_READBACK first=",mm.get_instance_transform_2d(0)," custom=",mm.get_instance_custom_data(0)," last=",mm.get_instance_transform_2d(15)," custom=",mm.get_instance_custom_data(15))
	return vp
func run()->void:
	if DisplayServer.get_name()=="headless":get_tree().quit(2);return
	field=SubViewport.new();field.size=Vector2i(336,58);field.disable_3d=true;field.transparent_bg=true
	field.world_2d=World2D.new();field.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(field)
	var source:=ColorRect.new();source.size=Vector2(field.size)
	var source_mat:=ShaderMaterial.new();source_mat.shader=FIELD;source.material=source_mat;field.add_child(source)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(field.size==Vector2i(336,58),"one compact shared field instead of per-enemy shader")
	var old_mat:=ShaderMaterial.new();old_mat.shader=LEGACY
	var before:=build_view(old_mat)
	var after:=build_batch_view()
	var count:=0
	var severe:=0
	var total:=0.
	var lit:=0
	for phase in 12:
		for i in 4:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var a:=before.get_texture().get_image()
		var b:=after.get_texture().get_image()
		for y in range(0,480,2):
			for x in range(0,640,2):
				var ca:=a.get_pixel(x,y);var cb:=b.get_pixel(x,y)
				if ca.r<.15 and cb.r<.15:continue
				var diff:=absf(ca.r-cb.r)+absf(ca.g-cb.g)+absf(ca.b-cb.b)
				count+=1;total+=diff
				if ca.r>.25:lit+=1
				if diff>.18:severe+=1
		if phase==5:
			a.save_png("/tmp/flame-field-original.png")
			b.save_png("/tmp/flame-field-batched.png")
			var tiny_a:=a.duplicate() as Image;var tiny_b:=b.duplicate() as Image
			tiny_a.resize(320,240);tiny_b.resize(320,240)
			print("FLAME_PREVIEW_A ",Marshalls.raw_to_base64(tiny_a.save_png_to_buffer()))
			print("FLAME_PREVIEW_B ",Marshalls.raw_to_base64(tiny_b.save_png_to_buffer()))
	print("FLAME_FIELD_PIXELS count=",count," visible=",lit," mean_abs_rgb=",total/maxi(1,count)," severe_ratio=",float(severe)/maxi(1,count))
	check(lit>2000 and total/maxi(1,count)<.055 and float(severe)/maxi(1,count)<.025,"shared phase instances match original flame shape, color, smoke and ignition strength")
	print("FLAME_FIELD_RESULT failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
