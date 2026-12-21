extends Node

const FAIL_PREFIX := "FAIL: "
var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error(FAIL_PREFIX + msg)
		print(FAIL_PREFIX + msg)


func _ready() -> void:
	_test_atmosphere_overlays()
	_test_hud_comms_jammed()
	_test_player_fever()
	_test_mission_world_modifier_flags_and_lifecycle()
	if _failures == 0:
		print("ALL MODIFIER EFFECTS TESTS PASSED")
		get_tree().quit(0)
	else:
		print("MODIFIER EFFECTS TESTS FAILED: %d" % _failures)
		get_tree().quit(1)


func _test_atmosphere_overlays() -> void:
	var atmo := AtmosphereLayer.new()
	add_child(atmo)
	atmo.configure([], "jungle", 2000.0, 2000.0, 12345, false)
	_assert(not atmo.is_fog_enabled(), "Fog should start disabled")
	_assert(not atmo.is_night_enabled(), "Night should start disabled")
	atmo.set_fog_enabled(true)
	atmo.set_night_enabled(true)
	_assert(atmo.is_fog_enabled(), "Fog should enable")
	_assert(atmo.is_night_enabled(), "Night should enable")
	atmo.set_fog_enabled(false)
	atmo.set_night_enabled(false)
	_assert(not atmo.is_fog_enabled(), "Fog should disable")
	_assert(not atmo.is_night_enabled(), "Night should disable")
	atmo.queue_free()


func _test_hud_comms_jammed() -> void:
	var hud := MissionHud.new()
	add_child(hud)
	_assert(not hud.is_comms_jammed(), "Comms should start unjammed")
	hud.set_comms_jammed(true)
	_assert(hud.is_comms_jammed(), "Comms should be jammed")
	if hud._minimap_corner != null:
		_assert(not hud._minimap_corner.visible, "Minimap corner must be hidden when jammed")
	hud.toggle_tactical_map()
	if hud._tactical_panel != null:
		_assert(not hud._tactical_panel.visible, "Tactical map must not open when jammed")
	hud.set_comms_jammed(false)
	_assert(not hud.is_comms_jammed(), "Comms should unjam")
	if hud._minimap_corner != null:
		_assert(hud._minimap_corner.visible, "Minimap corner should reappear when unjammed")
	hud.queue_free()


func _test_player_fever() -> void:
	var p_scene := load("res://entities/player.tscn") as PackedScene
	_assert(p_scene != null, "player.tscn should load")
	if p_scene == null:
		return
	var p: Node = p_scene.instantiate()
	add_child(p)
	_assert(float(p.get("fever_timer")) == 0.0, "fever_timer should start at 0")
	p.apply_fever(6.0)
	_assert(float(p.get("fever_timer")) >= 5.9, "apply_fever should set fever_timer")
	p.queue_free()


func _test_mission_world_modifier_flags_and_lifecycle() -> void:
	var mw_script := load("res://world/missions/mission_world.gd")
	var mw = mw_script.new()
	var states: Array[Dictionary] = [
		{
			"zone": Vector2(1000.0, 1000.0),
			"state": "hidden",
			"revealed": false,
			"effects_applied": false,
			"mods": [
				MissionModifiers.get_by_id("jammer"),
				MissionModifiers.get_by_id("horde"),
			],
		},
		{
			"zone": Vector2(2000.0, 2000.0),
			"state": "hidden",
			"revealed": false,
			"effects_applied": false,
			"mods": [
				MissionModifiers.get_by_id("no_air_support"),
				MissionModifiers.get_by_id("mined_village"),
			],
		},
	]
	mw.station_modifier_states = states
	mw.hazards = MissionHazards.new()
	add_child(mw.hazards)

	mw._refresh_active_modifiers()
	_assert(not mw.is_stratagems_blocked(), "jammer inactive while hidden")
	_assert(not mw.is_air_support_blocked(), "air support unblocked while hidden")
	var m_idle: Dictionary = mw.get_horde_spawn_multipliers()
	_assert(float(m_idle["interval_mult"]) == 1.0 and float(m_idle["max_alive_mult"]) == 1.0, "horde inactive while hidden")

	# Reveal station 0 (jammer + horde)
	mw.reveal_station_modifiers(0, false)
	_assert(mw.is_modifier_active("jammer"), "jammer should be active")
	_assert(mw.is_stratagems_blocked(), "jammer blocks stratagems")
	_assert(mw.is_air_support_blocked(), "jammer blocks air support")
	var m_horde: Dictionary = mw.get_horde_spawn_multipliers()
	_assert(float(m_horde["interval_mult"]) == 0.5 and float(m_horde["max_alive_mult"]) == 1.5, "horde multipliers active")

	# Sleep station 0
	mw.station_modifier_states[0]["state"] = "dormant"
	mw._refresh_active_modifiers()
	_assert(not mw.is_stratagems_blocked(), "jammer cleared when dormant")
	var m_sleep: Dictionary = mw.get_horde_spawn_multipliers()
	_assert(float(m_sleep["interval_mult"]) == 1.0, "horde cleared when dormant")

	# Reveal station 1 (no_air_support + mined_village)
	var before_punji: int = mw.hazards.punji_traps.size()
	var before_tw: int = mw.hazards.tripwires.size()
	mw.reveal_station_modifiers(1, false)
	_assert(mw.is_air_support_blocked() and not mw.is_stratagems_blocked(), "no_air_support blocks air only")
	var after_punji: int = mw.hazards.punji_traps.size()
	var after_tw: int = mw.hazards.tripwires.size()
	_assert(after_punji == before_punji + 4, "mined_village spawns 4 punji traps")
	_assert(after_tw == before_tw + 3, "mined_village spawns 3 tripwires")

	# Re-entering after dormant must NOT duplicate traps
	mw.station_modifier_states[1]["state"] = "dormant"
	mw._refresh_active_modifiers()
	mw.reveal_station_modifiers(1, false)
	_assert(mw.hazards.punji_traps.size() == after_punji, "mined_village must not duplicate punji traps")
	_assert(mw.hazards.tripwires.size() == after_tw, "mined_village must not duplicate tripwires")

	# Cleared disables effect
	mw.station_modifier_states[1]["state"] = "cleared"
	mw._refresh_active_modifiers()
	_assert(not mw.is_air_support_blocked(), "no_air_support cleared")

	mw.hazards.queue_free()
	mw.free()
