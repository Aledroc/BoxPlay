extends Node
## Exercise the new capture mission in a real generated game world. We move
## the actual player between its real checkpoints and advance objective time
## in controlled steps. Enemy AI and weapon firing are not under test.
const SCENE := preload("res://world/missions/mission_world.tscn")
var failures := 0
var checks := 0

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	print("CAPTURE ", "PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func _run() -> void:
	var seed_value := -1
	for seed in [777, 3, 4242, 1, 5, 42, 17, 103, 99]:
		var plan := MissionGenerator.generate(seed, 2)
		for st in plan.get("stations", []):
			if str(st.get("objective", {}).get("mode", "")) == "flag":
				seed_value = seed
				break
		if seed_value >= 0:
			break
	check(seed_value >= 0, "capture generated from actual plan")
	if seed_value < 0:
		get_tree().quit(1)
		return
	print("CAPTURE_SEED ", seed_value)
	var world := SCENE.instantiate() as MissionWorld
	world.mission_seed = seed_value
	world.difficulty_index = 2
	world.field_terminals_enabled=false # prior interaction path retained for deferred multiplayer
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame
	check(is_instance_valid(world.hud), "operation HUD instantiated in actual world")
	# Prevent unrelated ambient/input simulation during controlled travel.
	world.set_process(false)
	world.phase = "station"
	var obj: MissionObjective = null
	for task in world.objectives:
		if task.mode == "flag":
			obj = task
			break
	check(obj != null and is_instance_valid(obj.station_prop), "capture station prop")
	if obj == null:
		get_tree().quit(1)
		return
	var player := world._get_local_player()
	for enemy in world.enemies():
		enemy.queue_free()
	await get_tree().process_frame
	world._update_capture_flag_visuals()
	var art := obj.station_prop.get_node("CaptureFlagVisual")
	check(art.mast.texture.resource_path.ends_with("capture_mast.png") and not art.cloth.visible, "mast is bare before survey")
	player.global_position = obj.zone
	world._tick_station(0.0)
	check(bool(obj.state.get("started")) and obj.stage == 0 and obj.instruction().begins_with("1/4"), "stage 1 activates through mission world")
	player.global_position = obj.checkpoint
	check(world.is_spawn_pos_walkable(obj.checkpoint), "preparation checkpoint accessible")
	obj.tick(float(obj.route[0][3]) + 0.1)
	check(obj.stage == 1 and obj.cargo.size() == 1 and obj.instruction().begins_with("2/4"), "stage 2 spawns real folded banner")
	if obj.cargo.is_empty():
		get_tree().quit(1)
		return
	var box: Sprite2D = obj.cargo[0].box
	check(box.texture.resource_path.ends_with("capture_folded.svg"), "folded banner texture")
	player.global_position = box.global_position
	obj.tick(0.1)
	check(player.carrying_cargo and player.cargo_texture == box.texture and not box.visible, "real pickup and carried banner image")
	obj.put_down(player)
	check(not player.carrying_cargo and box.visible, "put down banner")
	player.global_position += Vector2(70, 0)
	obj.tick(0.1)
	player.global_position = box.global_position
	obj.tick(0.1)
	check(player.carrying_cargo and not box.visible, "recover banner")
	player.global_position = obj.dropoff
	obj.tick(0.1)
	world._update_capture_flag_visuals()
	check(obj.stage == 2 and obj.cargo.is_empty() and not player.carrying_cargo and art.cloth.visible, "stage 3 real delivery unfolds low banner")
	var low_y: float = art.cloth.position.y
	for enemy in world.enemies():
		enemy.queue_free()
	await get_tree().process_frame
	player.global_position = obj.zone
	var hold := clampf(obj.time_limit * 0.45, 10.0, 22.0)
	obj.tick(hold * 0.45)
	world._update_capture_flag_visuals()
	art._process(2.0)
	check(absf(float(obj.state.progress) - 0.45) < 0.0001 and absf(art.lift - 0.45) < 0.001 and art.cloth.position.y < low_y, "continuous partial raise")
	var current: float = obj.state.progress
	player.global_position = obj.zone + Vector2(0, 120)
	obj.tick(1.0)
	world._update_capture_flag_visuals()
	art._process(2.0)
	check(is_equal_approx(obj.state.progress, current) and is_equal_approx(art.lift, current), "leaving stops the rise")
	player.global_position = obj.zone
	var intruder := world.spawn_zombie(obj.zone)
	obj.tick(1.0)
	world._update_capture_flag_visuals()
	check(is_equal_approx(obj.state.progress, current) and bool(obj.state.contested) and obj.instruction().contains("приостановлен"), "interruption state and clear instruction")
	if is_instance_valid(intruder):
		intruder.queue_free()
	for enemy in world.enemies():
		enemy.queue_free()
	await get_tree().process_frame
	obj.tick(hold)
	world._update_capture_flag_visuals()
	art._process(4.0)
	check(int(obj.state.phase) == 2 and art.lift == 1.0 and art.cloth.position.y < low_y and obj.instruction().begins_with("4/4"), "stage 4 full raised flag")
	obj.tick(14.1)
	world._update_capture_flag_visuals()
	check(obj.done and not obj.failed and obj.progress_ratio() == 1.0 and art.completed, "capture genuinely completes after final stage")
	print("CAPTURE_RESULT checks=", checks, " failures=", failures, " seed=", seed_value)
	world.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
