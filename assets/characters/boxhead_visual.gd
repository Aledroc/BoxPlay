extends Node2D

## Visual controller for composite Boxhead characters (body+head+weapon + original XSI shadow).
## Reads facing_direction, velocity, active_weapon, is_dead, and attack signals from its parent entity.

const FRAMES_BY_SKIN := {
	"gijoe": preload("res://assets/characters/gijoe_frames.tres"),
	"swat": preload("res://assets/characters/swat_frames.tres"),
	"bond": preload("res://assets/characters/bond_frames.tres"),
	"bambo": preload("res://assets/characters/bambo_frames.tres"),
	"zombie": preload("res://assets/characters/zombie_frames.tres"),
	"devil": preload("res://assets/characters/devil_frames.tres"),
}

const SHADOWS_BY_SKIN := {
	"gijoe": preload("res://assets/characters/player_alt_shadow_frames.tres"),
	"swat": preload("res://assets/characters/player_alt_shadow_frames.tres"),
	"bond": preload("res://assets/characters/player_std_shadow_frames.tres"),
	"bambo": preload("res://assets/characters/player_std_shadow_frames.tres"),
	"zombie": preload("res://assets/characters/zombie_shadow_frames.tres"),
	"devil": preload("res://assets/characters/devil_shadow_frames.tres"),
}

@export_enum("auto", "gijoe", "swat", "bond", "bambo", "zombie", "devil") var character_skin: String = "auto":
	set(val):
		character_skin = val
		if is_inside_tree():
			_apply_skin()

@onready var char_sprite: AnimatedSprite2D = get_node_or_null("CharacterSprite")
@onready var shadow_sprite: AnimatedSprite2D = get_node_or_null("ShadowSprite")

var _active_skin: String = "gijoe"
var _attack_anim_timer: float = 0.0
var _death_started: bool = false
var _last_base_anim: String = ""
var _last_full_anim: String = ""


func _ready() -> void:
	_apply_skin()
	var parent := get_parent()
	if parent:
		if parent.has_signal("attacked_target"):
			parent.attacked_target.connect(_on_parent_attack)
		if parent.has_signal("fireball_shot"):
			parent.fireball_shot.connect(_on_parent_fireball)
	if char_sprite:
		char_sprite.animation_finished.connect(_on_animation_finished)
	_sync_visuals(0.0)


func set_skin(skin_name: String) -> void:
	character_skin = skin_name


func _resolve_skin() -> String:
	if character_skin != "auto" and FRAMES_BY_SKIN.has(character_skin):
		return character_skin
	var parent := get_parent()
	if parent:
		if "skin_id" in parent:
			var sid := str(parent.get("skin_id")).strip_edges().to_lower()
			if not sid.is_empty() and FRAMES_BY_SKIN.has(sid):
				return sid
		if "player_index" in parent:
			match int(parent.player_index):
				1: return "gijoe"
				2: return "bond"
				3: return "swat"
				4: return "bambo"
				_: return "gijoe"
		if parent.is_in_group("devils"):
			return "devil"
		if parent.is_in_group("zombies"):
			return "zombie"
	return "gijoe"


func _apply_skin() -> void:
	_active_skin = _resolve_skin()
	if char_sprite and FRAMES_BY_SKIN.has(_active_skin):
		char_sprite.sprite_frames = FRAMES_BY_SKIN[_active_skin]
	if shadow_sprite and SHADOWS_BY_SKIN.has(_active_skin):
		shadow_sprite.sprite_frames = SHADOWS_BY_SKIN[_active_skin]
	var anchor := Vector2(-48, -66) if _active_skin == "devil" else Vector2(-44, -54)
	if char_sprite:
		char_sprite.offset = anchor
	if shadow_sprite:
		shadow_sprite.offset = anchor
	_last_base_anim = ""
	_last_full_anim = ""


func _on_parent_attack(_target: Node2D, _damage: float) -> void:
	if _active_skin == "zombie":
		_attack_anim_timer = 0.5


func _on_parent_fireball(_fireball: Node2D) -> void:
	if _active_skin == "devil":
		_attack_anim_timer = 0.5


func _on_animation_finished() -> void:
	if _death_started and char_sprite and char_sprite.animation.begins_with("dying_"):
		var dir_suffix := char_sprite.animation.substr(6)
		var dead_anim := "dead_" + dir_suffix
		_play_anim(dead_anim, "dead", false)


func _process(delta: float) -> void:
	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	_sync_visuals(delta)


func _sync_visuals(_delta: float) -> void:
	var parent := get_parent()
	if not parent or not char_sprite:
		return

	# Check if player_index changed at runtime
	var expected_skin := _resolve_skin()
	if expected_skin != _active_skin:
		_apply_skin()

	# Keep VisualRoot upright and keep Shadow grounded even during waddle bounce
	rotation = 0.0
	if shadow_sprite:
		shadow_sprite.position.y = -position.y

	var facing: Vector2 = parent.facing_direction if "facing_direction" in parent else Vector2.DOWN
	var angle := facing.angle()
	var dir8 := posmod(int(round(angle / (PI * 0.25))), 8)
	var dir4 := posmod(int(round(angle / (PI * 0.5))), 4)

	var dead: bool = bool(parent.get("is_dead"))
	if dead:
		if not _death_started:
			_death_started = true
			_play_anim("dying_%d" % dir4, "dying", false)
		return
	elif _death_started:
		_death_started = false

	var vel: Vector2 = parent.velocity if "velocity" in parent else Vector2.ZERO
	var moving := vel.length() > 5.0

	var base_anim := ""
	var full_anim := ""

	if _active_skin in ["zombie", "devil"]:
		if _attack_anim_timer > 0.0:
			base_anim = "attack"
		elif moving:
			base_anim = "walk"
		else:
			base_anim = "stand"
		full_anim = "%s_%d" % [base_anim, dir8]
	else:
		var prefix := _get_weapon_prefix(parent)
		var state := "walk" if moving else "stand"
		base_anim = prefix + state
		full_anim = "%s_%d" % [base_anim, dir8]

	_play_anim(full_anim, base_anim, true)


func _get_weapon_prefix(parent: Node) -> String:
	var wep = parent.get("active_weapon")
	if wep == null:
		return "handgun_"
	var wid: String = str(wep.get("weapon_id"))
	match wid:
		"pistol":
			return "handgun_"
		"shotgun":
			return "shotgun_"
		"uzi":
			return "uzi_"
		"rocket":
			return "rocket_"
		"railgun":
			return "railgun_"
		_:
			return ""


func _play_anim(full_anim: String, base_anim: String, preserve_frame_on_turn: bool) -> void:
	if not char_sprite or not char_sprite.sprite_frames:
		return
	if not char_sprite.sprite_frames.has_animation(full_anim):
		return
	if full_anim == _last_full_anim:
		return

	var keep_frame := preserve_frame_on_turn and (base_anim == _last_base_anim) and char_sprite.is_playing()
	var prev_frame := char_sprite.frame
	var prev_prog := char_sprite.frame_progress

	char_sprite.play(full_anim)
	if shadow_sprite and shadow_sprite.sprite_frames and shadow_sprite.sprite_frames.has_animation(full_anim):
		shadow_sprite.play(full_anim)

	if keep_frame:
		var frame_count := char_sprite.sprite_frames.get_frame_count(full_anim)
		if frame_count > 0:
			var clamped_frame := prev_frame % frame_count
			char_sprite.set_frame_and_progress(clamped_frame, prev_prog)
			if shadow_sprite and shadow_sprite.sprite_frames and shadow_sprite.sprite_frames.has_animation(full_anim):
				shadow_sprite.set_frame_and_progress(clamped_frame, prev_prog)

	_last_base_anim = base_anim
	_last_full_anim = full_anim
