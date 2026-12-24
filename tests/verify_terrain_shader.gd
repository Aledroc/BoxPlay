extends Node

func _ready() -> void:
	await get_tree().process_frame
	var failures: Array[String] = []

	for tex_name in ["grass.png", "mud.png", "moss.png", "silt.png"]:
		var path := "res://assets/missions/terrain/%s" % tex_name
		var tex := load(path) as Texture2D
		if tex == null:
			failures.append("Missing texture: %s" % path)
		elif tex.get_width() != 512 or tex.get_height() != 512:
			failures.append("Wrong texture size for %s: %dx%d" % [path, tex.get_width(), tex.get_height()])

	var shader := load("res://world/missions/terrain.gdshader") as Shader
	if shader == null:
		failures.append("Failed to load res://world/missions/terrain.gdshader")

	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	add_child(room)
	room.configure_from_plan({"seed": 12345, "biome": "jungle"})
	await get_tree().process_frame

	var sector_art := room.get_node_or_null("SectorArt")
	if sector_art == null:
		failures.append("Missing SectorArt node")
	else:
		var terrain := sector_art.get_node_or_null("TerrainGround") as CanvasItem
		if terrain == null:
			failures.append("Missing SectorArt/TerrainGround CanvasItem")
		else:
			var mat := terrain.material as ShaderMaterial
			if mat == null or mat.shader == null:
				failures.append("TerrainGround missing ShaderMaterial or shader")
			else:
				for param in ["splat_tex", "detail_tex", "tex_grass", "tex_mud", "tex_moss", "tex_silt"]:
					if mat.get_shader_parameter(param) == null:
						failures.append("Shader param '%s' is null" % param)
		var sprite_count := 0
		for child in sector_art.get_children():
			if child is Sprite2D:
				sprite_count += 1
		if sprite_count >= 81:
			failures.append("Old 9x9 sprite grid still present (%d Sprite2D nodes)" % sprite_count)

	room.queue_free()
	await get_tree().process_frame

	if not failures.is_empty():
		for f in failures:
			push_error("FAIL: " + f)
		get_tree().quit(1)
		return

	print("PASS: verify_terrain_shader")
	get_tree().quit(0)
