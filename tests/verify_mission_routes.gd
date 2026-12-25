extends Node

# Simulate travel and interactions in a real mission, isolating objective logic
# from enemy AI, physics steering and weapon balance.
var failures := 0
var completed := 0


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL ", message)


func _run() -> void:
	var world := load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
	world.mission_seed = 4242
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			world.mission_seed = int(arg)
	world.difficulty_index = 9
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame
	var player := world._get_local_player()
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	player.move_velocity = Vector2.RIGHT * 100
	world._hud._input(tab)
	_check(player.map_open and player.move_velocity.is_zero_approx(), "Tab stop")
	_check(world._hud._tactical_panel.visible, "Map visible")
	await get_tree().process_frame
	await get_tree().process_frame
	world._hud._input(tab)
	_check(not player.map_open and not world._hud._tactical_panel.visible, "Tab release")
	world.process_mode = Node.PROCESS_MODE_DISABLED
	world.phase = "station"
	for enemy in world.enemies():
		enemy.queue_free()
	await get_tree().process_frame
	var shot := Node2D.new()
	world.projectiles.add_child(shot)
	var rng := RandomNumberGenerator.new()
	rng.seed = world.mission_seed
	for definition in MissionTypes.OBJECTIVES:
		var obj := MissionObjective.new()
		var params := MissionGenerator._roll_params(definition, MissionTypes.difficulty_by_index(9), rng, 5, 6)
		obj.setup(world, 0, definition, params, world.objectives[0].zone)
		world.objectives[0] = obj
		world.station_index = 0
		obj.state.started = true
		player.global_position = obj.zone
		obj.start()
		_check(obj.station_prop.is_visible_in_tree() and obj.station_prop.global_position == obj.zone, obj.mode + " station prop")
		var initial_gun := obj.station_prop
		var intrusion_checked := false
		var put_down := false
		var recovered := false
		for step in 1600:
			if obj.done or obj.failed:
				break
			var target := obj.zone
			shot.global_position = Vector2.ZERO
			if not obj.cargo.is_empty():
				var item: Dictionary = obj.cargo[0]
				target = obj.dropoff if player.carrying_cargo else item.box.global_position
				if player.carrying_cargo and not put_down and obj.mode in ["deliver", "artillery_battery"]:
					player.visual_root.call("_sync_visuals", 0.016)
					var held := player.visual_root.get_node("WeaponOverlaySprite") as Sprite2D
					_check(player.carrying_shell and held.visible and held.texture == MissionObjective.SHELL_TEXTURE and not item.box.visible, obj.mode + " shell in hands")
				if player.carrying_cargo and not put_down:
					obj.put_down(player)
					obj.tick(0.1)
					_check(not player.carrying_cargo and item.box.visible, obj.mode + " put down")
					player.global_position += Vector2.RIGHT * 45.0
					obj.tick(0.1)
					put_down = true
					continue
				if player.carrying_cargo and not recovered:
					player.is_dead = true
					obj.tick(0.1)
					player.is_dead = false
					_check(not player.carrying_cargo and item.box.visible, obj.mode + " recovery")
					recovered = true
					continue
			elif obj.stage < obj.route.size():
				target = obj.checkpoint
				if obj.stage_time == 0.0:
					_check(is_instance_valid(obj.checkpoint_prop) and obj.checkpoint_prop.is_visible_in_tree() and (obj.route[obj.stage][1] in ["archive", "inventory"] or obj.checkpoint_prop.global_position == target), obj.mode + " checkpoint prop")
				if obj.stage_time == 0.0 and target != obj.zone:
					_check(world.is_spawn_pos_walkable(target), obj.mode + " checkpoint on dry ground")
			else:
				match obj.mode:
					"upload", "flag":
						if not intrusion_checked and obj.state.progress > 0.1:
							var before := float(obj.state.progress)
							var intruder := world.spawn_zombie(obj.zone)
							obj.tick(0.2)
							_check(obj.state.progress == before, obj.mode + " contested")
							intruder.queue_free()
							await get_tree().process_frame
							if obj.mode == "upload":
								player.global_position = obj.zone + Vector2.RIGHT * 120
								obj.tick(0.2)
								_check(obj.state.progress == before, "radio needs restart")
							intrusion_checked = true
					"boss":
						obj.state.boss.take_damage(9999.0, player)
					"destroy", "breach":
						for barrel in obj._spawned:
							if is_instance_valid(barrel) and barrel is Barrel:
								barrel.take_damage(9999.0, player)
					"defuse":
						for mine in obj.state.mines:
							if is_instance_valid(mine):
								shot.global_position = mine.global_position
								break
					"escort":
						obj.state.force_clear_barricade = true
						target = obj.state.jeep.global_position
					"demolition":
						target += Vector2.RIGHT * 350
					"rescue":
						if obj.state.cage_opened:
							target = world.extract_pos
					"nests":
						for nest in obj.state.nests:
							if not nest.destroyed:
								shot.global_position = nest.pos
								break
			player.global_position = player.global_position.move_toward(target, player.speed * 0.2 * player.cargo_speed_factor())
			obj.tick(0.2)
			if step % 10 == 0:
				world._update_station_markers()
				world._update_minimap(1.0)
				world._markers.queue_redraw()
				await get_tree().process_frame
		if obj.mode in ["deliver", "artillery_battery"]:
			_check(initial_gun == obj.station_prop and obj.state.delivered == params.count and not player.carrying_shell, obj.mode + " single gun")
		if obj.mode in ["upload", "flag"]:
			_check(intrusion_checked, obj.mode + " intrusion")
		_check(obj.done and not obj.failed and obj.elapsed >= 35 and obj.elapsed < obj.time_limit, obj.mode)
		_check(not player.carrying_cargo, obj.mode + " released cargo")
		if obj.done:
			completed += 1
		print(obj.mode, " ", snappedf(obj.elapsed, 0.1), " / ", snappedf(obj.time_limit, 0.1), " done=", obj.done)
		obj.cleanup()
		await get_tree().process_frame
	_check(completed == 15, "all routes")
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("Completed ", completed, " failures ", failures)
	get_tree().quit(1 if failures else 0)
