extends Node
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
var world:MissionWorld
var failures:=0
func frames(n:int=4)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func check(ok:bool,label:String)->void:
	print("MEDICAL_CAMP ",label," ok=",ok)
	if not ok:failures+=1
func press_e()->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;world._input(e)
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	var level_value:=4
	if "--compact" in OS.get_cmdline_user_args():seed_value=431;level_value=10
	else:
		for level in [4,5,8]:
			var found:=false
			for seed in range(1,81):
				if not "side_medical_camp" in MissionGenerator.generate_summary(seed,level).side_types:continue
				var plan:=MissionGenerator.generate(seed,level)
				for entry in plan.side_objectives:
					if entry.id!="side_medical_camp":continue
					var site:Dictionary=plan.mission_side_sites.get(entry.index,{})
					if site.is_empty():continue
					found=site.parcel_points.size()==3 and site.has("reception_center")
					print("MEDICAL_SITE_PLAN seed=",seed," level=",level," ok=",found)
					if found and level==4:seed_value=seed
					if found:break
				if found:break
			if not found:get_tree().quit(1);return
	world=load("res://world/missions/mission_world.tscn").instantiate();world.mission_seed=seed_value;world.difficulty_index=level_value;add_child(world)
	var start:=Time.get_ticks_msec()
	while world.phase=="landing" and Time.get_ticks_msec()-start<60000:await get_tree().process_frame
	await frames(12)
	var camp:RefCounted
	for job in world.side_jobs:
		if job.id=="side_medical_camp":camp=job;break
	if not is_instance_valid(camp):check(false,"generated");get_tree().quit(1);return
	var summary:=MissionGenerator.generate_summary(seed_value,level_value)
	var entry:Dictionary={}
	for candidate in world.plan.side_objectives:
		if candidate.id=="side_medical_camp" and Vector2(candidate.pos)==camp.zone:entry=candidate;break
	var site:Dictionary=world.plan.mission_side_sites.get(entry.get("index",-1),{})
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var routes:bool=site.has("reception_center") and camp.points==site.parcel_points.slice(0,2) and camp.desk_pos==site.parcel_points[2] and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.))
	for p in [camp.search_position(0),camp.search_position(1),camp.desk_pos]:
		var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,p,true)
		var valid:bool=world.is_spawn_pos_walkable(p,8.) and path.size()>1 and Vector2(path[-1]).distance_to(p)<3.
		print("MEDICAL_WARD_ROUTE pos=",p," valid=",valid," path=",path.size())
		routes=routes and valid
	if not routes:print("MEDICAL_SITE_ROUTE failed");get_tree().quit(1);return
	var transfer:=NavigationServer2D.map_get_path(nav,camp.search_position(0),camp.desk_pos,true)
	check(summary.side_objective_count==world.side_jobs.size() and routes and world._side_bonus()==0 and world.current_room._site_trails.has(site.reception_path) and transfer.size()>1 and Vector2(transfer[-1]).distance_to(camp.desk_pos)<3.,"generated two departments, accessible, optional")
	check(not camp.stock_available() and camp.stock_left==0 and camp.aid_rolls.all(func(roll):return not roll.visible),"no stock before actual restoration")
	var player:=world._get_local_player();world.set_process(false);world.set_physics_process(false);player.set_physics_process(false)
	player.global_position=camp.search_position(0)+Vector2(12.,18.)
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	world.camera.zoom=Vector2(.90,.90);world.camera.global_position=Vector2(site.ward_center).lerp(Vector2(site.reception_center),.5)+Vector2(0,-25);world.camera.reset_physics_interpolation();world.camera.force_update_scroll()
	var roof:Sprite2D
	for node in world.get_children():
		if node.has_meta("medical_ward_roof"):roof=node;break
	await get_tree().create_timer(.35).timeout
	check(is_instance_valid(roof) and roof.modulate.a<.05,"roof fades locally at the ward entrance")
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-medical-site/capture.png")
	player.global_position=Vector2(site.ward_center)+Vector2(0,205.)
	await get_tree().create_timer(.35).timeout
	check(is_instance_valid(roof) and roof.modulate.a>.95,"roof returns when leaving")
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-medical-ward/roof.png")
	camp.tick(8.);var not_near:bool=camp.count()==0
	# Walking through the bed cannot gain progress. E deliberately reveals
	# the record; another nearby E collects it. A duplicate old action
	# cannot skip the exposed state.
	player.global_position=camp.search_position(0);camp.tick(8.)
	var passive:bool=camp.search_step(0)==0 and not camp.found_papers[0].visible
	press_e()
	var revealed:bool=camp.search_step(0)==1 and camp.found_papers[0].visible and camp.count()==0
	var token:=world.side_jobs.find(camp)*4
	var stale:bool=not world._perform_medical_search(player,token)
	press_e()
	var first:bool=camp.count()==1 and not camp.found_papers[0].visible and camp.filed_papers[0].visible
	player.global_position=camp.search_position(1);press_e()
	var pending_paper:bool=camp.search_step(1)==1 and camp.found_papers[1].visible and camp.count()==1
	var saved_search:PackedByteArray=camp.pack()
	camp.unpack(PackedByteArray([0,0,0,0]));camp.unpack(saved_search)
	var restored:bool=camp.search_step(0)==2 and camp.search_step(1)==1 and camp.filed_papers[0].visible and camp.found_papers[1].visible
	world._refresh_side_intel();world._update_minimap(1.);world._update_dispatch_prompt(player);world._markers.queue_redraw()
	var prompt:bool=world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("ВЗЯТЬ ЛИСТ")
	if OS.get_cmdline_user_args().has("--capture"):
		await frames(3);await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-medical-search.png")
	press_e()
	var both:bool=camp.count()==2 and camp.stage==1 and not camp.done and camp.filed_papers[1].visible
	player.global_position=camp.desk_pos;camp.tick(10.)
	var reception_roof:Sprite2D
	for node in world.get_children():
		if node.has_meta("medical_reception_roof"):reception_roof=node;break
	await get_tree().create_timer(.35).timeout
	check(is_instance_valid(reception_roof) and reception_roof.modulate.a<.05,"reception opens for its own actual visitor")
	var blocked:bool=not camp.done and camp.final_elapsed==0.
	var opened:bool=world._open_field_terminal(player)
	if not opened:check(false,"terminal opened");get_tree().quit(1);return
	var panel:Control=world._field_terminal
	if OS.get_cmdline_user_args().has("--capture"):
		await frames(2);await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-medical-terminal.png")
	panel.command("confirm")
	var audit_wrong:bool=panel.visible and not bool(camp.state.get("record_sorted",false))
	var audit_solved:bool=AUDIT.solve(panel,true)
	var unlocked:bool=audit_wrong and audit_solved and not player.input_locked and not panel.visible and bool(camp.state.record_sorted)
	camp.tick(1.0);var waited:bool=not camp.done
	camp.tick(2.1)
	check(not_near and passive and revealed and stale and first and pending_paper and restored and prompt and both and blocked and unlocked and waited and camp.done and world._side_bonus()==camp.bonus_xp,"explicit E search, take, restore, real panel and award once")
	var idx:=world.side_jobs.find(camp)
	player.global_position=camp.desk_pos+Vector2(12.,18.)
	player.medkits=PlayerEntity.MAX_MEDKITS
	check(camp.stock_left==3 and camp.stock_available() and camp.aid_rolls.all(func(roll):return roll.visible),"finite stash appears only on actual completed archive")
	world._refresh_side_intel();world._update_minimap(1.)
	world._hud.set_tracked_side(idx);world._update_dispatch_prompt(player)
	check(world._hud.tracked_side().get("resource_available",false) and int(world._hud.tracked_side().get("resource_count",0))==3,"completed real resource remains selectable on map")
	check(world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("АПТЕЧКИ ПОЛНЫ") and not world._perform_medical_stock(player,idx*4+3),"full inventory never wastes stock")
	player.medkits=PlayerEntity.MAX_MEDKITS-2
	player.health=player.max_health*.6
	var before_hp:=player.health
	player.global_position=camp.zone+Vector2(250.,250.)
	check(not world._perform_medical_stock(player,idx*4+3) and camp.stock_left==3,"distant request rejected")
	player.global_position=camp.desk_pos+Vector2(12.,18.);world._update_dispatch_prompt(player)
	check(world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("[E] АПТЕЧКА"),"local E and remaining stock visible")
	if OS.get_cmdline_user_args().has("--capture"):
		world.camera.zoom=Vector2(.94,.94);world.camera.global_position=camp.zone+Vector2(0,-25);world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._markers.queue_redraw();await frames(2);await RenderingServer.frame_post_draw
		var dest:=OS.get_environment("BL_CROWD_CAPTURE")
		get_viewport().get_texture().get_image().save_png(dest if not dest.is_empty() else "/tmp/lotus-medical-after.png")
	press_e()
	check(camp.stock_left==2 and player.medkits==PlayerEntity.MAX_MEDKITS-1 and is_equal_approx(player.health,before_hp) and not camp.aid_rolls[2].visible,"one actual E gives one standard medkit, no direct healing")
	check(not world._perform_medical_stock(player,idx*4+3) and camp.stock_left==2,"stale request rejected even with free inventory slot")
	var stock_record:PackedByteArray=camp.pack()
	camp.unpack(PackedByteArray([0,0,0,0]));camp.unpack(stock_record)
	check(camp.stock_left==2 and camp.aid_rolls[0].visible and camp.aid_rolls[1].visible and not camp.aid_rolls[2].visible,"packed shared stock restores exact remainder")
	press_e()
	var helper:=world._spawn_player_for_slot(2);helper.set_physics_process(false);helper.input_locked=false;helper.medkits=PlayerEntity.MAX_MEDKITS-1;helper.global_position=camp.desk_pos
	check(world._perform_medical_stock(helper,idx*4+1),"second operative receives last shared kit")
	world._update_minimap(1.)
	check(camp.stock_left==0 and camp.done and not camp.stock_available() and not camp.aid_rolls.any(func(roll):return roll.visible) and world._hud.tracked_side_index==-1 and world._side_bonus()==camp.bonus_xp,"depleted stock stays exhausted, removes route, reward not duplicated")
	var record:PackedByteArray=camp.pack();camp.unpack(PackedByteArray([0,0,0,0]));var pending:bool=not camp.done and world._side_bonus()==0
	for obj in world.objectives:obj.done=true
	world._complete_station();var free_exit:=world.phase=="extraction"
	camp.unpack(record)
	check(pending and free_exit and camp.done and camp.desk.texture==camp.OPEN_DESK,"unfinished doesn't block extraction, completion art restored")
	print("MEDICAL_CAMP_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
