extends Node2D
# Calls the existing landing-visual entry point; no damage or AI.
var failures:=0
var frame:=0
var last_frame:=0
var samples:Array[float]=[]
var splat:BloodSplatEffect
var arena:Node2D
var baseline:=false
var capture:=false
func check(ok:bool,label:String)->void:
	print("GROUND_BATCH ",label," ok=",ok)
	if not ok:failures+=1
func _ready()->void:
	seed(168)
	baseline=OS.get_cmdline_user_args().has("--baseline")
	capture=OS.get_cmdline_user_args().has("--capture")
	arena=Node2D.new();arena.name="Arena";add_child(arena)
	splat=BloodSplatEffect.new();splat.leave_decal=false;arena.add_child(splat);splat.set_process(false);splat.hide()
	last_frame=Time.get_ticks_usec()
func _process(_delta:float)->void:
	frame+=1
	if frame<=120 and frame%3==1:
		for i in 4:
			splat._landed=0
			splat.floor_point=Vector2(40+(frame*17+i*119)%720,35+(frame*13+i*83)%500)
			splat._land({"start_vel":Vector2.ZERO,"lifetime":.35,"size":8.+float(i)*.8})
	var now:=Time.get_ticks_usec()
	if frame>30 and frame<=150:samples.append(float(now-last_frame)/1000.)
	last_frame=now
	if frame==151:
		set_process(false)
		samples.sort()
		var batch:=arena.get_node_or_null("BloodGroundMarks")
		print("GROUND_BATCH_PROFILE baseline=",baseline," median_ms=",samples[samples.size()/2]," p95_ms=",samples[int(samples.size()*.95)]," scene_children=",arena.get_child_count()," legacy_decals=",get_tree().get_node_count_in_group("blood_spot_decals")," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		if capture:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/bl-blood-spots-"+("before" if baseline else "after")+".png")
		if baseline:get_tree().quit();return
		check(is_instance_valid(batch) and arena.get_child_count()==2 and get_tree().get_node_count_in_group("blood_spot_decals")==0,"one scene-local visual canvas instead of per-mark nodes")
		if not is_instance_valid(batch):get_tree().quit(1);return
		check(batch._marks.size()<=batch.MAX_MARKS+batch.MAX_RETIRING and batch._marks.size()>0 and batch.z_index<-5,"bounded marks under all shoes")
		# Force saturation in one frame; retain the oldest visible mark
		# instead of immediately deleting it at the active limit.
		batch._marks.clear();batch._clock=0.
		for i in batch.MAX_MARKS+batch.MAX_RETIRING+8:
			batch.add_mark(Vector2(50+i*3,90.),5.,Color("631513cd"))
		var first:Dictionary=batch._marks[0]
		check(batch._marks.size()==batch.MAX_MARKS+batch.MAX_RETIRING and float(first.retire_at)>=0. and batch.mark_opacity(first,0.)==1. and batch.mark_opacity(first,.15)<1. and batch.mark_opacity(first,.15)>0.,"saturation retires gradually and never overallocates")
		batch.set_process(false)
		batch._clock=.4;batch._update_marks()
		check(batch._marks.size()==batch.MAX_MARKS,"retired marks reclaimed after fade")
		batch._clock=22.;batch._update_marks()
		check(batch._marks.is_empty(),"ordinary lifetime and fade remove remaining marks")
		arena.queue_free()
		await get_tree().process_frame
		check(not is_instance_valid(batch),"scene teardown frees batch")
		print("GROUND_BATCH_RESULT failures=",failures)
		get_tree().quit(1 if failures else 0)
