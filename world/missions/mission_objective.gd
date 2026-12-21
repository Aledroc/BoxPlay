class_name MissionObjective
extends RefCounted

## One station of a run. The task itself is described by a plain dictionary
## from MissionTypes.OBJECTIVES; this class knows how to carry out the modes
## listed in `mode`:
##
##   flag     - stand in the zone until the flag is up, then clear the radius
##   boss     - kill the commander that keeps calling the horde
##   destroy  - blow up the barrels of the ammo dump
##   defuse   - shoot the mines before they go off
##   escort   - drive the jeep with the cargo to the right
##   clear    - wipe every enemy inside the marked sector
##   deliver  - carry the heavy shells to the gun
##   upload   - hold the radio position while the data is sent
##   breach   - blow a corridor through the barrel wall
##   search   - find the caches and carry them to the flag
##
## A new task that fits one of these modes needs nothing but a new entry in
## the registry. A task with its own behaviour adds a script and a "script"
## key to its registry entry.

var mission: Node = null
var index: int = 0
var definition: Dictionary = {}
var params: Dictionary = {}
var zone: Vector2 = Vector2.ZERO
var mode: String = ""

var done: bool = false
var failed: bool = false
var elapsed: float = 0.0
var time_limit: float = 60.0

var state: Dictionary = {}
var _spawned: Array[Node] = []


func setup(mission_ref: Node, station_index: int, def: Dictionary, station_params: Dictionary, zone_pos: Vector2) -> void:
	mission = mission_ref
	index = station_index
	definition = def
	params = station_params
	zone = zone_pos
	mode = str(def.get("mode", ""))
	time_limit = maxf(5.0, float(station_params.get("time", 60.0)))


## Builds the task in the world. Called when the station opens.
func start() -> void:
	match mode:
		"flag":
			_start_flag()
		"boss":
			_start_boss()
		"destroy":
			_start_destroy()
		"defuse":
			_start_defuse()
		"escort":
			_start_escort()
		"clear":
			_start_clear()
		"deliver":
			_start_deliver()
		"upload":
			_start_upload()
		"breach":
			_start_breach()
		"search":
			_start_search()
		"demolition":
			_start_demolition()
		"rescue":
			_start_rescue()
		"nests":
			_start_nests()
		"blackbox_hack":
			_start_blackbox_hack()
		"artillery_battery":
			_start_artillery_battery()


func tick(delta: float) -> void:
	if done or failed:
		return
	elapsed += delta
	match mode:
		"flag":
			_tick_flag(delta)
		"boss":
			_tick_boss(delta)
		"destroy":
			_tick_destroy()
		"defuse":
			_tick_defuse()
		"escort":
			_tick_escort(delta)
		"clear":
			_tick_clear()
		"deliver":
			_tick_deliver(delta)
		"upload":
			_tick_upload(delta)
		"breach":
			_tick_breach()
		"search":
			_tick_search(delta)
		"demolition":
			_tick_demolition(delta)
		"rescue":
			_tick_rescue(delta)
		"nests":
			_tick_nests(delta)
		"blackbox_hack":
			_tick_blackbox_hack(delta)
		"artillery_battery":
			_tick_artillery_battery(delta)
	if not done and not failed and elapsed >= time_limit:
		fail("ВРЕМЯ ВЫШЛО")


# ==============================================================================
# HUD
# ==============================================================================

## 0..1 for the progress bar of the station.
func progress_ratio() -> float:
	match mode:
		"flag":
			if int(state.get("phase", 1)) == 1:
				return clampf(float(state.get("progress", 0.0)), 0.0, 1.0)
			var left := _enemies_left_in_radius()
			var total := maxf(1.0, float(state.get("spawned_in_radius", 1)))
			return clampf(1.0 - float(left) / total, 0.0, 1.0)
		"boss":
			var boss_alive := is_instance_valid(state.get("boss"))
			return 0.0 if boss_alive else 1.0
		"destroy":
			return _destroyed_ratio()
		"defuse":
			return _defused_ratio()
		"escort":
			return _escort_ratio()
		"clear":
			return _clear_ratio()
		"deliver":
			return _delivered_ratio()
		"upload":
			return clampf(float(state.get("progress", 0.0)), 0.0, 1.0)
		"breach":
			return _breach_ratio()
		"search":
			return _delivered_ratio()
		"demolition":
			return _demolition_ratio()
		"rescue":
			return _rescue_ratio()
		"nests":
			return _nests_ratio()
		"blackbox_hack":
			return clampf(float(state.get("progress", 0.0)), 0.0, 1.0)
		"artillery_battery":
			return _artillery_battery_ratio()
	return 0.0


## Short line for the task list on the left of the screen.
func status_text() -> String:
	match mode:
		"flag":
			if int(state.get("phase", 1)) == 1:
				return "%d%%" % int(float(state.get("progress", 0.0)) * 100.0)
			return "%d враг." % _enemies_left_in_radius()
		"boss":
			return "БОСС"
		"destroy":
			return "%d/%d" % [_destroyed_groups(), int(params.get("count", 3))]
		"defuse":
			return "%d/%d" % [_defused_count(), int(params.get("count", 4))]
		"escort":
			return "%d%%" % int(_escort_ratio() * 100.0)
		"clear":
			return "%d%%" % int(_clear_ratio() * 100.0)
		"deliver":
			return "%d/%d" % [_delivered_count(), int(params.get("count", 3))]
		"upload":
			return "%d%%" % int(float(state.get("progress", 0.0)) * 100.0)
		"breach":
			return "%d%%" % int(_breach_ratio() * 100.0)
		"search":
			return "%d/%d" % [_delivered_count(), int(params.get("count", 3))]
		"demolition":
			if bool(state.get("armed", false)):
				return "ПОДРЫВ %.1fс" % maxf(0.0, float(state.get("detonate_timer", 0.0)))
			return "%d/%d" % [int(state.get("planted", 0)), int(params.get("count", 2))]
		"rescue":
			if not bool(state.get("cage_opened", false)):
				return "%d%%" % int(float(state.get("open_progress", 0.0)) * 100.0)
			return "%d/%d" % [int(state.get("rescued", 0)), int(params.get("count", 2))]
		"nests":
			return "%d/%d" % [_destroyed_nests_count(), _total_nests_count()]
		"blackbox_hack":
			return "%d%%" % int(float(state.get("progress", 0.0)) * 100.0)
		"artillery_battery":
			return "%d/%d" % [_done_guns_count(), _total_guns_count()]
	return ""


func is_done() -> bool:
	return done


func is_failed() -> bool:
	return failed


## Frees everything this task put into the world.
func cleanup() -> void:
	if bool(state.get("fog_active", false)) and mission != null and mission.has_method("set_objective_fog"):
		mission.set_objective_fog(false)
		state["fog_active"] = false
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()


# ==============================================================================
# Modes
# ==============================================================================

func _start_flag() -> void:
	state["phase"] = 1
	state["progress"] = 0.0
	state["spawned_in_radius"] = 0
	var flag: Node2D = mission.spawn_prop("flag", zone, {})
	state["flag"] = flag
	_spawned.append(flag)
	_spawn_wave(3)


func _tick_flag(delta: float) -> void:
	if int(state.get("phase", 1)) == 1:
		var flag_node: Node2D = state.get("flag")
		var center: Vector2 = flag_node.global_position if is_instance_valid(flag_node) else zone
		if mission.any_player_in_radius(center, float(params.get("zone_radius", 70.0))):
			var hold_time := clampf(time_limit * 0.45, 10.0, 22.0)
			state["progress"] = float(state.get("progress", 0.0)) + delta / hold_time
			if float(state.get("progress", 0.0)) >= 1.0:
				state["progress"] = 1.0
				state["phase"] = 2
				_spawn_wave(4)
				mission.notify_objective_message(self, "ФЛАГ ПОДНЯТ — ЗАЧИСТИТЕ РАДИУС")
		return
	if _enemies_left_in_radius() == 0 and int(state.get("spawned_in_radius", 0)) >= 3:
		_finish("ФЛАГ ЗАКРЕПЛЁН")


func _start_boss() -> void:
	state["summon_timer"] = 6.0
	var boss: Devil = mission.spawn_devil(zone)
	boss.speed = 26.0
	boss.max_health = 1600.0
	boss.health = 1600.0
	boss.attack_damage = 45.0 * float(params.get("damage_mult", 1.0))
	boss.score_value = 0
	boss.died.connect(_on_boss_died)
	state["boss"] = boss
	_spawned.append(boss)
	_spawn_wave(2)


func _tick_boss(delta: float) -> void:
	var timer := float(state.get("summon_timer", 6.0)) - delta
	if timer <= 0.0:
		timer = 8.0
		_spawn_wave(3)
	state["summon_timer"] = timer
	if not is_instance_valid(state.get("boss")):
		_finish("КОМАНДИР УНИЧТОЖЕН")


func _on_boss_died(_creature: CreatureBase) -> void:
	_finish("КОМАНДИР УНИЧТОЖЕН")


func _start_destroy() -> void:
	var count := int(params.get("count", 3))
	var groups: Array = []
	for i in count:
		var spot := zone + Vector2(randf_range(-70.0, 70.0), randf_range(-60.0, 60.0))
		var group: Array = []
		for j in 3:
			var b: Barrel = mission.spawn_barrel(spot + Vector2(float(j) * 26.0 - 26.0, 0.0))
			b.exploded.connect(_on_barrel_exploded.bind(group))
			group.append(b)
			_spawned.append(b)
		groups.append(group)
	state["groups"] = groups
	_spawn_wave(3)


func _tick_destroy() -> void:
	var groups: Array = state.get("groups", [])
	for g in groups:
		var all_gone := true
		for b in g:
			if is_instance_valid(b) and not bool(b.get("is_exploded")):
				all_gone = false
				break
		if not all_gone:
			return
	_finish("СКЛАД ВЗОРВАН")


func _on_barrel_exploded(_barrel: Barrel, _pos: Vector2, group: Array) -> void:
	if group.has(_barrel):
		group.erase(_barrel)


func _destroyed_groups() -> int:
	var groups: Array = state.get("groups", [])
	var done := 0
	for g in groups:
		var all_gone := true
		for b in g:
			if is_instance_valid(b) and not bool(b.get("is_exploded")):
				all_gone = false
				break
		if all_gone:
			done += 1
	return done


func _destroyed_ratio() -> float:
	var groups: Array = state.get("groups", [])
	if groups.is_empty():
		return 0.0
	return float(_destroyed_groups()) / float(groups.size())


func _start_defuse() -> void:
	var count := int(params.get("count", 4))
	var mines: Array = []
	for i in count:
		var m: ProximityMine = mission.spawn_mine(zone + Vector2(randf_range(-90.0, 90.0), randf_range(-70.0, 70.0)))
		mines.append(m)
		_spawned.append(m)
	state["mines"] = mines
	_spawn_wave(2)


func _tick_defuse() -> void:
	var mines: Array = state.get("mines", [])
	var shots: Array[Vector2] = mission.projectile_positions()
	for m in mines:
		if not is_instance_valid(m):
			continue
		if bool(m.get("is_exploded")):
			continue
		var mp: Vector2 = m.global_position
		for s in shots:
			if s.distance_to(mp) < 26.0:
				m.queue_free()
				mission.notify_objective_message(self, "МИНА ОБЕЗВРЕЖЕНА")
				break
	if _defused_count() >= int(params.get("count", 4)):
		_finish("МИННОЕ ПОЛЕ ЧИСТО")


func _defused_count() -> int:
	var mines: Array = state.get("mines", [])
	var total := int(params.get("count", 4))
	var left := 0
	for m in mines:
		if is_instance_valid(m):
			left += 1
	return maxi(0, total - left)


func _defused_ratio() -> float:
	return float(_defused_count()) / maxf(1.0, float(params.get("count", 4)))


func _start_escort() -> void:
	time_limit = maxf(time_limit, 180.0)
	var route: Dictionary = {}
	if mission.has_method("build_jeep_route"):
		route = mission.build_jeep_route(zone)
	var waypoints: PackedVector2Array = route.get("waypoints", PackedVector2Array([zone, zone + Vector2(2600.0, 0.0)]))
	if waypoints.size() < 2:
		waypoints = PackedVector2Array([zone, zone + Vector2(2600.0, 0.0)])
	var total_length := float(route.get("total_length", 0.0))
	if total_length <= 0.0:
		for i in range(waypoints.size() - 1):
			total_length += waypoints[i].distance_to(waypoints[i + 1])
		total_length = maxf(total_length, 1.0)
	var start_pos: Vector2 = waypoints[0]
	var target_pos: Vector2 = route.get("target", waypoints[waypoints.size() - 1])
	var jeep: Node2D = mission.spawn_prop("jeep", start_pos, {})
	if is_instance_valid(jeep):
		var first_dir := (waypoints[1] - waypoints[0])
		if first_dir.length_squared() > 0.001:
			jeep.rotation = first_dir.angle() + PI * 0.5
	state["jeep"] = jeep
	state["waypoints"] = waypoints
	state["wp_index"] = 1
	state["target_pos"] = target_pos
	state["total_length"] = total_length
	state["traveled"] = 0.0
	state["blocked_by_barricade"] = false
	_spawned.append(jeep)

	# Place 2 barricades along the route (at ~35% and ~70% of the path length)
	var barricades: Array = []
	for frac in [0.35, 0.70]:
		var b_pos := _point_along_route(waypoints, total_length * float(frac))
		var b_node: Node2D = mission.spawn_prop("barricade", b_pos, {})
		if is_instance_valid(b_node):
			_spawned.append(b_node)
		barricades.append({
			"node": b_node,
			"pos": b_pos,
			"progress": 0.0,
			"cleared": false,
		})
	state["barricades"] = barricades
	_spawn_wave(3)


func _point_along_route(waypoints: PackedVector2Array, target_dist: float) -> Vector2:
	if waypoints.is_empty():
		return zone
	if waypoints.size() == 1 or target_dist <= 0.0:
		return waypoints[0]
	var acc := 0.0
	for i in range(waypoints.size() - 1):
		var a: Vector2 = waypoints[i]
		var b: Vector2 = waypoints[i + 1]
		var seg := a.distance_to(b)
		if acc + seg >= target_dist and seg > 0.001:
			var t := clampf((target_dist - acc) / seg, 0.0, 1.0)
			return a.lerp(b, t)
		acc += seg
	return waypoints[waypoints.size() - 1]


func _tick_escort(delta: float) -> void:
	var jeep: Node2D = state.get("jeep")
	if not is_instance_valid(jeep):
		_finish("КОЛОННА ДОШЛА")
		return
	var eng: AudioStreamPlayer = state.get("engine_player")
	if eng == null or not is_instance_valid(eng):
		eng = _ensure_jeep_engine_player(jeep)
		state["engine_player"] = eng

	var waypoints: PackedVector2Array = state.get("waypoints", PackedVector2Array())
	var wp_index: int = int(state.get("wp_index", 1))
	if waypoints.is_empty() or wp_index >= waypoints.size():
		if eng != null and is_instance_valid(eng) and eng.playing:
			eng.stop()
		_finish("КОЛОННА ДОШЛА")
		return

	# Check barricades along the route
	var blocked := false
	var barricades: Array = state.get("barricades", [])
	var force_clear := bool(state.get("force_clear_barricade", false))
	var key_e := Input.is_key_pressed(KEY_E)
	for entry in barricades:
		if not (entry is Dictionary):
			continue
		if bool(entry.get("cleared", false)):
			continue
		var b_pos: Vector2 = entry.get("pos", Vector2.ZERO)
		var b_node: Node2D = entry.get("node")
		if jeep.global_position.distance_to(b_pos) <= 90.0:
			blocked = true
		var player_near_barricade: bool = mission.any_player_in_radius(b_pos, 120.0)
		if player_near_barricade and (key_e or force_clear):
			var prog: float = float(entry.get("progress", 0.0)) + delta / 3.0
			entry["progress"] = prog
			if is_instance_valid(b_node):
				var bg := b_node.get_node_or_null("BarricadeProgressBg") as ColorRect
				var bar := b_node.get_node_or_null("BarricadeProgress") as ColorRect
				if bg != null:
					bg.visible = true
				if bar != null:
					bar.visible = true
					bar.size.x = 54.0 * clampf(prog, 0.0, 1.0)
			if prog >= 1.0:
				entry["cleared"] = true
				if is_instance_valid(b_node):
					b_node.queue_free()
				entry["node"] = null
				mission.notify_objective_message(self, "ЗАВАЛ РАЗОБРАН")
	state["blocked_by_barricade"] = blocked

	# Player proximity requirement (250 px)
	var player_near: bool = mission.any_player_in_radius(jeep.global_position, 250.0)
	var threat := 0
	for e in mission.enemies():
		if is_instance_valid(e) and e.global_position.distance_to(jeep.global_position) < 95.0:
			threat += 1

	var speed := 0.0
	if player_near and not blocked:
		if threat == 0:
			speed = 60.0
		elif threat == 1:
			speed = 28.0
		else:
			speed = 0.0

	if speed > 0.0:
		var remaining := speed * delta
		var moved := 0.0
		while remaining > 0.0 and wp_index < waypoints.size():
			var next_wp: Vector2 = waypoints[wp_index]
			var to_wp := next_wp - jeep.global_position
			var dist := to_wp.length()
			if dist < 12.0:
				wp_index += 1
				continue
			var dir := to_wp / dist
			var target_rot := dir.angle() + PI * 0.5
			jeep.rotation = lerp_angle(jeep.rotation, target_rot, clampf(delta * 8.0, 0.0, 1.0))
			if remaining >= dist:
				jeep.global_position = next_wp
				moved += dist
				remaining -= dist
				wp_index += 1
			else:
				jeep.global_position += dir * remaining
				moved += remaining
				remaining = 0.0
		state["wp_index"] = wp_index
		state["traveled"] = float(state.get("traveled", 0.0)) + moved
		if eng != null and is_instance_valid(eng):
			var sound_on := true
			var sfx_vol := 0.4
			if mission.has_node("/root/SoundManager"):
				var sm := mission.get_node("/root/SoundManager")
				sound_on = bool(sm.get("sound_active"))
				sfx_vol = float(sm.get("sfx_volume"))
			eng.volume_db = linear_to_db(maxf(sfx_vol * 0.65, 0.0001))
			eng.pitch_scale = 0.78 if threat == 0 else 0.58
			if sound_on and not eng.playing:
				eng.play()
			elif not sound_on and eng.playing:
				eng.stop()
	elif eng != null and is_instance_valid(eng) and eng.playing:
		eng.stop()

	if wp_index >= waypoints.size():
		if eng != null and is_instance_valid(eng):
			eng.stop()
		_finish("КОЛОННА ДОШЛА")


func _ensure_jeep_engine_player(jeep: Node2D) -> AudioStreamPlayer:
	if not is_instance_valid(jeep):
		return null
	var existing := jeep.get_node_or_null("JeepEngineAudio") as AudioStreamPlayer
	if existing != null:
		return existing
	if not ResourceLoader.exists("res://assets/sounds/jeep_engine_loop.wav"):
		return null
	var stream := load("res://assets/sounds/jeep_engine_loop.wav") as AudioStream
	if stream == null:
		return null
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var channels := 2 if wav.stereo else 1
		if bytes_per_sample * channels > 0:
			wav.loop_end = int(wav.data.size() / (bytes_per_sample * channels))
	var player := AudioStreamPlayer.new()
	player.name = "JeepEngineAudio"
	player.stream = stream
	player.bus = "Master"
	jeep.add_child(player)
	return player


func _escort_ratio() -> float:
	var total := maxf(1.0, float(state.get("total_length", 1.0)))
	var traveled := float(state.get("traveled", 0.0))
	return clampf(traveled / total, 0.0, 1.0)


func _start_clear() -> void:
	state["killed"] = 0
	state["spawned"] = 0
	_spawn_wave(6)


func _tick_clear() -> void:
	if _enemies_left_in_radius() == 0 and int(state.get("spawned", 0)) >= 3:
		_finish("СЕКТОР ЗАЧИЩЁН")


func _clear_ratio() -> float:
	var radius := float(params.get("radius", 220.0))
	var left := _enemies_left_in_radius()
	var total := maxi(1, int(state.get("spawned", 0)))
	return clampf(1.0 - float(left) / float(total), 0.0, 1.0)


func _start_deliver() -> void:
	var count := int(params.get("count", 3))
	state["delivered"] = 0
	state["shells"] = []
	for i in count:
		var shell: SupplyPickup = mission.spawn_supply(zone + Vector2(randf_range(-120.0, 120.0), randf_range(-90.0, 90.0)), 1)
		shell.picked_up.connect(_on_item_picked_up.bind(shell))
		state["shells"].append(shell)
		_spawned.append(shell)
	var gun: Node2D = mission.spawn_prop("artillery", zone + Vector2(300.0, 0.0), {})
	_spawned.append(gun)
	state["gun_pos"] = gun.global_position
	_spawn_wave(3)


func _tick_deliver(_delta: float) -> void:
	var carrier: PlayerEntity = state.get("carrier")
	if is_instance_valid(carrier):
		var gun_pos: Vector2 = state.get("gun_pos", zone + Vector2(300.0, 0.0))
		if carrier.global_position.distance_to(gun_pos) < 70.0:
			var amount := maxi(1, int(state.get("carrying_count", 1)))
			state["delivered"] = int(state.get("delivered", 0)) + amount
			state["carrying_count"] = 0
			state["carrier"] = null
			mission.set_carrying(carrier, false)
			mission.notify_objective_message(self, "СНАРЯД ДОСТАВЛЕН")
	if _delivered_count() >= int(params.get("count", 3)):
		mission.artillery_strike(zone, float(params.get("radius", 260.0)))
		_finish("СНАРЯДЫ ДОСТАВЛЕНЫ")


func _on_item_picked_up(_pickup: SupplyPickup, player: PlayerEntity, _result: Dictionary, item: Node) -> void:
	mission.set_carrying(player, true)
	state["carrier"] = player
	state["carrier_item"] = item
	state["carrying_count"] = int(state.get("carrying_count", 0)) + 1


func _delivered_count() -> int:
	return int(state.get("delivered", 0))


func _delivered_ratio() -> float:
	return float(_delivered_count()) / maxf(1.0, float(params.get("count", 3)))


func _start_upload() -> void:
	state["progress"] = 0.0
	var radio: Node2D = mission.spawn_prop("radio", zone, {})
	_spawned.append(radio)
	_spawn_wave(3)


func _tick_upload(delta: float) -> void:
	if mission.any_player_in_radius(zone, float(params.get("zone_radius", 60.0))):
		var upload_time := clampf(time_limit * 0.65, 12.0, 26.0)
		state["progress"] = float(state.get("progress", 0.0)) + delta / upload_time
		if float(state.get("progress", 0.0)) >= 1.0:
			_finish("ПОМЕХИ ЗАДАВЛЕНЫ")


func _start_breach() -> void:
	var wall: Array = []
	for i in 8:
		var b: Barrel = mission.spawn_barrel(zone + Vector2(float(i) * 28.0 - 98.0, 0.0))
		b.exploded.connect(_on_breach_barrel_exploded.bind(b))
		wall.append(b)
		_spawned.append(b)
	state["wall"] = wall
	_spawn_wave(3)


func _tick_breach() -> void:
	var wall: Array = state.get("wall", [])
	var left := 0
	for b in wall:
		if is_instance_valid(b) and not bool(b.get("is_exploded")):
			left += 1
	if left == 0:
		_finish("КОРИДОР ПРОБИТ")


func _on_breach_barrel_exploded(_barrel: Barrel, _pos: Vector2, _b: Node) -> void:
	pass


func _breach_ratio() -> float:
	var wall: Array = state.get("wall", [])
	if wall.is_empty():
		return 1.0
	var left := 0
	for b in wall:
		if is_instance_valid(b) and not bool(b.get("is_exploded")):
			left += 1
	return clampf(1.0 - float(left) / float(wall.size()), 0.0, 1.0)


func _start_search() -> void:
	var count := int(params.get("count", 3))
	state["delivered"] = 0
	for i in count:
		var cache: SupplyPickup = mission.spawn_supply(zone + Vector2(randf_range(-160.0, 160.0), randf_range(-120.0, 120.0)), 1)
		cache.picked_up.connect(_on_item_picked_up.bind(cache))
		_spawned.append(cache)
	var flag: Node2D = mission.spawn_prop("flag", zone, {})
	_spawned.append(flag)
	_spawn_wave(2)


func _tick_search(delta: float) -> void:
	# A carried cache is delivered when the carrier reaches the flag.
	var carrier: PlayerEntity = state.get("carrier")
	if is_instance_valid(carrier):
		var flag_pos: Vector2 = zone
		if carrier.global_position.distance_to(flag_pos) < 60.0:
			var amount := maxi(1, int(state.get("carrying_count", 1)))
			state["delivered"] = int(state.get("delivered", 0)) + amount
			state["carrying_count"] = 0
			state["carrier"] = null
			mission.set_carrying(carrier, false)
			mission.notify_objective_message(self, "СХРОН ДОСТАВЛЕН")
	if _delivered_count() >= int(params.get("count", 3)):
		_finish("ТАЙНИКИ СОБРАНЫ")


func _start_demolition() -> void:
	var count := maxi(1, int(params.get("count", 2)))
	state["planted"] = 0
	state["armed"] = false
	state["detonate_timer"] = 4.0
	var target: Node2D = mission.spawn_prop("demolition_target", zone, {})
	state["target_node"] = target
	_spawned.append(target)
	for i in count:
		var ang := TAU * float(i) / float(count)
		var pos := zone + Vector2(cos(ang), sin(ang)) * randf_range(120.0, 180.0)
		var charge: SupplyPickup = mission.spawn_supply(pos, 1)
		charge.picked_up.connect(_on_item_picked_up.bind(charge))
		_spawned.append(charge)
	_spawn_wave(3)


func _tick_demolition(delta: float) -> void:
	var count := maxi(1, int(params.get("count", 2)))
	if not bool(state.get("armed", false)):
		var carrier: PlayerEntity = state.get("carrier")
		if is_instance_valid(carrier):
			if carrier.global_position.distance_to(zone) <= float(params.get("zone_radius", 75.0)):
				var amount := maxi(1, int(state.get("carrying_count", 1)))
				state["planted"] = int(state.get("planted", 0)) + amount
				state["carrying_count"] = 0
				state["carrier"] = null
				mission.set_carrying(carrier, false)
				mission.notify_objective_message(self, "ЗАРЯД УСТАНОВЛЕН (%d/%d)" % [int(state.get("planted", 0)), count])
		if int(state.get("planted", 0)) >= count:
			state["armed"] = true
			mission.notify_objective_message(self, "ЗАРЯДЫ УСТАНОВЛЕНЫ — ОТОЙДИТЕ!")
		return
	var dt := float(state.get("detonate_timer", 4.0)) - delta
	state["detonate_timer"] = dt
	var safe_dist := float(params.get("radius", 180.0)) * 0.9
	var all_clear: bool = not mission.any_player_in_radius(zone, safe_dist)
	if (dt <= 0.0 and all_clear) or dt <= -2.0:
		mission.artillery_strike(zone, float(params.get("radius", 180.0)))
		var target_node: Node2D = state.get("target_node")
		if is_instance_valid(target_node):
			target_node.queue_free()
		_finish("ОБЪЕКТ ПОДОРВАН")


func _demolition_ratio() -> float:
	if bool(state.get("armed", false)):
		return 1.0
	var count := maxf(1.0, float(params.get("count", 2)))
	return clampf(float(state.get("planted", 0)) / count, 0.0, 1.0)


func _start_rescue() -> void:
	state["cage_opened"] = false
	state["open_progress"] = 0.0
	state["prisoners"] = []
	state["rescued"] = 0
	state["lost"] = 0
	var cage: Node2D = mission.spawn_prop("cage", zone, {})
	state["cage"] = cage
	_spawned.append(cage)
	_spawn_wave(3)


func _tick_rescue(delta: float) -> void:
	var count := maxi(1, int(params.get("count", 2)))
	if not bool(state.get("cage_opened", false)):
		var zr := float(params.get("zone_radius", 85.0))
		if mission.any_player_in_radius(zone, zr) or bool(state.get("force_open", false)):
			var prog := float(state.get("open_progress", 0.0)) + delta / 2.0
			state["open_progress"] = prog
			var cage: Node2D = state.get("cage")
			if is_instance_valid(cage):
				var bg := cage.get_node_or_null("CageProgressBg") as ColorRect
				var bar := cage.get_node_or_null("CageProgress") as ColorRect
				if bg != null:
					bg.visible = true
				if bar != null:
					bar.visible = true
					bar.size.x = 54.0 * clampf(prog, 0.0, 1.0)
			if prog >= 1.0:
				state["cage_opened"] = true
				if is_instance_valid(cage):
					cage.queue_free()
				var prisoners: Array = []
				for i in count:
					var offset := Vector2(float(i) * 28.0 - 14.0, 12.0)
					var pnode: Node2D = mission.spawn_prop("prisoner", zone + offset, {})
					_spawned.append(pnode)
					prisoners.append({
						"node": pnode,
						"hp": 80.0,
						"max_hp": 80.0,
						"rescued": false,
						"dead": false,
					})
				state["prisoners"] = prisoners
				mission.notify_objective_message(self, "ПЛЕННЫЕ ОСВОБОЖДЕНЫ — ВЕДИТЕ К ЭВАКУАЦИИ")
		return

	var prisoners: Array = state.get("prisoners", [])
	var extract_pos: Vector2 = mission.extract_pos if mission.get("extract_pos") is Vector2 else zone
	var alive_players: Array = mission.alive_players()
	var active_count := 0
	var rescued_count := 0
	var dead_count := 0
	for p in prisoners:
		if bool(p.get("rescued", false)):
			rescued_count += 1
			continue
		if bool(p.get("dead", false)):
			dead_count += 1
			continue
		var pnode: Node2D = p.get("node")
		if not is_instance_valid(pnode):
			p["dead"] = true
			dead_count += 1
			continue
		# Follow nearest alive player
		if not alive_players.is_empty():
			var target_pl: Node2D = alive_players[0]
			var best_d := pnode.global_position.distance_to(target_pl.global_position)
			for pl in alive_players:
				var d := pnode.global_position.distance_to((pl as Node2D).global_position)
				if d < best_d:
					best_d = d
					target_pl = pl
			if best_d > 65.0:
				var dir := (target_pl.global_position - pnode.global_position).normalized()
				pnode.global_position += dir * 110.0 * delta
		# Enemy damage check
		var hp := float(p.get("hp", 80.0))
		for e in mission.enemies():
			if is_instance_valid(e) and e.global_position.distance_to(pnode.global_position) < 45.0:
				hp -= 25.0 * delta
		p["hp"] = hp
		var hp_bar := pnode.get_node_or_null("HpBar") as ColorRect
		if hp_bar != null:
			hp_bar.size.x = 22.0 * clampf(hp / maxf(1.0, float(p.get("max_hp", 80.0))), 0.0, 1.0)
		if hp <= 0.0:
			p["dead"] = true
			pnode.queue_free()
			dead_count += 1
			mission.notify_objective_message(self, "ПЛЕННЫЙ ПОГИБ!")
			continue
		# Extraction check
		if pnode.global_position.distance_to(extract_pos) <= 140.0:
			p["rescued"] = true
			pnode.queue_free()
			rescued_count += 1
			mission.notify_objective_message(self, "ПЛЕННЫЙ ЭВАКУИРОВАН (%d/%d)" % [rescued_count, count])
			continue
		active_count += 1

	state["rescued"] = rescued_count
	state["lost"] = dead_count
	if active_count == 0:
		if rescued_count > 0:
			_finish("ПЛЕННЫЕ СПАСЕНЫ")
		else:
			fail("ПЛЕННЫЕ ПОГИБЛИ")


func _rescue_ratio() -> float:
	if not bool(state.get("cage_opened", false)):
		return clampf(float(state.get("open_progress", 0.0)) * 0.3, 0.0, 0.3)
	var count := maxf(1.0, float(params.get("count", 2)))
	return clampf(0.3 + 0.7 * float(state.get("rescued", 0)) / count, 0.0, 1.0)


func _start_nests() -> void:
	var count := clampi(int(params.get("count", 4)), 3, 5)
	var nests: Array = []
	for i in count:
		var ang := TAU * float(i) / float(count)
		var pos := zone + Vector2(cos(ang), sin(ang)) * randf_range(130.0, 200.0)
		var n_node: Node2D = mission.spawn_prop("nest", pos, {})
		_spawned.append(n_node)
		nests.append({
			"node": n_node,
			"pos": pos,
			"hp": 180.0,
			"max_hp": 180.0,
			"destroyed": false,
			"spawn_timer": randf_range(4.0, 7.0),
		})
	state["nests"] = nests
	_spawn_wave(3)


func _tick_nests(delta: float) -> void:
	var nests: Array = state.get("nests", [])
	var shots: Array[Vector2] = mission.projectile_positions()
	var alive_nests := 0
	for i in nests.size():
		var nest: Dictionary = nests[i]
		if bool(nest.get("destroyed", false)):
			continue
		var n_node: Node2D = nest.get("node")
		if not is_instance_valid(n_node):
			nest["destroyed"] = true
			continue
		var n_pos: Vector2 = nest.get("pos", zone)
		for s in shots:
			if s.distance_to(n_pos) < 38.0:
				damage_nest(i, 45.0)
				break
		if bool(nest.get("destroyed", false)):
			continue
		var st := float(nest.get("spawn_timer", 7.0)) - delta
		if st <= 0.0:
			st = 7.0
			if mission.has_method("spawn_zombie"):
				mission.spawn_zombie(n_pos + Vector2(randf_range(-30.0, 30.0), randf_range(-30.0, 30.0)), "normal")
		nest["spawn_timer"] = st
		alive_nests += 1
	if alive_nests == 0 and not nests.is_empty():
		_finish("ГНЁЗДА УНИЧТОЖЕНЫ")


func damage_nest(idx: int, amount: float) -> void:
	var nests: Array = state.get("nests", [])
	if idx < 0 or idx >= nests.size():
		return
	var nest: Dictionary = nests[idx]
	if bool(nest.get("destroyed", false)):
		return
	var hp := float(nest.get("hp", 180.0)) - amount
	nest["hp"] = hp
	var n_node: Node2D = nest.get("node")
	if is_instance_valid(n_node):
		var hp_bar := n_node.get_node_or_null("HpBar") as ColorRect
		if hp_bar != null:
			hp_bar.size.x = 42.0 * clampf(hp / maxf(1.0, float(nest.get("max_hp", 180.0))), 0.0, 1.0)
	if hp <= 0.0:
		nest["destroyed"] = true
		var n_pos: Vector2 = nest.get("pos", zone)
		if is_instance_valid(n_node):
			n_node.queue_free()
		mission.artillery_strike(n_pos, 90.0)
		mission.notify_objective_message(self, "ГНЕЗДО УНИЧТОЖЕНО (%d/%d)" % [_destroyed_nests_count(), _total_nests_count()])


func _destroyed_nests_count() -> int:
	var nests: Array = state.get("nests", [])
	var done_n := 0
	for nest in nests:
		if bool(nest.get("destroyed", false)):
			done_n += 1
	return done_n


func _total_nests_count() -> int:
	var nests: Array = state.get("nests", [])
	return maxi(1, nests.size()) if not nests.is_empty() else clampi(int(params.get("count", 4)), 3, 5)


func _nests_ratio() -> float:
	return float(_destroyed_nests_count()) / float(_total_nests_count())


func _start_blackbox_hack() -> void:
	state["progress"] = 0.0
	state["hack_duration"] = float(params.get("hack_duration", 45.0))
	state["elite_timer"] = 10.0
	state["fog_active"] = false
	var wreck: Node2D = mission.spawn_prop("plane_wreck", zone, {})
	_spawned.append(wreck)
	_spawn_wave(3)


func _tick_blackbox_hack(delta: float) -> void:
	var zr := float(params.get("zone_radius", 90.0))
	var in_zone: bool = mission.any_player_in_radius(zone, zr)
	if in_zone:
		if not bool(state.get("fog_active", false)):
			state["fog_active"] = true
			if mission.has_method("set_objective_fog"):
				mission.set_objective_fog(true)
			mission.notify_objective_message(self, "ВЗЛОМ НАЧАТ — ОПУСКАЕТСЯ ТУМАН")
		var dur := maxf(1.0, float(state.get("hack_duration", 45.0)))
		state["progress"] = float(state.get("progress", 0.0)) + delta / dur
	if bool(state.get("fog_active", false)):
		var et := float(state.get("elite_timer", 12.0)) - delta
		if et <= 0.0:
			et = 12.0
			if mission.has_method("queue_zombie_spawn"):
				if mission.has_method("pick_wave_monster_id"):
					mission.queue_zombie_spawn(mission.pick_wave_monster_id())
				else:
					mission.queue_zombie_spawn("brute")
		state["elite_timer"] = et
	if float(state.get("progress", 0.0)) >= 1.0:
		state["progress"] = 1.0
		if bool(state.get("fog_active", false)):
			state["fog_active"] = false
			if mission.has_method("set_objective_fog"):
				mission.set_objective_fog(false)
		_finish("ДАННЫЕ С САМОЛЁТА ПОЛУЧЕНЫ")


func _start_artillery_battery() -> void:
	var guns: Array = []
	for i in 3:
		var ang := TAU * float(i) / 3.0
		var pos := zone + Vector2(cos(ang), sin(ang)) * 150.0
		var g_node: Node2D = mission.spawn_prop("artillery", pos, {})
		_spawned.append(g_node)
		guns.append({
			"node": g_node,
			"pos": pos,
			"progress": 0.0,
			"done": false,
			"wave_sent": false,
		})
	state["guns"] = guns
	state["active_gun"] = 0
	state["gun_duration"] = float(params.get("gun_duration", 30.0))
	_spawn_wave(3)


func _tick_artillery_battery(delta: float) -> void:
	var guns: Array = state.get("guns", [])
	var active_idx := int(state.get("active_gun", 0))
	if active_idx >= guns.size():
		mission.artillery_strike(zone, 260.0)
		_finish("АРТИЛЛЕРИЯ НАВЕДЕНА")
		return
	var g: Dictionary = guns[active_idx]
	var g_pos: Vector2 = g.get("pos", zone)
	var zr := float(params.get("zone_radius", 90.0))
	if mission.any_player_in_radius(g_pos, zr):
		if not bool(g.get("wave_sent", false)):
			g["wave_sent"] = true
			_spawn_wave(3)
		var dur := maxf(1.0, float(state.get("gun_duration", 30.0)))
		var prog := float(g.get("progress", 0.0)) + delta / dur
		g["progress"] = prog
		if prog >= 1.0:
			g["progress"] = 1.0
			g["done"] = true
			active_idx += 1
			state["active_gun"] = active_idx
			mission.notify_objective_message(self, "ОРУДИЕ %d/3 ГОТОВО" % active_idx)
			if active_idx >= guns.size():
				mission.artillery_strike(zone, 260.0)
				_finish("АРТИЛЛЕРИЯ НАВЕДЕНА")


func _done_guns_count() -> int:
	var guns: Array = state.get("guns", [])
	var done_g := 0
	for g in guns:
		if bool(g.get("done", false)):
			done_g += 1
	return done_g


func _total_guns_count() -> int:
	var guns: Array = state.get("guns", [])
	return maxi(1, guns.size()) if not guns.is_empty() else 3


func _artillery_battery_ratio() -> float:
	return float(_done_guns_count()) / float(_total_guns_count())


# ==============================================================================
# Helpers
# ==============================================================================

func trigger_initial_wave() -> void:
	var prev := bool(state.get("spawn_enemies_on_start", true))
	state["spawn_enemies_on_start"] = true
	var amount := 3
	if mode == "clear":
		amount = 6
	elif mode == "boss" or mode == "defuse" or mode == "search":
		amount = 2
	_spawn_wave(amount)
	state["spawn_enemies_on_start"] = prev


func _spawn_wave(amount: int) -> void:
	if not bool(state.get("spawn_enemies_on_start", true)):
		return
	var spots := int(state.get("spawned", 0))
	for i in amount:
		var mult := float(params.get("enemy_mult", 1.0))
		var variant := "normal"
		var roll := randf()
		if mult >= 1.6 and roll < 0.22:
			variant = "brute"
		elif roll < 0.18:
			variant = "runner"
		if mission.has_method("queue_zombie_spawn"):
			mission.queue_zombie_spawn(variant)
		else:
			var pos: Vector2 = mission.get_edge_spawn_pos(zone.x) if mission.has_method("get_edge_spawn_pos") else (zone + Vector2(360.0 if (i % 2 == 0) else -360.0, randf_range(-160.0, 160.0)))
			var e: ZombieEntity = mission.spawn_zombie(pos, variant)
			if is_instance_valid(e):
				e.global_position = pos
		spots += 1
	state["spawned"] = spots
	if float(params.get("radius", 0.0)) > 0.0:
		state["spawned_in_radius"] = int(state.get("spawned_in_radius", 0)) + amount


func _enemies_left_in_radius() -> int:
	var radius := float(params.get("radius", 220.0))
	if radius <= 0.0:
		return 0
	return mission.enemies_in_radius(zone, radius).size()


func _finish(_reason: String) -> void:
	if done or failed:
		return
	done = true
	mission.complete_objective(self)


func fail(reason: String) -> void:
	if done or failed:
		return
	failed = true
	mission.fail_objective(self, reason)
