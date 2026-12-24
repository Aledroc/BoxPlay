extends Node2D


func _ready() -> void:
	var plan: Dictionary = MissionGenerator.generate(777, 1)
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan)
	add_child(room)

	var ok := true
	var atm: AtmosphereLayer = room.get_atmosphere()
	if atm == null:
		push_error("VERIFY_ATMOSPHERE_FAIL: room.get_atmosphere() is null")
		ok = false
	else:
		var ponds: Array = plan.get("ponds", [])
		var mist_count := atm.get_mist_emitter_count()
		if mist_count != ponds.size() or mist_count <= 0:
			push_error("VERIFY_ATMOSPHERE_FAIL: mist_count=%d expected=%d (>0)" % [mist_count, ponds.size()])
			ok = false
		if not atm.has_wildlife_emitter():
			push_error("VERIFY_ATMOSPHERE_FAIL: wildlife emitter missing")
			ok = false
		room.set_rain_enabled(true)
		if not atm.is_rain_enabled():
			push_error("VERIFY_ATMOSPHERE_FAIL: rain did not enable")
			ok = false
		room.set_rain_enabled(false)
		if atm.is_rain_enabled():
			push_error("VERIFY_ATMOSPHERE_FAIL: rain did not disable")
			ok = false

	if ok:
		print("VERIFY_ATMOSPHERE_PASS mist=%d" % atm.get_mist_emitter_count())
		get_tree().quit(0)
	else:
		get_tree().quit(1)
