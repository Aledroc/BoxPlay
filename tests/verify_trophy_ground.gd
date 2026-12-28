extends Node
## Existing IDs/amounts, actual reachable ground after all terrain/roof art.
const GROUND:=preload("res://world/missions/trophy_ground_placement.gd")
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var good:=true
	var target_id:=""
	var old_pos:=Vector2.ZERO
	for pair in [[1,2],[22,5],[431,10]]:
		var plan:=MissionGenerator.generate(pair[0],pair[1])
		var raw:=MissionGenerator._generate_trophies(pair[0],pair[1],plan.landing_pos,plan.stations,plan.water_bodies,plan.rivers)
		var excluded:Array[Rect2]=plan.trophy_prop_exclusions
		var corrected:=0;var covered:=0
		var valid:bool=raw.size()==plan.trophies.size()
		for i in raw.size():
			var before:Dictionary=raw[i];var after:Dictionary=plan.trophies[i]
			valid=valid and before.id==after.id and before.type==after.type and GROUND.clear(plan,after.pos,excluded)
			if before.pos!=after.pos:
				corrected+=1
				if excluded.any(func(rect):return rect.has_point(before.pos)):
					covered+=1
					if pair[0]==1 and before.type=="dogtag":
						# Pick the known roof/old-location regression for real GL.
						target_id=str(after.id);old_pos=Vector2(before.pos)
		print("TROPHY_GROUND_PLAN seed=",pair[0]," level=",pair[1]," count=",raw.size()," corrected=",corrected," covered=",covered," ok=",valid)
		good=good and valid
	if not good or target_id.is_empty():get_tree().quit(1);return
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=1;w.difficulty_index=2;add_child(w)
	var deadline:=Time.get_ticks_msec()+30000
	while w.phase!="station" and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if w.phase!="station":get_tree().quit(1);return
	w.set_process(false);w.set_physics_process(false)
	for i in 60:
		if w._trophy_ground_ready:break
		await get_tree().physics_frame
	if not w._trophy_ground_ready:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
	var nav:RID=w.current_room.nav_region.get_navigation_map()
	var actual:=true;var t: TrophyPickup
	for entry in w.plan.trophies:
		var record:Dictionary=entry
		var pickup:TrophyPickup
		for candidate in w._trophies:
			if candidate.trophy_id==record.id:pickup=candidate;break
		if not is_instance_valid(pickup):actual=false;continue
		var point:=pickup.global_position
		var path:=NavigationServer2D.map_get_path(nav,w.landing_pos,point,true)
		var reachable:bool=point.distance_to(Vector2(record.pos))<=480. and not w.plan.trophy_prop_exclusions.any(func(rect):return rect.has_point(point)) and w.is_spawn_pos_walkable(point,0.) and path.size()>1 and Vector2(path[-1]).distance_to(point)<pickup.pickup_radius-8.
		if not reachable:print("TROPHY_GROUND_UNREACHABLE ",record.id," pos=",point," walkable=",w.is_spawn_pos_walkable(point,0.)," endpoint=",path[-1] if not path.is_empty() else Vector2.INF)
		actual=actual and reachable
		if pickup.trophy_id==target_id:t=pickup
	print("TROPHY_GROUND_ACTUAL all_reachable=",actual," moved=",target_id," original=",old_pos," current=",t.global_position if is_instance_valid(t) else Vector2.INF)
	if not actual or not is_instance_valid(t):get_tree().quit(1);return
	var pos:=t.global_position
	p.global_position=pos+Vector2(12.,15.);p.reset_physics_interpolation()
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.);w._update_minimap(1.)
	w.camera.zoom=Vector2(1.15,1.15);w.camera.global_position=(old_pos+pos)*.5+Vector2(0,-20);w.camera.reset_smoothing();w.camera.force_update_scroll()
	for i in 12:await get_tree().process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-trophy-ground/capture.png")
	var before:=int(p.carried_trophies.dogtag)
	var collected:bool=w._nearest_trophy_for(p)==t and w._collect_nearest_trophy(p)
	for i in 2:await get_tree().process_frame
	var success:bool=collected and int(p.carried_trophies.dogtag)==before+1 and not is_instance_valid(t)
	print("TROPHY_GROUND_RESULT collectible=",success)
	get_tree().quit(0 if success else 1)
