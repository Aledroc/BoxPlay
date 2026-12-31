extends Node
const BURN:=preload("res://effects/actor_burn.gd")
const LEGACY:=preload("res://tests/fixtures/crowd_actor_flame_legacy.gdshader")
var failures:=0
func _ready()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("FLAME_ATLAS ",label," ok=",ok)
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
		rect.set_instance_shader_parameter("fire_seed",float(i)*2.37)
		rect.set_instance_shader_parameter("strength",[1.,.35,.8,1.][i%4])
	return vp
func run()->void:
	if DisplayServer.get_name()=="headless":get_tree().quit(2);return
	var started:=Time.get_ticks_usec()
	BURN.prewarm(self)
	for i in 90:
		if BURN._atlas_ready:break
		await get_tree().process_frame
	check(BURN._atlas_ready and is_instance_valid(BURN._atlas_view),"one completed atlas, not an empty fallback")
	if not BURN._atlas_ready:get_tree().quit(1);return
	print("FLAME_ATLAS_BAKE wall_us=",Time.get_ticks_usec()-started," size=",BURN._atlas_view.size)
	var preserved:=BURN._atlas_view
	BURN.prewarm(self)
	check(BURN._atlas_view==preserved and BURN._atlas_view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"exactly one immutable GPU atlas, no recurring render")
	var old_mat:=ShaderMaterial.new();old_mat.shader=LEGACY
	var before:=build_view(old_mat)
	var after:=build_view(BURN._crowd_mat)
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
			a.save_png("/tmp/flame-atlas-original.png")
			b.save_png("/tmp/flame-atlas-cached.png")
	print("FLAME_ATLAS_PIXELS count=",count," visible=",lit," mean_abs_rgb=",total/maxi(1,count)," severe_ratio=",float(severe)/maxi(1,count))
	check(lit>2000 and total/maxi(1,count)<.055 and float(severe)/maxi(1,count)<.025,"same flame shapes, color, smoke and ignition strength at native and enlarged size")
	print("FLAME_ATLAS_RESULT failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
