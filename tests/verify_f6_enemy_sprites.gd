extends Node2D

const ENEMY_IDS: Array[String] = [
	"runner",
	"screamer",
	"spitter",
	"swamper",
	"bomber",
	"tank",
	"queen",
]

const REQUIRED_ANIMS: Array[String] = [
	"stand_0", "stand_2", "stand_4", "stand_6",
	"walk_0", "walk_2", "walk_4", "walk_6",
	"attack_0", "attack_2", "attack_4", "attack_6",
	"dying_0", "dying_1", "dying_2", "dying_3",
	"dead_0", "dead_1", "dead_2", "dead_3",
]


func _ready() -> void:
	var errors: Array[String] = []

	for id: String in ENEMY_IDS:
		var png_path: String = "res://assets/enemies/%s_sheet.png" % id
		var abs_png: String = ProjectSettings.globalize_path(png_path)
		if not FileAccess.file_exists(abs_png):
			errors.append("Missing PNG: " + png_path)
		else:
			var img: Image = Image.load_from_file(abs_png)
			if img == null or img.is_empty():
				errors.append("Failed to load PNG: " + png_path)
			else:
				var expected_h: int = 1024 if id == "swamper" else 512
				if img.get_width() != 1280 or img.get_height() != expected_h:
					errors.append("Unexpected size for %s: %dx%d (expected 1280x%d)" % [png_path, img.get_width(), img.get_height(), expected_h])
				var opaque: int = 0
				for y: int in range(0, img.get_height(), 8):
					for x: int in range(0, img.get_width(), 8):
						if img.get_pixel(x, y).a > 0.1:
							opaque += 1
				if opaque == 0:
					errors.append("All pixels transparent in " + png_path)

		var tres_path: String = "res://assets/enemies/%s_frames.tres" % id
		var sf: SpriteFrames = load(tres_path) as SpriteFrames
		if sf == null:
			errors.append("Failed to load SpriteFrames: " + tres_path)
		else:
			for anim: String in REQUIRED_ANIMS:
				if not sf.has_animation(StringName(anim)):
					errors.append("%s missing anim %s" % [tres_path, anim])
			if id == "swamper":
				for d8: int in [1, 3, 5, 7]:
					var anim_name: StringName = StringName("walk_%d" % d8)
					if not sf.has_animation(anim_name):
						errors.append("%s missing diagonal anim %s" % [tres_path, String(anim_name)])
					else:
						var at: AtlasTexture = sf.get_frame_texture(anim_name, 0) as AtlasTexture
						var expected_y: float = float(d8 * 128)
						if at == null or at.region.position.y != expected_y:
							errors.append("%s %s wrong row y=%s (expected %s)" % [tres_path, String(anim_name), str(at.region.position.y if at != null else -1.0), str(expected_y)])

		var scene_path: String = "res://entities/%s.tscn" % id
		var packed: PackedScene = load(scene_path) as PackedScene
		if packed == null:
			errors.append("Failed to load scene: " + scene_path)
			continue
		var inst: Node = packed.instantiate()
		add_child(inst)
		var visual: Node = inst.get_node_or_null("VisualRoot")
		var cs: AnimatedSprite2D = inst.get_node_or_null("VisualRoot/CharacterSprite") as AnimatedSprite2D
		if visual == null or cs == null:
			errors.append("%s missing VisualRoot/CharacterSprite" % scene_path)
		else:
			if cs.sprite_frames == null or cs.sprite_frames.resource_path != tres_path:
				errors.append("%s wrong sprite_frames: %s" % [scene_path, str(cs.sprite_frames)])
			if "facing_direction" in inst:
				inst.set("facing_direction", Vector2.LEFT)
				visual.call("_sync_visuals", 0.0)
				if not cs.animation.ends_with("_4"):
					errors.append("%s facing LEFT did not select dir 4 (got %s)" % [scene_path, String(cs.animation)])
				inst.set("is_dead", true)
				visual.call("_sync_visuals", 0.0)
				if not cs.animation.begins_with("dying_"):
					errors.append("%s is_dead did not select dying_* (got %s)" % [scene_path, String(cs.animation)])
		inst.queue_free()

	if errors.is_empty():
		print("ALL F6 ENEMY SPRITES CHECKS PASSED")
		get_tree().quit(0)
	else:
		for e: String in errors:
			push_error(e)
			print("FAIL: " + e)
		get_tree().quit(1)
