extends Node2D

var errors: Array[String] = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		errors.append(msg)
		print("FAIL: ", msg)
	else:
		print("PASS: ", msg)


func _ready() -> void:
	# 1. Test EnvironmentFire phases, burn shader, falling facets, ash drift by wind
	var spr := Sprite2D.new()
	spr.texture = load("res://assets/effects/campfire_logs.svg") as Texture2D
	add_child(spr)

	var fire := EnvironmentFire.new()
	fire.target_sprite = spr
	fire.burn_duration = 10.0
	fire.smolder_duration = 12.0
	fire.fire_size = 18.0
	fire.position = Vector2(200, 200)
	add_child(fire)

	check(fire.get_phase() == "active", "initial phase should be active")
	check(fire.network_visual_state().size() == 3, "network_visual_state must keep 3 floats")
	check(spr.material is ShaderMaterial, "target_sprite must receive ShaderMaterial")
	var mat := spr.material as ShaderMaterial
	check(mat.shader != null and mat.shader.resource_path.ends_with("vegetation_burn.gdshader"), "burn shader must be vegetation_burn.gdshader")
	check(fire._falling_facets.size() > 0 and fire._ash_flakes.size() > 0, "falling facets and ash pools must be initialized")

	# Advance within active phase
	var initial_ash_x: float = (fire._ash_flakes[0]["pos"] as Vector2).x
	for _i in range(25):
		fire._process(0.1)
	var bp_mid: float = float(mat.get_shader_parameter("burn_progress"))
	check(bp_mid > 0.15 and bp_mid < 0.45, "burn_progress should advance during active phase: %.3f" % bp_mid)
	var moved_ash_x: float = (fire._ash_flakes[0]["pos"] as Vector2).x
	check(moved_ash_x != initial_ash_x, "ash flake must drift along wind")

	# Advance into smolder phase
	fire.age = 11.5
	fire._process(0.1)
	check(fire.get_phase() == "smolder", "phase at age=11.5 should be smolder")
	var sm_val: float = float(mat.get_shader_parameter("smolder_amount"))
	check(sm_val > 0.3, "smolder_amount should be active in smolder phase: %.3f" % sm_val)
	check(fire.firelight != null and fire.firelight.energy > 0.0, "smolder phase should keep faint ember glow")

	# Audio limit and mute behavior
	var f_list: Array[EnvironmentFire] = []
	for i in range(4):
		var extra := EnvironmentFire.new()
		extra.burn_duration = 10.0
		extra.smolder_duration = 5.0
		extra.fire_size = 14.0
		add_child(extra)
		f_list.append(extra)
	var audio_count := get_tree().get_nodes_in_group("env_fire_audio").size()
	check(audio_count <= EnvironmentFire.MAX_AUDIO_SOURCES, "env_fire_audio must be capped <= %d (got %d)" % [EnvironmentFire.MAX_AUDIO_SOURCES, audio_count])
	var sm = get_node_or_null("/root/SoundManager")
	if sm != null:
		var prev_active: bool = bool(sm.sound_active)
		sm.sound_active = false
		fire._process(0.05)
		if is_instance_valid(fire._sound):
			check(fire._sound.volume_db <= -79.0, "fire audio must mute when SoundManager.sound_active is false")
		sm.sound_active = prev_active

	# Clean up extra fires before room test
	for extra in f_list:
		extra.queue_free()

	# Extinguished phase
	fire.age = 25.0
	fire._process(0.1)
	check(fire.get_phase() == "extinguished", "phase at age=25.0 should be extinguished")

	# 2. Test bounded fire spread in MissionStripRoom
	var room := preload("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	add_child(room)
	# Populate synthetic reactive grid around (500, 500) and far away at (1200, 1200)
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	for i in range(16):
		var p := Vector2(460.0 + float(i % 4) * 32.0, 460.0 + float(i / 4) * 32.0)
		var s := Sprite2D.new()
		s.texture = tex
		room.add_child(s)
		room._register_reactive(p, {"sprite": s, "palm": false})
	var far_spr := Sprite2D.new()
	far_spr.texture = tex
	room.add_child(far_spr)
	var far_entry := {"sprite": far_spr, "palm": false}
	room._register_reactive(Vector2(1200.0, 1200.0), far_entry)

	room.react_vegetation(room.to_global(Vector2(476.0, 476.0)), 40.0, "fire", true)
	var count_initial := _count_damaged(room)
	check(count_initial > 0, "initial react_vegetation must ignite nearby entries (got %d)" % count_initial)

	# Simulate 3.5 seconds of spread
	for _i in range(35):
		room._step_fire_spread(0.1)
	var count_after := _count_damaged(room)
	check(count_after > count_initial, "fire spread should grow slightly (%d -> %d)" % [count_initial, count_after])
	check(count_after < 16, "fire spread must stay bounded by cluster budget (%d/16)" % count_after)
	check(not bool(far_entry.get("damaged", false)), "far vegetation at (1200,1200) must remain untouched")

	# 3. Test CreatureBase burn contact & trail (allow_spread = false)
	var zombie := ZombieEntity.new()
	zombie.global_position = Vector2(200, 200)
	add_child(zombie)
	var z_fire := EnvironmentFire.new()
	z_fire.fire_size = 24.0
	z_fire.burn_duration = 10.0
	z_fire.position = Vector2(200, 200)
	add_child(z_fire)
	z_fire._step_enemy_contact(0.4, "active")
	check(zombie.is_burning(), "active EnvironmentFire should apply STATUS_BURN to enemy in radius")

	# Verify burning zombie ignites grass right below it without creating a spread cluster
	var clusters_before := room._fire_spread_clusters.size()
	var grass_spr := Sprite2D.new()
	grass_spr.texture = tex
	room.add_child(grass_spr)
	var g_entry := {"sprite": grass_spr, "palm": false}
	room._register_reactive(Vector2(900.0, 900.0), g_entry)
	zombie.global_position = room.to_global(Vector2(900.0, 900.0))
	zombie._burn_trail_timer = 0.0
	zombie._update_statuses(0.05)
	check(bool(g_entry.get("damaged", false)), "burning enemy should ignite vegetation underneath")
	check(room._fire_spread_clusters.size() == clusters_before, "burning enemy trail must use allow_spread=false")

	# 4. Burning zombie ignites nearby zombie and player; player can extinguish with medkit at full HP
	var z2 := ZombieEntity.new()
	z2.global_position = zombie.global_position + Vector2(18, 0)
	add_child(z2)
	var player := PlayerEntity.new()
	player.global_position = zombie.global_position + Vector2(-18, 0)
	add_child(player)
	player.health = player.max_health
	zombie._burn_trail_timer = 0.0
	zombie._update_statuses(0.05)
	check(z2.is_burning(), "burning zombie should ignite nearby zombie")
	check(player.is_burning(), "burning zombie should ignite nearby player")
	player.health = player.max_health
	var started_medkit := player.try_use_medkit()
	check(started_medkit, "burning player must be able to use medkit even at full HP")
	player._update_medkit(PlayerEntity.MEDKIT_USE_DURATION + 0.1)
	check(not player.is_burning(), "medkit must extinguish burning player")

	# 5. Flamer turret applies STATUS_BURN to enemy in cone
	var turret := TurretBase.new()
	turret.turret_id = "turret_flamer"
	turret.damage = 5.0
	turret.fire_range = 180.0
	turret.cone_angle = 0.5
	turret.aim_angle = 0.0
	turret.global_position = Vector2(500, 200)
	add_child(turret)
	var z3 := ZombieEntity.new()
	z3.global_position = Vector2(560, 200)
	add_child(z3)
	turret._fire_flamer_cone()
	check(z3.is_burning(), "flamer turret cone should ignite enemy")

	room.queue_free()
	zombie.queue_free()
	z2.queue_free()
	z3.queue_free()
	player.queue_free()
	turret.queue_free()
	z_fire.queue_free()

	if errors.is_empty():
		print("PASS: verify_environment_burn all checks passed")
		get_tree().quit(0)
	else:
		print("FAIL: verify_environment_burn errors=", errors.size())
		get_tree().quit(1)


func _count_damaged(room: MissionStripRoom) -> int:
	var n := 0
	for e in room._reaction_entries:
		if bool(e.get("damaged", false)):
			n += 1
	return n
