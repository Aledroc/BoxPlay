extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failed:=false
func _ready()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
	print("DRYING ",msg," ok=",ok)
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
	var dest:=OS.get_environment("DRYING_OUTPUT")
	DirAccess.make_dir_recursive_absolute(dest)
	ck(img!=null and not img.is_empty() and img.save_png(dest+"/"+name+".png")==OK,"actual scene "+name)
static func regional_seed()->int:
	for raw_seed in range(1,35):
		var seed:=FactionRegistry.mark_seed(raw_seed,VietnamFaction.ID)
		if "side_delta_drying" not in MissionGenerator.generate_summary(seed,2).side_types:continue
		var plan:=MissionGenerator.generate(seed,2)
		if plan.side_objectives.any(func(entry):return entry.id=="side_delta_drying" and plan.mission_side_sites.get(entry.index,{}).get("parcel_points",[]).size()==3):return seed
	return -1
func run()->void:
	# Scenario 1: regional catalogue, actual generated physical site.
	var seed_value:=regional_seed()
	ck(seed_value>=0,"authored Delta side site appears")
	if seed_value<0:get_tree().quit(1);return
	var raw:=seed_value&0xffffffff
	ck("side_delta_drying" not in MissionGenerator.generate_summary(raw,2).side_types and "side_delta_drying" not in MissionGenerator.generate_summary(SovietFaction.mark_seed(raw,true),2).side_types,"other factions no Delta job")
	var plan:=MissionGenerator.generate(seed_value,2)
	ck(MissionGenerator.generate_summary(seed_value,2).side_types==plan.side_types,"summary/full agree")
	var entry:Dictionary
	for row in plan.side_objectives:
		if row.id=="side_delta_drying":entry=row;break
	var site:Dictionary=plan.mission_side_sites.get(entry.index,{})
	ck(site.parts.size()==3 and site.parcel_points.size()==3,"separate real physical site and two trays")
	# Scenario 2: actual E interaction, independent clocks and one reward.
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=2;add_child(w)
	for i in 8:await get_tree().process_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var p:=w._get_local_player();p.set_physics_process(false)
	if p.airlift_active:p.finish_airlift()
	p.input_locked=false
	var job:RefCounted
	for j in w.side_jobs:
		if j.id=="side_delta_drying":job=j;break
	if job==null:get_tree().quit(1);return
	for i in 40:
		job.tick(.5)
		if job.ready:break
		await get_tree().physics_frame
	ck(job.ready and job.authored_site,"native site ready")
	if not job.ready:get_tree().quit(1);return
	p.global_position=job.points[0];press_e(w)
	p.global_position=job.points[1];press_e(w)
	ck(job.phases==[1,1] and not is_instance_valid(w._field_terminal),"two independent E starts, no menu")
	p.global_position=job.points[2];press_e(w);ck(not job.done,"can't claim early")
	await capture(w,job,p,"drying_started")
	job.tick(5.1);ck(job.phases==[2,1],"different clocks complete independently")
	p.global_position=job.points[0];press_e(w);job.tick(2.1)
	ck(job.phases==[3,2],"first turned while second finishes")
	p.global_position=job.points[1];press_e(w);p.global_position=job.points[2];job.tick(8.)
	ck(job.phases==[4,4],"background finishes while away")
	await capture(w,job,p,"drying_ready")
	for i in 2:
		p.global_position=job.points[i];press_e(w)
	p.global_position=job.points[2];press_e(w)
	var awards:Array=w._trophies.filter(func(t):return is_instance_valid(t) and t.trophy_id=="delta_sample_%d"%job.site_index)
	ck(job.done and job.phases==[5,5] and awards.size()==1 and not job.perform_physical(2,p),"one journal reward, repeat rejected")
	w._evacuated_slots.clear();var before:=w.build_mission_summary(true,false);w._evacuated_slots.append(p.player_index);var after:=w.build_mission_summary(true,false)
	ck(int(before.xp_breakdown.side_bonus)==0 and int(after.xp_breakdown.side_bonus)==job.bonus_xp,"XP only at evacuation")
	await capture(w,job,p,"drying_done")
	print("DRYING_RESULT failed=",failed)
	get_tree().quit(1 if failed else 0)
