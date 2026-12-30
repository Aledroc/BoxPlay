extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failed:=false
var dest:String
func _ready()->void:_run.call_deferred()
func ck(ok:bool,msg:String)->void:
	print("POSTAL ",msg," ok=",ok)
	if not ok:failed=true
func press_e(w:MissionWorld)->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
func capture(w:MissionWorld,job:RefCounted,p:PlayerEntity,name:String)->void:
	if "--capture" not in OS.get_cmdline_user_args():return
	w.camera.global_position=job.zone+Vector2(0,-12);w.camera.zoom=Vector2(.86,.86);w.camera.reset_smoothing();w.camera.force_update_scroll()
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	w._refresh_side_intel();w._apply_side_rows();w._update_hud(1.);w._update_minimap(1.);w._update_dispatch_prompt(p);w._markers.queue_redraw()
	for i in 12:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	ck(img!=null and not img.is_empty() and img.save_png(dest+"/"+name+".png")==OK,"actual GL "+name)
func _run()->void:
	dest=OS.get_environment("POSTAL_OUTPUT")
	if dest.is_empty():dest="/tmp/postal-qa"
	DirAccess.make_dir_recursive_absolute(dest)
	# Scenario 1: regional-only deterministic summary/full agreement, actual authored site.
	for seed in [3,22,777]:
		ck("side_postal" not in MissionGenerator.generate_summary(seed,2).side_types,"Delta-9 unchanged "+str(seed))
	var seed_value:=-1
	var chosen:Dictionary={}
	for raw_seed in range(1,21):
		var seed:=SovietFaction.mark_seed(raw_seed,true)
		var summary:=MissionGenerator.generate_summary(seed,2)
		if "side_postal" not in summary.side_types:continue
		var plan:=MissionGenerator.generate(seed,2)
		for entry in plan.side_objectives:
			if entry.id!="side_postal":continue
			var site:Dictionary=plan.mission_side_sites.get(entry.index,{})
			if site.get("parcel_points",[]).size()==4:
				seed_value=seed;chosen=entry
				ck(summary.side_types==plan.side_types,"summary/full same seeded types")
				ck(site.parts.size()==4 and site.access_path.size()>=2,"four physical postal site structures and trail")
				break
		if seed_value>=0:break
	ck(seed_value>=0,"regional postal site appears")
	if seed_value<0:get_tree().quit(1);return
	print("POSTAL_SEED ",seed_value)
	# Scenario 2: real mission scene, actual E path, one bag at a time, reward extraction.
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=2
	add_child(w);await get_tree().process_frame;await get_tree().process_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var p:=w._get_local_player();p.set_physics_process(false)
	if p.airlift_active:p.finish_airlift()
	p.input_locked=false
	var job:RefCounted
	for j in w.side_jobs:
		if j.id=="side_postal":job=j;break
	if job==null:get_tree().quit(1);return
	for i in 30:
		job.tick(.5)
		if job.ready:break
		await get_tree().physics_frame
	ck(job.ready and job.authored_site,"actual site ready")
	for point in [job.zone]+job.points+job.bins:ck(w.archive_relay_reachable(w.landing_pos,point),"walkable physical point")
	var site:Dictionary=w.plan.mission_side_sites.get(chosen.index,{})
	for part in site.parts:ck(not w.is_spawn_pos_walkable(part.pos,0.),"physical obstruction "+str(part.role))
	p.global_position=job.zone;press_e(w)
	ck(job.stage==1 and job.markers[0].visible and job.markers[1].visible and not is_instance_valid(w._field_terminal),"E opens actual registry and two visible bags")
	await capture(w,job,p,"postal_open")
	p.global_position=job.points[1];press_e(w)
	ck(job.ownership[1]==p.player_index and p.carrying_cargo and p.cargo_texture==job.BAG_ART[1],"pick up blue bag via E")
	p.global_position=job.bins[0];job.tick(.1)
	ck(job.ownership[1]==p.player_index and not job.done,"wrong bin does not accept")
	job.put_down(p)
	ck(job.ownership[1]==0 and not p.carrying_cargo and job.markers[1].visible,"actual drop recoverable")
	p.global_position=job.points[1];press_e(w);p.global_position=job.bins[1];job.tick(.1)
	ck(job.ownership[1]==5 and not p.carrying_cargo and job.markers[1].visible,"blue bag physically delivered")
	p.global_position=job.points[0];press_e(w);p.global_position=job.bins[0];job.tick(.1)
	ck(job.stage==2 and job.count()==2 and not job.done and not p.carrying_cargo,"both bags delivered, seal still required")
	p.global_position=job.zone;press_e(w)
	var awards:Array=w._trophies.filter(func(t):return is_instance_valid(t) and t.trophy_id=="postal_receipt_%d"%job.site_index)
	ck(job.done and job.desk.texture==job.DESK_SEALED and awards.size()==1 and not job.perform_physical(3,p),"one actual pickup and sealed desk after E, duplicate rejected")
	await capture(w,job,p,"postal_sealed")
	if awards.size()==1:
		p.global_position=awards[0].global_position;press_e(w)
		ck(int(p.carried_trophies.get("intel",0))==1,"actual trophy pickup via E")
	w._evacuated_slots.clear();var before:=w.build_mission_summary(true,false)
	w._evacuated_slots.append(p.player_index);var after:=w.build_mission_summary(true,false)
	ck(int(before.xp_breakdown.side_bonus)==0 and int(after.xp_breakdown.side_bonus)==job.bonus_xp,"XP only at evacuation")
	print("POSTAL_SOLO_RESULT failed=",failed)
	get_tree().quit(1 if failed else 0)
