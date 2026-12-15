extends SceneTree

func _init() -> void:
	print("=== RASTERIZING ROOM & PIECE SVGS TO PNG ===")
	var json_text := FileAccess.get_file_as_string("res://assets/rooms/rooms_data.json")
	var data: Dictionary = JSON.parse_string(json_text)
	var pieces_meta: Dictionary = data["pieces_meta"]
	var rooms: Dictionary = data["rooms"]

	var piece_solid_imgs: Dictionary = {}
	var piece_shadow_imgs: Dictionary = {}

	# 1. Rasterize all 9 Piece.* SVGs
	for piece_name in pieces_meta.keys():
		var pm: Dictionary = pieces_meta[piece_name]
		var slug: String = pm["slug"]
		for suffix in ["solid", "shadow"]:
			if suffix == "shadow" and not pm.get("has_shadow", false):
				continue
			var svg_path := "res://scratch/room_svgs/piece_%s_%s.svg" % [slug, suffix]
			var svg_bytes := FileAccess.get_file_as_bytes(svg_path)
			var img := Image.new()
			var err := img.load_svg_from_buffer(svg_bytes, 1.0)
			if err != OK:
				push_error("Failed to rasterize %s: %d" % [svg_path, err])
				quit(1)
				return
			var out_path := "res://assets/rooms/pieces/piece_%s_%s.png" % [slug, suffix]
			img.save_png(out_path)
			if suffix == "solid":
				piece_solid_imgs[piece_name] = img
			else:
				piece_shadow_imgs[piece_name] = img
		print("Rasterized piece: ", slug)

	# 2. Rasterize all 18 room floor SVGs + clean previews for 0001..0003
	for room_id in rooms.keys():
		var r: Dictionary = rooms[room_id]
		var svg_path := "res://scratch/room_svgs/%s_floor.svg" % room_id
		var svg_bytes := FileAccess.get_file_as_bytes(svg_path)
		var floor_img := Image.new()
		var err := floor_img.load_svg_from_buffer(svg_bytes, 1.0)
		if err != OK:
			push_error("Failed to rasterize %s: %d" % [svg_path, err])
			quit(1)
			return
		var out_floor := "res://assets/rooms/%s_floor.png" % room_id
		floor_img.save_png(out_floor)

		# Also save clean composite previews for room_0001_clean, room_0002, room_0003
		if room_id in ["room_0001", "room_0002", "room_0003"]:
			var preview := floor_img.duplicate() as Image
			preview.convert(Image.FORMAT_RGBA8)
			var pieces_arr: Array = r["pieces"]
			# Blit shadows first
			for pc in pieces_arr:
				var pname: String = pc["type"]
				if piece_shadow_imgs.has(pname):
					var pm: Dictionary = pieces_meta[pname]
					var ox: int = int(round(pc["x"] - pm["svg_origin"][0]))
					var oy: int = int(round(pc["y"] - pm["svg_origin"][1]))
					var sh_img: Image = piece_shadow_imgs[pname]
					preview.blend_rect(sh_img, Rect2i(Vector2i.ZERO, sh_img.get_size()), Vector2i(ox, oy))
			# Sort pieces by sort_y then blit solids
			var sorted_pieces := pieces_arr.duplicate()
			sorted_pieces.sort_custom(func(a, b): return a["sort_y"] < b["sort_y"])
			for pc in sorted_pieces:
				var pname: String = pc["type"]
				var pm: Dictionary = pieces_meta[pname]
				var ox: int = int(round(pc["x"] - pm["svg_origin"][0]))
				var oy: int = int(round(pc["y"] - pm["svg_origin"][1]))
				var sol_img: Image = piece_solid_imgs[pname]
				preview.blend_rect(sol_img, Rect2i(Vector2i.ZERO, sol_img.get_size()), Vector2i(ox, oy))

			var preview_name := "room_0001_clean.png" if room_id == "room_0001" else ("%s.png" % room_id)
			preview.save_png("res://assets/rooms/" + preview_name)
			if room_id == "room_0001":
				preview.save_png("res://assets/rooms/room_0001.png")

		print("Rasterized floor: ", room_id)

	print("=== RASTERIZATION COMPLETE ===")
	quit(0)
