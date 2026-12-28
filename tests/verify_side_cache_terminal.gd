extends Node
## Real physical cache actions, independent pickups and native map guidance.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PHYSICAL_CACHE ",label," ok=",ok)
	if not ok:failures+=1
func press_e(world:MissionWorld)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_E;event.pressed=true
	world._input(event)
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		for entry in MissionGenerator.generate(seed,2).side_objectives:
			if entry.id=="side_cache":seed_value=seed;break
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world)
	var limit:=Time.get_ticks_msec()+30000
	while world.phase!="station" and Time.get_ticks_msec()<limit:await get_tree().process_frame
	if world.phase!="station":get_tree().quit(1);return
	world.set_process(false);world.set_physics_process(false)
	var job:RefCounted
	var index:=-1
	for j in world.side_jobs.size():
		if world.side_jobs[j].id=="side_cache":job=world.side_jobs[j];index=j;break
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	p.global_position=job.zone+Vector2(200,190);job.tick(4.1)
	check(not world._perform_archive_action(p,index*4) and job.flags==0,"distant request rejected")
	p.global_position=job.zone;job.tick(4.1)
	check(is_zero_approx(job.elapsed) and job.field_terminal_offer().is_empty(),"walking by neither opens nor shows generic puzzle")
	world._update_dispatch_prompt(p)
	check(world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("[E] ОТКРЫТЬ СХРОН"),"native readable chest action")
	press_e(world)
	check(bool(job.state.get("cache_terminal_started",false)) and not p.input_locked and not world._perform_archive_action(p,index*4),"physical E starts once")
	p.global_position=job.zone+Vector2(170,170);job.tick(2.0)
	check(job.chest.texture==job.CHEST_ART[1] and job.background_processing(),"opening half art and automatic processing while away")
	job.tick(2.1)
	check(job.flags==1 and job.parcels[0].visible and job.parcels[1].visible and not job.background_processing(),"both parcels physically revealed")
	p.global_position=job.points[1];job.tick(.1)
	check(job.count()==0 and job.map_guidance(p.global_position).pos==job.points[1],"no proximity grant, nearest remaining parcel")
	world._refresh_side_intel();world._update_minimap(1.);world._update_dispatch_prompt(p)
	check(world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("[E] ЗАБРАТЬ ПАКЕТ"),"native parcel action")
	if "--capture" in OS.get_cmdline_user_args():
		world.camera.global_position=job.zone+Vector2(0,20);world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._markers.queue_redraw()
		for i in 6:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bl-cache/capture.png")
	press_e(world)
	check(job.count()==1 and not job.done and not job.parcels[1].visible and job.parcels[0].visible and not world._perform_archive_action(p,index*4+2),"right first, duplicate rejected")
	var record:PackedByteArray=job.pack()
	job.unpack(record)
	check(job.count()==1 and not job.parcels[1].visible and job.parcels[0].visible,"compact authoritative snapshot restores correct art")
	p.global_position=job.points[0];press_e(world);world._apply_side_rows()
	check(job.done and job.count()==2 and world._side_bonus()==job.bonus_xp and not world._finished and job.rings().is_empty(),"second parcel completes exactly once")
	world.queue_free();await get_tree().process_frame
	print("PHYSICAL_CACHE_RESULT failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
