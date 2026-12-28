extends Node
## A found but uncollected token belongs to the field chart, not only radar.
func _ready()->void:_run.call_deferred()
func record(world:MissionWorld,t:TrophyPickup)->Dictionary:
	for entry in world._hud.tactical_map.trophies:
		if Vector2(entry.pos).distance_to(t.global_position)<1. and str(entry.type)==t.trophy_type:return entry
	return {}
func known(world:MissionWorld,t:TrophyPickup)->bool:
	return bool(record(world,t).get("discovered",false))
func select_on_map(world:MissionWorld,pos:Vector2)->void:
	var hud:=world._hud
	var map:=hud.tactical_map
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT;event.pressed=true
	event.position=pos/map.map_size*map.size
	hud._on_map_gui_input(event)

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
	var hud:=w._hud
	hud.set_insertion_hud_alpha(1.);hud.command_surface.set_reveal(1.);hud.toggle_tactical_map()
	for i in 4:await get_tree().process_frame
	select_on_map(w,far.global_position)
	var hidden_route:Dictionary=hud.command_surface._tracked_optional()
	var hidden_safe:=not bool(hidden_route.get("finding",false))
	hud.toggle_tactical_map()
	p.global_position=far.global_position+Vector2(150.,0)
	w._update_minimap(1.)
	var discovered:=known(w,far)
	p.global_position=origin
	w._update_minimap(1.)
	var remembered:=known(w,far)
	print("DISCOVERY actual initial=",unknown," approached=",discovered," remembered=",remembered," distance=",distance)
	hud.toggle_tactical_map()
	for i in 4:await get_tree().process_frame
	select_on_map(w,far.global_position)
	var route:Dictionary=hud.command_surface._tracked_optional()
	var selected:=bool(route.get("finding",false)) and Vector2(route.get("pos",Vector2.INF)).distance_to(far.global_position)<1.
	select_on_map(w,far.global_position)
	var deselected:=not bool(hud.command_surface._tracked_optional().get("finding",false))
	select_on_map(w,far.global_position)
	for i in 4:await get_tree().process_frame
	var layout:Dictionary=hud.command_surface._last_layout
	var compass:=int(layout.get("navigation_distance",-1))==roundi(distance) and str(layout.get("navigation_title","")).contains("етон")
	print("FIND_ROUTE hidden_safe=",hidden_safe," selected=",selected," deselected=",deselected," compass=",compass)
	if OS.get_cmdline_user_args().has("--capture"):
		for i in range(8):await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bl-r123/discovered.png")
	# E at the real find removes it from the chart, without a ghost pin.
	hud.toggle_tactical_map()
	var position:=far.global_position
	p.global_position=position;p.input_locked=false
	var collected:=w._collect_nearest_trophy(p)
	for i in 3:await get_tree().process_frame
	w._update_minimap(1.)
	var gone:=not hud.tactical_map.trophies.any(func(t):return Vector2(t.pos).distance_to(position)<1.)
	print("DISCOVERY collected=",collected," gone=",gone)
	var cleared:=not bool(hud.command_surface._tracked_optional().get("finding",false))
	# Use an actual existing field pouch and confirm it is a separate
	# local route with no fabricated reward.
	while not w._field_stashes_ready:await get_tree().process_frame
	var pouch:SupplyPickup
	for c in w._field_stashes:
		if is_instance_valid(c) and c.is_available:pouch=c;break
	var supply_route:=false
	if is_instance_valid(pouch):
		p.global_position=pouch.global_position+Vector2(120,0);w._update_minimap(1.)
		hud.toggle_tactical_map()
		for i in 4:await get_tree().process_frame
		select_on_map(w,pouch.global_position)
		var stock:Dictionary=hud.command_surface._tracked_optional()
		supply_route=bool(stock.get("finding_stock",false)) and Vector2(stock.get("pos",Vector2.INF)).distance_to(pouch.global_position)<1.
		hud.toggle_tactical_map()
	var success:=unknown and discovered and remembered and collected and gone and hidden_safe and selected and deselected and compass and cleared and supply_route
	print("DISCOVERY_RESULT success=",success," cleared=",cleared," actual_supply_route=",supply_route)
	w.queue_free()
	for i in 3:await get_tree().process_frame
	get_tree().quit(0 if success else 1)
