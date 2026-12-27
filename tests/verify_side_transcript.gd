extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("SIDE_TRANSCRIPT ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		var data:=MissionGenerator.generate(seed,2)
		for entry in data.side_objectives:
			if entry.id=="side_jammer":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"actual procedural fictional archive")
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2;world.field_terminals_enabled=false
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	await get_tree().create_timer(.25).timeout
	await get_tree().physics_frame;await get_tree().physics_frame
	var job:RefCounted
	var index:=-1
	for i in world.side_jobs.size():
		if world.side_jobs[i].id=="side_jammer":job=world.side_jobs[i];index=i;break
	check(job!=null and world._hud.optional_rows.has(index),"actual optional archive row")
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.global_position=job.zone+Vector2(220,220)
	world._tick_side_objectives(.5)
	check(job.ready and job.desk.visible and not job.markers[0].visible,"initial journal, symbol plaques hidden")
	var nav_ok:=true
	for point in [job.zone]+job.points:
		nav_ok=nav_ok and world.archive_relay_reachable(world.landing_pos,point)
	check(nav_ok and job.points.size()==3,"all four actual points are accessible")
	print("SIDE_TRANSCRIPT_POS ",job.zone," ",job.points," order=",job.order)
	p.global_position=job.zone;world._tick_side_objectives(1.)
	p.global_position+=Vector2(180,180);world._tick_side_objectives(4.)
	check(job.stage==0 and job.elapsed==1.,"journal pauses")
	p.global_position=job.zone;world._tick_side_objectives(1.)
	check(job.stage==1 and job.note.visible and job.markers[0].visible and job.markers[1].visible and job.markers[2].visible,"three different marks revealed")
	var wrong_idx:int=job.order[1];p.global_position=job.points[wrong_idx];world._tick_side_objectives(3.)
	check(job.cursor==0 and job.elapsed==0. and job.wrong==wrong_idx,"wrong symbol cannot advance")
	var idx:int=job.order[0];p.global_position=job.points[idx];world._tick_side_objectives(1.)
	p.global_position+=Vector2(200,150);world._tick_side_objectives(4.)
	check(job.cursor==0 and job.elapsed==1.,"correct progress retained outside circle")
	p.global_position=job.points[idx];world._tick_side_objectives(1.)
	check(job.cursor==1 and job.markers[idx].modulate!=Color.WHITE and job.pin()==job.points[job.order[1]],"first symbol accepted and map next")
	p.global_position=job.points[idx];world._tick_side_objectives(4.)
	check(job.cursor==1 and job.elapsed==0.,"cannot repeat prior symbol")
	for i in [1,2]:
		p.global_position=job.points[job.order[i]];world._tick_side_objectives(2.1)
		check(job.cursor==i+1,"confirmed ordered mark %d"%i)
	check(job.stage==2 and not job.done and job.pin()==job.zone and job.note.text.contains("✓"),"return to common ledger")
	p.global_position=job.zone;world._tick_side_objectives(1.5)
	p.global_position+=Vector2(200,150);world._tick_side_objectives(4.)
	check(job.elapsed==1.5 and job.stage==2,"return review pauses")
	p.global_position=job.zone;world._tick_side_objectives(1.5);world._apply_side_rows()
	check(job.done and job.stage==3 and job.rings().is_empty() and world._hud.optional_rows[index].done,"archive confirmed and optional row done")
	check(world._hud._total==world.objectives.size() and not world._finished,"primary missions unchanged")
	world._evacuated_slots.clear()
	var no_evac:=world.build_mission_summary(true,false)
	check(int(no_evac.xp_breakdown.side_bonus)==0,"no XP without evacuation")
	world._evacuated_slots.append(p.player_index)
	var fail:=world.build_mission_summary(false,false)
	check(int(fail.xp_breakdown.side_bonus)==0,"no XP on failed mission")
	var success:=world.build_mission_summary(true,false)
	check(int(success.xp_breakdown.side_bonus)==180 and int(success.side_bonus_total)==180,"180 XP for evacuated success")
	for name in ["side_transcript_desk","side_transcript_symbol_0","side_transcript_symbol_1","side_transcript_symbol_2"]:
		var art:=load("res://assets/missions/"+name+".svg") as Texture2D;var img:=art.get_image()
		check(img.get_used_rect().position.x>0 and img.get_used_rect().position.y>0 and img.get_used_rect().end.x<img.get_width() and img.get_used_rect().end.y<img.get_height(),"native alpha margins "+name)
		img.save_png("../side03/"+name+"-native.png")
	print("SIDE_TRANSCRIPT_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
