extends Node
## A found but uncollected token belongs to the field chart, not only radar.
func _ready()->void:_run.call_deferred()
func record(world:MissionWorld,t:TrophyPickup)->Dictionary:
	for entry in world._hud.tactical_map.trophies:
		if Vector2(entry.pos).distance_to(t.global_position)<1. and str(entry.type)==t.trophy_type:return entry
	return {}
func known(world:MissionWorld,t:TrophyPickup)->bool:
	return bool(record(world,t).get("discovered",false))
func _run()->void:
	var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
	w.mission_seed=1;w.difficulty_index=2;add_child(w)
	for i in 12:await get_tree().physics_frame
	while not w._trophy_ground_ready:await get_tree().process_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var p:=w._get_local_player();p.set_physics_process(false)
	var far:TrophyPickup
	var distance:=0.
	for t in w._trophies:
		if not is_instance_valid(t) or t.is_collected:continue
		var d:=p.global_position.distance_to(t.global_position)
		if d>distance:distance=d;far=t
	if not is_instance_valid(far) or distance<800.:print("DISCOVERY no distant actual trophy");get_tree().quit(1);return
	var origin:=p.global_position
	w._update_minimap(1.)
	var unknown:=not known(w,far)
	p.global_position=far.global_position+Vector2(150.,0)
	w._update_minimap(1.)
	var discovered:=known(w,far)
	p.global_position=origin
	w._update_minimap(1.)
	var remembered:=known(w,far)
	print("DISCOVERY actual initial=",unknown," approached=",discovered," remembered=",remembered," distance=",distance)
	var hud:=w._hud
	hud.set_insertion_hud_alpha(1.);hud.command_surface.set_reveal(1.);hud.toggle_tactical_map()
	if OS.get_cmdline_user_args().has("--capture"):
		for i in range(8):await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bl-r122/discovered.png")
	# E at the real find removes it from the chart, without a ghost pin.
	hud.toggle_tactical_map()
	var position:=far.global_position
	p.global_position=position;p.input_locked=false
	var collected:=w._collect_nearest_trophy(p)
	for i in 3:await get_tree().process_frame
	w._update_minimap(1.)
	var gone:=not hud.tactical_map.trophies.any(func(t):return Vector2(t.pos).distance_to(position)<1.)
	print("DISCOVERY collected=",collected," gone=",gone)
	print("DISCOVERY_RESULT success=",unknown and discovered and remembered and collected and gone)
	get_tree().quit(0 if unknown and discovered and remembered and collected and gone else 1)
