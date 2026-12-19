extends Node2D

# Character visuals now use composite AnimatedSprite2D rigs driven by
# assets/characters/boxhead_visual.gd instead of the old 2.5D projection
# sprites (VisualRoot/Sprite2D, TopContainer/TopSprite, flip_h, top rotation).

const PLAYER_GIJOE_FRAMES := "res://assets/characters/gijoe_frames.tres"
const PLAYER_GIJOE_SHADOW := "res://assets/characters/player_alt_shadow_frames.tres"
const PLAYER_BOND_FRAMES := "res://assets/characters/bond_frames.tres"
const PLAYER_BOND_SHADOW := "res://assets/characters/player_std_shadow_frames.tres"
const ZOMBIE_FRAMES := "res://assets/characters/zombie_frames.tres"
const ZOMBIE_SHADOW := "res://assets/characters/zombie_shadow_frames.tres"

func _ready() -> void:
	print("--- VERIFYING BOXHEAD ANIMATED CHARACTER VISUALS (8-DIRECTION SPRITEFRAMES) ---")

	var player_scene = load("res://entities/player.tscn")
	assert(player_scene != null, "player.tscn should load")
	var zombie_scene = load("res://entities/zombie.tscn")
	assert(zombie_scene != null, "zombie.tscn should load")

	# Expected 8-way direction index: dir8 = posmod(int(round(angle / (PI * 0.25))), 8)
	var directions := [
		{"dir": Vector2.RIGHT, "dir8": 0, "label": "RIGHT"},
		{"dir": Vector2(1, 1).normalized(), "dir8": 1, "label": "DOWN-RIGHT"},
		{"dir": Vector2.DOWN, "dir8": 2, "label": "DOWN"},
		{"dir": Vector2(-1, 1).normalized(), "dir8": 3, "label": "DOWN-LEFT"},
		{"dir": Vector2.LEFT, "dir8": 4, "label": "LEFT"},
		{"dir": Vector2(-1, -1).normalized(), "dir8": 5, "label": "UP-LEFT"},
		{"dir": Vector2.UP, "dir8": 6, "label": "UP"},
		{"dir": Vector2(1, -1).normalized(), "dir8": 7, "label": "UP-RIGHT"},
	]

	var p1 = player_scene.instantiate()
	p1.player_index = 1
	var p2 = player_scene.instantiate()
	p2.player_index = 2
	var z = zombie_scene.instantiate()

	var cases := [
		{"entity": p1, "label": "P1 (gijoe)", "prefix": "handgun_stand", "frames": PLAYER_GIJOE_FRAMES, "shadow": PLAYER_GIJOE_SHADOW},
		{"entity": p2, "label": "P2 (bond)", "prefix": "handgun_stand", "frames": PLAYER_BOND_FRAMES, "shadow": PLAYER_BOND_SHADOW},
		{"entity": z, "label": "Zombie", "prefix": "stand", "frames": ZOMBIE_FRAMES, "shadow": ZOMBIE_SHADOW},
	]

	for c in cases:
		var entity = c["entity"]
		var label: String = c["label"]
		add_child(entity)

		# 1. Rig node presence and script
		var visual_root = entity.get_node_or_null("VisualRoot")
		assert(visual_root != null, label + " must have VisualRoot")
		assert(visual_root.has_method("_sync_visuals"), label + " VisualRoot must use boxhead_visual.gd")
		var char_sprite = visual_root.get_node_or_null("CharacterSprite") as AnimatedSprite2D
		assert(char_sprite != null, label + " must have VisualRoot/CharacterSprite (AnimatedSprite2D)")
		var shadow_sprite = visual_root.get_node_or_null("ShadowSprite") as AnimatedSprite2D
		assert(shadow_sprite != null, label + " must have VisualRoot/ShadowSprite (AnimatedSprite2D)")
		assert(visual_root.has_node("AnimationHook"), label + " must have VisualRoot/AnimationHook")
		print("[PASS] %s rig nodes verified (VisualRoot, CharacterSprite, ShadowSprite, AnimationHook)" % label)

		# 2. Skin selection: right SpriteFrames for the character skin
		assert(char_sprite.sprite_frames != null, label + " CharacterSprite must have SpriteFrames")
		assert(char_sprite.sprite_frames.resource_path == c["frames"],
			"%s must use %s, got: %s" % [label, c["frames"], char_sprite.sprite_frames.resource_path])
		assert(shadow_sprite.sprite_frames != null, label + " ShadowSprite must have SpriteFrames")
		assert(shadow_sprite.sprite_frames.resource_path == c["shadow"],
			"%s shadow must use %s, got: %s" % [label, c["shadow"], shadow_sprite.sprite_frames.resource_path])
		print("[PASS] %s skin SpriteFrames verified (%s / %s)" % [label, c["frames"].get_file(), c["shadow"].get_file()])

		# 3. All 8 facing directions pick the matching animation and sync on the shadow
		for entry in directions:
			entity.facing_direction = entry["dir"]
			visual_root._sync_visuals(0.0)
			var expected_anim: String = "%s_%d" % [c["prefix"], entry["dir8"]]
			assert(char_sprite.sprite_frames.has_animation(expected_anim),
				"%s SpriteFrames missing animation %s" % [label, expected_anim])
			assert(char_sprite.sprite_frames.get_frame_count(expected_anim) > 0,
				"%s animation %s has no frames" % [label, expected_anim])
			assert(String(char_sprite.animation) == expected_anim,
				"%s facing %s should play %s, got %s" % [label, entry["label"], expected_anim, String(char_sprite.animation)])
			assert(shadow_sprite.sprite_frames.has_animation(expected_anim),
				"%s shadow SpriteFrames missing animation %s" % [label, expected_anim])
			assert(String(shadow_sprite.animation) == expected_anim,
				"%s shadow facing %s should play %s, got %s" % [label, entry["label"], expected_anim, String(shadow_sprite.animation)])
			print("[PASS] %s facing %s -> %s" % [label, entry["label"], expected_anim])

		entity.queue_free()

	print("--- ALL BOXHEAD VISUAL VERIFICATIONS PASSED SUCCESSFULLY ---")
	get_tree().quit(0)
