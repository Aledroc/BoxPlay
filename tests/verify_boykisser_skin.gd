extends Node

## Cosmetic regression test: validates the selectable skin without running combat.
const BOYKISSER := preload("res://assets/characters/boykisser_frames.tres")
const REFERENCE := preload("res://assets/characters/gijoe_frames.tres")
const PLAYER_SCENE := preload("res://entities/player.tscn")
const MECH_TEXTURE := preload("res://assets/vehicles/boykisser_mech.png")
const MECH_ICON := preload("res://assets/stratagems/furry_mech.png")

var failed: Array[String] = []

func _check(condition: bool, message: String) -> void:
	if not condition:
		failed.append(message)

func _ready() -> void:
	_check(Settings.VALID_SKINS.has("boykisser"), "Settings cannot save Boykisser")
	_check(Settings._sanitize_player_skin("BOYKISSER") == "boykisser", "Settings rejects Boykisser")
	_check(NetworkManager.sanitize_skin_id("BOYKISSER") == "boykisser", "LAN rejects Boykisser")
	var found := false
	for option in LobbyWorld.SKIN_OPTIONS:
		if option["id"] == "boykisser":
			found = option["label"] == "BOYKISSER"
	_check(found, "Boykisser is missing from lobby selector")
	_check(BOYKISSER.get_animation_names().size() == REFERENCE.get_animation_names().size(), "Animation list differs from reference")
	for anim in REFERENCE.get_animation_names():
		_check(BOYKISSER.has_animation(anim), "Missing animation: " + anim)
		if BOYKISSER.has_animation(anim):
			_check(BOYKISSER.get_frame_count(anim) == REFERENCE.get_frame_count(anim), "Incorrect frame count: " + anim)
			for index in BOYKISSER.get_frame_count(anim):
				var frame := BOYKISSER.get_frame_texture(anim, index)
				_check(frame is AtlasTexture, "Missing atlas frame: " + anim)
				if frame is AtlasTexture:
					_check(frame.atlas != null and frame.atlas.resource_path.ends_with("boykisser_sheet.png"), "Wrong texture: " + anim)
	var player := PLAYER_SCENE.instantiate() as PlayerEntity
	player.skin_id = "boykisser"
	_check(player.get_resolved_skin_id() == "boykisser", "Player resets skin")
	var visual := player.get_node("VisualRoot")
	_check(visual._resolve_skin() == "boykisser", "Player visual resets skin")
	player.free()
	_check(MECH_TEXTURE.get_width() == 360 and MECH_TEXTURE.get_height() == 224, "Mech texture dimensions changed")
	_check(MECH_ICON.get_width() == 128 and MECH_ICON.get_height() == 128, "Mech icon dimensions changed")
	if failed.is_empty():
		print("PASS: BOYKISSER skin selector, player, LAN, all 104 animations, and both mech visuals")
		get_tree().quit(0)
	else:
		for message in failed:
			push_error(message)
		get_tree().quit(1)
