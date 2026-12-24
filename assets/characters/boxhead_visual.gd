extends Node2D

## Visual controller for composite Boxhead characters (body+head+weapon + original XSI shadow).
## Reads facing_direction, velocity, active_weapon, is_dead, and attack signals from its parent entity.

const FRAMES_BY_SKIN := {
	"boxhead": "res://assets/characters/boxhead_frames.tres",
	"gijoe": "res://assets/characters/gijoe_frames.tres",
	"swat": "res://assets/characters/swat_frames.tres",
	"bond": "res://assets/characters/bond_frames.tres",
	"bambo": "res://assets/characters/bambo_frames.tres",
	"chief": "res://assets/characters/chief_frames.tres",
	"gordon": "res://assets/characters/gordon_frames.tres",
	"mando": "res://assets/characters/mando_frames.tres",
	"deadpool": "res://assets/characters/deadpool_frames.tres",
	"rambo": "res://assets/characters/rambo_frames.tres",
	"robocop": "res://assets/characters/robocop_frames.tres",
	"kratos": "res://assets/characters/kratos_frames.tres",
	"leon": "res://assets/characters/leon_frames.tres",
	"boykisser": "res://assets/characters/boykisser_frames.tres",
	"zombie": "res://assets/characters/zombie_frames.tres",
	"devil": "res://assets/characters/devil_frames.tres",
	"runner": "res://assets/enemies/runner_frames.tres",
	"screamer": "res://assets/enemies/screamer_frames.tres",
	"spitter": "res://assets/enemies/spitter_frames.tres",
	"swamper": "res://assets/enemies/swamper_frames.tres",
	"bomber": "res://assets/enemies/bomber_frames.tres",
	"tank": "res://assets/enemies/tank_frames.tres",
	"queen": "res://assets/enemies/queen_frames.tres",
}

const ENEMY_SKINS: Array[String] = ["zombie", "devil", "runner", "screamer", "spitter", "swamper", "bomber", "tank", "queen"]
const CUSTOM_ENEMY_SKINS: Array[String] = ["runner", "screamer", "spitter", "swamper", "bomber", "tank", "queen"]

const SHADOWS_BY_SKIN := {
	"boxhead": preload("res://assets/characters/player_std_shadow_frames.tres"),
	"gijoe": preload("res://assets/characters/player_alt_shadow_frames.tres"),
	"swat": preload("res://assets/characters/player_alt_shadow_frames.tres"),
	"bond": preload("res://assets/characters/player_std_shadow_frames.tres"),
	"bambo": preload("res://assets/characters/player_std_shadow_frames.tres"),
	"chief": preload("res://assets/characters/player_alt_shadow_frames.tres"),
	"gordon": preload("res://assets/characters/player_alt_shadow_frames.tres"),
	"mando": preload("res://assets/characters/player_alt_shadow_frames.tres"),
	"deadpool": preload("res://assets/characters/player_std_shadow_frames.tres"),
	"rambo": preload("res://assets/characters/player_std_shadow_frames.tres"),
	"robocop": preload("res://assets/characters/player_alt_shadow_frames.tres"),
	"kratos": preload("res://assets/characters/player_alt_shadow_frames.tres"),
	"leon": preload("res://assets/characters/player_std_shadow_frames.tres"),
	"boykisser": preload("res://assets/characters/player_std_shadow_frames.tres"),
	"zombie": preload("res://assets/characters/zombie_shadow_frames.tres"),
	"devil": preload("res://assets/characters/devil_shadow_frames.tres"),
	"runner": preload("res://assets/characters/zombie_shadow_frames.tres"),
	"screamer": preload("res://assets/characters/zombie_shadow_frames.tres"),
	"spitter": preload("res://assets/characters/zombie_shadow_frames.tres"),
	"swamper": preload("res://assets/characters/zombie_shadow_frames.tres"),
	"bomber": preload("res://assets/characters/zombie_shadow_frames.tres"),
	"tank": preload("res://assets/characters/zombie_shadow_frames.tres"),
	"queen": preload("res://assets/characters/zombie_shadow_frames.tres"),
}

@export_enum("auto", "boxhead", "gijoe", "swat", "bond", "bambo", "chief", "gordon", "mando", "deadpool", "rambo", "robocop", "kratos", "leon", "boykisser", "zombie", "devil", "runner", "screamer", "spitter", "swamper", "bomber", "tank", "queen") var character_skin: String = "auto":
	set(val):
		character_skin = val
		if is_inside_tree():
			_apply_skin()

@onready var char_sprite: AnimatedSprite2D = get_node_or_null("CharacterSprite")
@onready var shadow_sprite: AnimatedSprite2D = get_node_or_null("ShadowSprite")

static var _weapon_sprite_cache: Dictionary = {}

var _weapon_sprite: Sprite2D = null
var _body_rig: Node2D
var _ground_shadow: Sprite2D
var _queen_motion: ShaderMaterial
var _queen_spring_pos:float=0.0
var _queen_spring_vel:float=0.0
var _queen_time:float=0.0
var _active_skin: String = "gijoe"
var _base_scale: Vector2 = Vector2.ONE
var _zombie_variant: String = "normal"
var _sway_time: float = 0.0
var _attack_anim_timer: float = 0.0
var _death_started: bool = false
var _last_base_anim: String = ""
var _last_full_anim: String = ""


func _ready() -> void:
	_base_scale = scale
	_apply_skin()
	var parent := get_parent()
	if parent:
		if parent.has_signal("attacked_target"):
			parent.attacked_target.connect(_on_parent_attack)
		if parent.has_signal("acid_burst_fired"):
			parent.acid_burst_fired.connect(_on_queen_acid_burst)
		if parent.has_signal("fireball_shot"):
			parent.fireball_shot.connect(_on_parent_fireball)
		if "zombie_variant" in parent:
			set_zombie_variant(str(parent.get("zombie_variant")))
	if char_sprite:
		char_sprite.animation_finished.connect(_on_animation_finished)
	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.name = "WeaponOverlaySprite"
	_weapon_sprite.z_index = 2
	_weapon_sprite.centered = true
	_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_weapon_sprite.visible = false
	add_child(_weapon_sprite)
	_body_rig=load("res://assets/characters/rig_visual.gd").new()
	_body_rig.name="BodyParts"
	add_child(_body_rig)
	_body_rig.configure(_active_skin,char_sprite.scale,char_sprite.offset)
	_ground_shadow=Sprite2D.new()
	_ground_shadow.texture=load("res://assets/characters/contact_shadow.svg") as Texture2D
	_ground_shadow.z_index=-3
	add_child(_ground_shadow)
	_sync_visuals(0.0)


func set_skin(skin_name: String) -> void:
	character_skin = skin_name


func set_zombie_variant(variant: String) -> void:
	var norm := variant.strip_edges().to_lower()
	if norm not in ["normal", "runner", "brute"]:
		norm = "normal"
	_zombie_variant = norm
	_apply_zombie_variant_visuals(false, Vector2.DOWN, 0.0)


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
		if "monster_id" in parent:
			var mid: String = str(parent.get("monster_id")).strip_edges().to_lower()
			if not mid.is_empty() and FRAMES_BY_SKIN.has(mid):
				return mid
		if parent.is_in_group("devils"):
			return "devil"
		if parent.is_in_group("zombies"):
			return "zombie"
	return "gijoe"


func _apply_skin() -> void:
	_active_skin = _resolve_skin()
	if char_sprite and FRAMES_BY_SKIN.has(_active_skin):
		char_sprite.sprite_frames = load(FRAMES_BY_SKIN[_active_skin]) as SpriteFrames
	if shadow_sprite and SHADOWS_BY_SKIN.has(_active_skin):
		shadow_sprite.sprite_frames = SHADOWS_BY_SKIN[_active_skin]
	var is_custom_enemy: bool = _active_skin in CUSTOM_ENEMY_SKINS
	var anchor := Vector2(-48, -66) if _active_skin == "devil" else Vector2(-44, -54)
	if char_sprite:
		var frame := char_sprite.sprite_frames.get_frame_texture(&"stand_2",0)
		var legacy_width := 128.0 if is_custom_enemy else 192.0 if _active_skin=="devil" else 160.0
		var density := maxf(1.0,float(frame.get_width())/legacy_width) if frame else 1.0
		if is_custom_enemy:
			char_sprite.scale=Vector2(.75,.75)/density
			char_sprite.offset=Vector2(-64,-72)*density
		else:
			char_sprite.scale=Vector2(.5,.5)/density
			char_sprite.offset=anchor*2.0*density
		char_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		char_sprite.material = null
		_queen_motion=null
		if _active_skin=="queen":
			_queen_motion=ShaderMaterial.new()
			_queen_motion.shader=load("res://assets/enemies/queen_secondary_motion.gdshader") as Shader
			char_sprite.material=_queen_motion
	if shadow_sprite:
		shadow_sprite.scale = Vector2(0.5, 0.5)
		shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shadow_sprite.offset = anchor * 2.0
	if _body_rig:
		_body_rig.configure(_active_skin,char_sprite.scale,char_sprite.offset)
	_last_base_anim = ""
	_last_full_anim = ""
	if _active_skin == "zombie":
		_apply_zombie_variant_visuals(false, Vector2.DOWN, 0.0)
	else:
		scale = _base_scale
		if char_sprite:
			char_sprite.modulate = Color.WHITE
			char_sprite.speed_scale = 1.0
			char_sprite.skew = 0.0


func _apply_zombie_variant_visuals(moving: bool, facing: Vector2, delta: float) -> void:
	if _active_skin != "zombie" or not char_sprite:
		return
	match _zombie_variant:
		"runner":
			scale = Vector2(0.90, 1.05)
			char_sprite.modulate = Color(1.15, 0.92, 0.58, 1.0)
			char_sprite.speed_scale = 1.6
			var lean_dir := 1.0 if facing.x >= 0.0 else -1.0
			var target_skew := (0.14 * lean_dir) if moving else 0.0
			char_sprite.skew = lerpf(char_sprite.skew, target_skew, minf(1.0, delta * 12.0)) if delta > 0.0 else target_skew
		"brute":
			scale = Vector2(1.35, 1.15)
			char_sprite.modulate = Color(0.58, 0.68, 0.56, 1.0)
			char_sprite.speed_scale = 0.85
			if moving:
				_sway_time += delta * 5.0
				char_sprite.skew = sin(_sway_time) * 0.06
			else:
				_sway_time = 0.0
				char_sprite.skew = 0.0
		_:
			scale = Vector2.ONE
			char_sprite.modulate = Color.WHITE
			char_sprite.speed_scale = 1.0
			char_sprite.skew = 0.0


func _on_parent_attack(_target: Node2D, _damage: float) -> void:
	if _active_skin in ENEMY_SKINS:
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
	_update_queen_motion(delta)


func _on_queen_acid_burst(_queen:Node2D,_count:int)->void:
	_queen_spring_vel+=.10

func _update_queen_motion(delta:float)->void:
	if not _queen_motion or not char_sprite:
		return
	var frame:=char_sprite.sprite_frames.get_frame_texture(char_sprite.animation,char_sprite.frame) as AtlasTexture
	if not frame:
		return
	_queen_time+=delta*2.0
	var dt:=minf(delta,.033)
	var goal:=sin(_queen_time)*.004
	_queen_spring_vel+=((goal-_queen_spring_pos)*75.0-_queen_spring_vel*9.0)*dt
	_queen_spring_pos=clampf(_queen_spring_pos+_queen_spring_vel*dt,-.014,.014)
	var reg:=frame.region
	_queen_motion.set_shader_parameter("pose_rect",Vector4(reg.position.x,reg.position.y,reg.size.x,reg.size.y))
	_queen_motion.set_shader_parameter("spring_offset",_queen_spring_pos)

func _sync_visuals(delta: float) -> void:
	var parent := get_parent()
	if not parent or not char_sprite:
		return

	# Check if player_index changed at runtime
	var expected_skin := _resolve_skin()
	if expected_skin != _active_skin:
		_apply_skin()

	if _active_skin == "zombie" and "zombie_variant" in parent:
		var p_variant := str(parent.get("zombie_variant")).strip_edges().to_lower()
		if p_variant != _zombie_variant and p_variant in ["normal", "runner", "brute"]:
			_zombie_variant = p_variant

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
		var damaged:bool=_body_rig!=null and _body_rig.is_configured() and "limb_mask" in parent and int(parent.get("limb_mask"))!=0
		char_sprite.visible=not damaged
		if _body_rig:
			_body_rig.visible=damaged
			_body_rig.disable_hit_zones()
			if damaged:
				_body_rig.update_death_pose(delta,facing)
		if _weapon_sprite:
			_weapon_sprite.visible = false
		if _active_skin == "zombie":
			char_sprite.skew = 0.0
			char_sprite.speed_scale = 1.0
		if not _death_started:
			_death_started = true
			_play_anim("dying_%d" % dir4, "dying", false)
		return
	elif _death_started:
		_death_started = false

	var vel: Vector2 = parent.velocity if "velocity" in parent else Vector2.ZERO
	var moving := vel.length() > 5.0

	if _active_skin == "zombie":
		_apply_zombie_variant_visuals(moving, facing, delta)

	var base_anim := ""
	var full_anim := ""

	if _active_skin in ENEMY_SKINS:
		if _weapon_sprite:
			_weapon_sprite.visible = false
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

	_play_anim(full_anim,base_anim,true)
	var rig_ok:bool=_body_rig!=null and _body_rig.is_configured()
	char_sprite.visible=not rig_ok
	if shadow_sprite:
		shadow_sprite.visible=false if _ground_shadow else true
	if _ground_shadow:
		var width:float=_body_rig.shadow_width() if rig_ok else 42.0
		_ground_shadow.scale=Vector2(width/144.0,width*.37/56.0)
		_ground_shadow.position=_body_rig.ground_anchor() if rig_ok else Vector2.ZERO
		_ground_shadow.position.y-=position.y
	if rig_ok:
		var weapon=parent.get("active_weapon") if "active_weapon" in parent else null
		_body_rig.set_weapon_mode(str(weapon.weapon_id) if weapon else "")
		var radio:bool="stratagem_input_active" in parent and bool(parent.get("stratagem_input_active"))
		var crouch:bool=radio or ("is_crouching" in parent and bool(parent.get("is_crouching")))
		var throwing:float=float(parent.get("stratagem_throw_timer")) if "stratagem_throw_timer" in parent else 0.0
		_body_rig.set_call_pose(radio,crouch,throwing,delta)
		if parent.has_method("is_crawling"):
			_body_rig.set_crawling(parent.is_crawling())
		_body_rig.update_pose(dir8,facing,vel,_attack_anim_timer>0.0,_active_skin not in ENEMY_SKINS,delta,char_sprite.modulate)
	if _active_skin not in ENEMY_SKINS:
		_update_weapon_overlay(parent,facing)


func _get_weapon_sprite_tex(wid: String) -> Texture2D:
	if wid.is_empty():
		return null
	if _weapon_sprite_cache.has(wid):
		return _weapon_sprite_cache[wid] as Texture2D
	var path := "res://assets/weapons/held_hd/%s.png" % wid
	if not ResourceLoader.exists(path):
		path="res://assets/weapons/sprites/%s.png"%wid
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_weapon_sprite_cache[wid] = tex
	return tex


func _update_weapon_overlay(parent: Node, facing: Vector2) -> void:
	if not _weapon_sprite:
		return
	var wep = parent.get("active_weapon")
	var wid: String = str(wep.get("weapon_id")) if wep != null else ""
	var radio:bool="stratagem_input_active" in parent and bool(parent.get("stratagem_input_active"))
	var armed_beacon:bool="stratagem_holding" in parent and bool(parent.get("stratagem_holding"))
	var throwing:bool="stratagem_throw_timer" in parent and float(parent.get("stratagem_throw_timer"))>0.0
	var tex:Texture2D=load("res://assets/stratagems/visuals/radio.svg") as Texture2D if radio else load("res://assets/stratagems/visuals/beacon.svg") as Texture2D if armed_beacon else _get_weapon_sprite_tex(wid)
	if throwing:
		_weapon_sprite.visible=false
		return
	if tex == null:
		_weapon_sprite.visible = false
		return
	_weapon_sprite.texture = tex
	_weapon_sprite.visible = true
	var target_len:=10.5 if radio else 8.0 if armed_beacon else 30.0
	if not radio and not armed_beacon:
		if wid in ["pistol","m1911","sw_model_10","flare_gun","grenade","m26","m18_smoke","m34_wp","mine","claymore","dynamite"]:
			target_len=16.0
		elif wid in ["m60","m67_recoilless","rocket","railgun","m72_law","flamethrower_m2a1"]:
			target_len=35.0
		elif wid in ["uzi","m3_grease_gun","tunnel_rat","xm177"]:
			target_len=23.0
	var max_dim := maxf(float(tex.get_width()), 1.0)
	var sc := clampf(target_len / max_dim, 0.035, 1.0)
	_weapon_sprite.scale = Vector2(sc, sc)
	_weapon_sprite.position = _body_rig.hand_anchor(facing)+facing*(1.0 if radio or armed_beacon else target_len*.20) if _body_rig and _body_rig.is_configured() else Vector2(0,-14)+facing*10
	_weapon_sprite.rotation = 0.0 if radio or armed_beacon else facing.angle()
	_weapon_sprite.flip_v = (facing.x < 0.0)
	_weapon_sprite.z_index = -1 if facing.y < -0.5 else 2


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
