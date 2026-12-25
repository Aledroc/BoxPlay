extends Node
## Station modifier catalogue/snapshot UI and camera crop only. No modifier
## gameplay effects are invoked by this check.
const SCREEN := preload("res://screens/screen_operation.tscn")
const MISSION := preload("res://world/missions/mission_world.tscn")
var n := 0
var failures := 0
func ck(ok: bool,msg: String) -> void:
	n += 1
	print("MODIFIER_UI ",msg," = ",ok)
	if not ok:failures += 1
func _ready() -> void:call_deferred("run")
func frames() -> void:
	for i in 3:await get_tree().process_frame
func settle(scene: MissionWorld) -> void:
	for i in 240:scene._update_elevation(1.0/60.0)
func add_world(vp: SubViewport) -> MissionWorld:
	var m := MISSION.instantiate() as MissionWorld
	vp.add_child(m)
	m.set_process(false)
	m.set_physics_process(false)
	m.phase = "station"
	m._intro_camera_active = false
	m._get_local_player().set_process(false)
	m._get_local_player().set_physics_process(false)
	m._get_local_player().airlift_active = false
	m._get_local_player().input_locked = false
	m._get_local_player().is_dead = false
	return m
func run() -> void:
	var all_titles: Array[String] = []
	for row in MissionModifiers.MODIFIERS:all_titles.append(str(row.title))
	var snap: Dictionary
	for dims in [Vector2i(800,600),Vector2i(1280,720)]:
		var vp := SubViewport.new()
		vp.size = dims
		add_child(vp)
		var screen := SCREEN.instantiate()
		vp.add_child(screen)
		var choices := [{"name":"Проверка","difficulty":4,"difficulty_title":"Сложно","stations":3,"modifiers":all_titles,"seed":777},
						{"name":"Неизвестно","difficulty":4,"difficulty_title":"Сложно","stations":3,"modifiers":[],"seed":888}]
		screen.open_operation(choices,true)
		screen.set_selected_mission(0)
		var rich_before: String = screen._op_modifiers_label.text
		screen.set_selected_mission(1)
		ck(rich_before == screen._op_modifiers_label.text and rich_before.contains("раскрываются на месте"), "%s HQ hides type/count even for empty roll" % dims)
		var no_title := true
		for title in all_titles:
			no_title = no_title and not rich_before.contains(title)
		ck(no_title,"no specific modifier name exposed")
		await frames()
		var label: Label = screen._op_modifiers_label
		ck(label.get_visible_line_count() >= label.get_line_count(),"HQ notice fits")
		screen.queue_free()
		await frames()
		var m := add_world(vp)
		var actor := m._get_local_player()
		m._active_modifier_ids.clear()
		m._active_modifiers.clear()
		m.camera.zoom = Vector2.ONE
		settle(m)
		var baseline := m.camera.zoom
		var logical_rect := m.get_camera_world_rect()
		var fixed_camera_pos := m.camera.global_position
		var preserved_clamp := m._clamp_camera_to_room(Vector2(5.0,5.0))
		var ids_ok := true
		for i in MissionModifiers.MODIFIERS.size():
			var id := str(MissionModifiers.MODIFIERS[i].id)
			# Test actual existing bitmask encoder, not modifier effects.
			m._active_modifier_ids.assign([id])
			m._publish_mission_state(null)
			var encoded := int(m.mission_state.get("modifier_mask",0))
			var state := m.mission_state.duplicate(true)
			m._active_modifier_ids.clear()
			m._active_modifiers.clear()
			m._on_mission_state_received(state)
			ids_ok = ids_ok and encoded == (1 << i) and m._active_modifier_ids == [id]
			if id == "monsoon":snap=state
			print("MODIFIER_MASK ",id," ",encoded)
		ck(ids_ok,"all 14 existing catalogue bits roundtrip via snapshot codec")
		var station: Dictionary = m.station_modifier_states[0]
		station.mods = [MissionModifiers.get_by_id("monsoon")]
		station.revealed = false
		ck(m._objective_map_data(0,m.objectives[0]).mod_badges.is_empty(),"undiscovered point carries no visible badges")
		station.revealed = true
		ck(m._objective_map_data(0,m.objectives[0]).mod_badges == ["МУС"],"only confirmed discovery exposes existing point badge")
		m._on_mission_state_received(snap)
		m._update_elevation(1.0/60.0)
		ck(m._visibility_zoom_factor > 1.0 and m._visibility_zoom_factor < 1.0/0.65,"smooth rather than instant restriction")
		settle(m)
		ck(m.camera.zoom.is_equal_approx(baseline/0.65),"Camera2D narrows linear coverage by 35%")
		ck(m.get_camera_world_rect().is_equal_approx(logical_rect) and m.camera.global_position.is_equal_approx(fixed_camera_pos),"existing gameplay rectangle and camera coordinate unchanged")
		ck(m._clamp_camera_to_room(Vector2(5.0,5.0)).is_equal_approx(preserved_clamp),"same logical movement bounds")
		var rendered := m.get_camera_world_rect(0.0,true)
		ck(rendered.size.is_equal_approx(logical_rect.size*0.65),"actual rendered frame is 65% of baseline linear dimensions")
		settle(m)
		ck(m.camera.zoom.is_equal_approx(baseline/0.65),"no cumulative zoom drift after sustained modifier")
		m._on_mission_state_received({"phase":"station"})
		m._update_elevation(1.0/60.0)
		ck(m._visibility_zoom_factor > 1.0 and m._visibility_zoom_factor < 1.0/0.65,"smooth restoration on omitted active mask")
		settle(m)
		ck(m.camera.zoom.is_equal_approx(baseline) and m.camera.offset.is_equal_approx(Vector2.ZERO),"normal view restored exactly")
		# Fresh receiver applies the same snapshot with no local history.
		m.queue_free()
		await frames()
		var late := add_world(vp)
		settle(late)
		var joined_zoom := late.camera.zoom
		late._on_mission_state_received(snap)
		settle(late)
		ck(late.camera.zoom.is_equal_approx(joined_zoom/0.65),"fresh receiver obtains same restriction directly from confirmed snapshot")
		late.phase="extraction"
		settle(late)
		ck(late.camera.zoom.is_equal_approx(joined_zoom),"extraction view restores even if last packet held modifier")
		vp.queue_free()
		await frames()
	print("MODIFIER_UI_RESULT ",n-failures,"/",n)
	get_tree().quit(1 if failures else 0)
