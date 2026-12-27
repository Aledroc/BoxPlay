extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("SIDE_FIELD ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		var data:=MissionGenerator.generate(seed,2)
		for entry in data.side_objectives:
			if entry.id=="side_sam":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"actual procedural field diary")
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
		if world.side_jobs[i].id=="side_sam":job=world.side_jobs[i];index=i;break
	check(job!=null and world._hud.optional_rows.has(index),"actual optional field diary row")
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.global_position=job.zone+Vector2(220,220)
	world._tick_side_objectives(.5)
	check(job.ready and job.post.visible and job.desk.visible and not job.book.visible,"weather placard and archive table, book hidden")
	var nav_ok:=true
	for point in [job.zone,job.receiver_pos,job.book_pos]:
		var nav:RID=world.current_room.nav_region.get_navigation_map()
		var route:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
		var walk:bool=world.rescue_point_walkable(point)
		var dist:=route[-1].distance_to(point) if route.size()>0 else INF
		print("SIDE_FIELD_NAV ",point," walk=",walk," route=",route.size()," end_dist=",dist)
		nav_ok=nav_ok and walk and route.size()>1 and dist<3.
	check(nav_ok and job.zone.distance_to(job.receiver_pos)>85.,"real connected source and separate archive desk")
	print("SIDE_FIELD_POS ",job.zone," ",job.book_pos," ",job.receiver_pos)
	p.global_position=job.zone;world._tick_side_objectives(2.)
	p.global_position+=Vector2(220,180);world._tick_side_objectives(4.)
	check(job.stage==0 and job.elapsed==2.,"field reading pauses")
	p.global_position=job.zone;world._tick_side_objectives(2.)
	check(job.stage==1 and job.book.visible and not p.carrying_cargo,"book revealed only after archive reading")
	p.global_position=job.book_pos;world._tick_side_objectives(.1)
	check(job.carrier==p and p.carrying_cargo and not p.carrying_shell and p.cargo_texture.resource_path.ends_with("side_field_diary.svg") and not job.book.visible,"real ordinary cargo pickup with exact held art")
	check(job.pin()==job.receiver_pos,"map follows actual delivery target")
	p.global_position+=Vector2(15,9)
	var event:=InputEventKey.new();event.keycode=KEY_G;event.pressed=true
	world._unhandled_input(event)
	check(not p.carrying_cargo and job.carrier_slot==0 and job.book.visible,"actual G puts ordinary diary down")
	world._tick_side_objectives(.1)
	check(not p.carrying_cargo and job.book.visible,"no instant re-pick after drop")
	var drop:Vector2=job.book_pos
	p.global_position=drop+Vector2(80,0);world._tick_side_objectives(.1)
	p.global_position=drop;world._tick_side_objectives(.1)
	check(p.carrying_cargo and job.carrier==p,"ordinary diary can be picked up again")
	p.global_position=job.receiver_pos;world._tick_side_objectives(.1)
	check(job.stage==2 and not job.done and not p.carrying_cargo and job.book.visible,"actual delivery releases held item, review remains")
	world._tick_side_objectives(1.)
	p.global_position+=Vector2(200,150);world._tick_side_objectives(4.)
	check(job.elapsed==1. and job.stage==2,"review pauses")
	p.global_position=job.receiver_pos;world._tick_side_objectives(1.);world._apply_side_rows()
	check(job.done and job.stage==3 and job.rings().is_empty() and world._hud.optional_rows[index].done,"confirmed receipt and independent HUD")
	check(job.desk.texture.resource_path.ends_with("side_field_receiver_checked.svg") and job.book.visible,"accepted diary remains on desk")
	check(world._hud._total==world.objectives.size() and not world._finished,"main mission unaffected")
	world._evacuated_slots.clear()
	var no_evac:=world.build_mission_summary(true,false)
	check(int(no_evac.xp_breakdown.side_bonus)==0,"no XP without evacuation")
	world._evacuated_slots.append(p.player_index)
	var fail:=world.build_mission_summary(false,false)
	check(int(fail.xp_breakdown.side_bonus)==0,"no XP on failed mission")
	var success:=world.build_mission_summary(true,false)
	check(int(success.xp_breakdown.side_bonus)==200 and int(success.side_bonus_total)==200,"200 XP for evacuated success")
	for name in ["side_field_diary","side_field_post","side_field_receiver_idle","side_field_receiver_checked"]:
		var art:=load("res://assets/missions/"+name+".svg") as Texture2D;var img:=art.get_image()
		check(img.get_used_rect().position.x>0 and img.get_used_rect().position.y>0 and img.get_used_rect().end.x<img.get_width() and img.get_used_rect().end.y<img.get_height(),"native alpha margins "+name)
		img.save_png("../side04/"+name+"-native.png")
	print("SIDE_FIELD_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
