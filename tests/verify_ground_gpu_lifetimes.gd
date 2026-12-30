extends Node2D
const Batch:=preload("res://effects/blood_ground_marks.gd")
var batch:Node2D
var reference:Node2D
var failures:=0
var comparisons:=0
var visible_pixels:=0
func _ready()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("GROUND_GPU ",label," ok=",ok)
	if not ok:failures+=1
func capture()->Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()
func run()->void:
	seed(168)
	batch=Batch.new();add_child(batch)
	reference=Node2D.new();reference.z_index=-6;add_child(reference)
	reference.draw.connect(func():
		var mesh:Array=batch._build_mesh()
		if not mesh[1].is_empty():RenderingServer.canvas_item_add_triangle_array(reference.get_canvas_item(),mesh[1],mesh[0],mesh[2]))
	reference.hide()
	batch._clock=0.
	for i in 40:batch.add_mark(Vector2(50+(i%10)*24,80+(i/10)*24),4.4+float(i%8),Color("631513cd"))
	batch._clock=1.0
	for i in 8:batch.add_mark(Vector2(120+i*5,170),5.,Color("631513cd"))
	batch.set_process(false)
	var total_error:=0.
	var severe:=0
	var total_pixels:=0
	for time in [1.,1.05,1.1,1.19,1.5,2.,2.15,2.4,17.99,18.05,19.5,21.5,24.]:
		batch._clock=time
		if time==2.:
			for i in 16:batch.add_mark(Vector2(120+i*3,170),5.,Color("631513cd"))
			batch.set_process(false)
		batch._update_marks()
		batch.show();reference.hide()
		var gpu:=await capture()
		batch.hide();reference.show();reference.queue_redraw()
		var cpu:=await capture()
		for y in range(60,210):
			for x in range(30,320):
				var a:=gpu.get_pixel(x,y);var b:=cpu.get_pixel(x,y)
				var error:=absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
				if b.r>.28 and b.g<.17:visible_pixels+=1
				if error>.18:severe+=1
				total_error+=error;total_pixels+=1
		comparisons+=1
	check(visible_pixels>2000 and total_error/maxi(1,total_pixels)<.012 and float(severe)/maxi(1,total_pixels)<.007,"real GL ground facets and painter order match CPU reference through all lifetimes")
	print("GROUND_GPU_PIXELS compared=",total_pixels," visible=",visible_pixels," mean_abs_rgb=",total_error/maxi(1,total_pixels)," severe=",severe," phases=",comparisons)
	batch.show();reference.hide();batch._clock=25.
	for i in 48:batch.add_mark(Vector2(50+(i%12)*18,80+int(i/12)*18),5.,Color("631513cd"))
	batch.set_process(false)
	await capture()
	var prior:int=batch._mesh_rebuilds
	var legacy_us:=0
	var gpu_us:=0
	for i in 600:
		batch._clock=25.+float(i%17)*.01
		var t:=Time.get_ticks_usec()
		batch._build_mesh()
		legacy_us+=Time.get_ticks_usec()-t
		t=Time.get_ticks_usec()
		batch._update_marks()
		gpu_us+=Time.get_ticks_usec()-t
	await capture()
	check(batch._mesh_rebuilds==prior,"600 animation updates do not rebuild immutable geometry")
	print("GROUND_GPU_CPU legacy_us=",legacy_us," uniform_us=",gpu_us," mesh_rebuilds=",batch._mesh_rebuilds-prior)
	print("GROUND_GPU_RESULT failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
