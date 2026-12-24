extends Node

var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("ASSERT_FAIL: " + msg)
		print("FAIL: " + msg)


func _ready() -> void:
	var sway_shader := load("res://world/missions/foliage_sway.gdshader") as Shader
	_assert(sway_shader != null, "foliage_sway.gdshader failed to load")

	var plan: Dictionary = MissionGenerator.generate(777, 1)
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan)
	add_child(room)

	var foliage_root := room.get_node_or_null("Foliage")
	_assert(foliage_root != null, "Foliage node missing")
	if foliage_root != null:
		var mmi_count := 0
		for child in foliage_root.get_children():
			if child is MultiMeshInstance2D:
				mmi_count += 1
				var mat := child.material as ShaderMaterial
				_assert(mat != null, "%s missing ShaderMaterial" % child.name)
				if mat != null:
					_assert(mat.shader == sway_shader, "%s has wrong shader" % child.name)
		_assert(mmi_count >= 1, "No MultiMeshInstance2D found under Foliage")

	var canopy_count := room.get_canopy_count()
	_assert(canopy_count > 0, "Expected at least 1 palm canopy entry")

	var props_root := room.get_node_or_null("Props")
	_assert(props_root != null, "Props node missing")
	var canopy_sprites_checked := 0
	for entry in room._canopy_entries:
		var spr := entry.get("sprite") as Sprite2D
		_assert(spr != null, "Canopy sprite is null")
		if spr != null:
			_assert(spr.z_index >= 10, "Canopy sprite z_index=%d expected >= 10" % spr.z_index)
			var mat := spr.material as ShaderMaterial
			_assert(mat != null and mat.shader == sway_shader, "Canopy sprite missing sway shader")
			canopy_sprites_checked += 1

	_assert(canopy_sprites_checked == canopy_count, "Mismatch in canopy sprite count")

	if canopy_count > 0:
		room.set_canopy_faded(0, true)
		await get_tree().create_timer(0.25).timeout
		var spr0 := room._canopy_entries[0].get("sprite") as Sprite2D
		_assert(spr0 != null and spr0.modulate.a < 0.5, "Canopy did not fade to < 0.5 alpha")
		room.set_canopy_faded(0, false)
		await get_tree().create_timer(0.25).timeout
		_assert(spr0 != null and spr0.modulate.a > 0.9, "Canopy did not restore alpha > 0.9")

	if _failures == 0:
		print("PASS verify_foliage_sway (canopies=%d)" % canopy_count)
		get_tree().quit(0)
	else:
		print("FAIL verify_foliage_sway (failures=%d)" % _failures)
		get_tree().quit(1)
