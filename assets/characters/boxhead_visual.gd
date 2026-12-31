extends Node2D

const LOBBY_SEATED_VISUAL:=preload("res://assets/characters/lobby_seated_visual.gd")
var _seat_contacts:Array[Sprite2D]=[]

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
static var _held_art_tip_cache: Dictionary = {}
static var _held_art_layout_cache:Dictionary={}

var _weapon_sprite: Sprite2D = null
var _dual_weapon_sprite:Sprite2D=null
var _weapon_branch_id: String = ""
var _weapon_branch_weapon_id: String = ""
var _weapon_branch_color: Color = Color.TRANSPARENT
var _weapon_branch_overlay: Node2D = null
var _branch_fx_time: float = 0.0
var _branch_overlay_len: float = 28.0
var _branch_overlay_muzzle: Vector2 = Vector2(14.0, -1.0)
var _branch_overlay_dirty: bool = false
var _body_rig: Node2D
var _backwear_board:Node2D
var _backwear_id:=""
var _backwear_age:=-1.
var _backwear_fit_at_ms:=0
const BACKWEAR_BOARDS:Dictionary={
 "prc25":"res://assets/stratagems/supply_flight/profile_study/pose_board.gd",
 "flak_m69":"res://assets/stratagems/vest_study/pose_board.gd",
 "pack_supply":"res://assets/stratagems/supply_flight/profile_study/pose_board.gd",
 "pack_medical":"res://assets/stratagems/supply_flight/profile_study/pose_board.gd",
 "pack_repair":"res://assets/stratagems/supply_flight/profile_study/pose_board.gd",
 "pack_survey":"res://assets/stratagems/supply_flight/profile_study/pose_board.gd",
 "pack_courier":"res://assets/stratagems/supply_flight/profile_study/pose_board.gd",
 "pack_screen":"res://assets/stratagems/supply_flight/profile_study/pose_board.gd"
}
var _ground_shadow: Sprite2D
var _actor_sky_shadow:Polygon2D
var _actor_light_occluder:LightOccluder2D
var _illustration_light:ShaderMaterial
const GROUND_EMERGENCE_FX:=preload("res://effects/ground_emergence.gd")
var _ground_emerge_active:=false
var _ground_fx_started:=false
var _ground_rig_origin:=Vector2.ZERO
var _ground_frame_origin:=Vector2.ZERO
var _silhouette_timer:=0.0
var _idle_shadow_key:=""
var _shadow_phase_initialized:=false
# Keep the existing 5 Hz pose-contour refresh at normal frame rates.
# In a saturated crowd, avoid spending every other rendered frame on another
# identical-class contour union. The existing shadow still tracks its actor.
const CROWD_SHADOW_MIN_FRAMES:=5
var _shadow_last_shape_frame:=-1000
var _shadow_last_pose_key:=-1
var _queen_motion: ShaderMaterial
var _queen_spring_pos:float=0.0
var _queen_spring_vel:float=0.0
var _queen_spring_secondary:float=0.0
var _queen_secondary_vel:float=0.0
var _queen_time:float=0.0
var _queen_gait_phase:=0.
var _queen_gait_strength:=0.
var _queen_cast_fx:QueenAcidCast
var _queen_cast_release:=0.0
var _queen_cast_dir:=Vector2.RIGHT
var _queen_anchor_cache:Dictionary={}
var _active_skin: String = "gijoe"
var _base_scale: Vector2 = Vector2.ONE
var _zombie_variant: String = "normal"
var _sway_time: float = 0.0
var _attack_anim_timer: float = 0.0
var _offscreen_pose_delta:float=0.
var _crowd_pose_phase_active:=false
var _crowd_first_pose_due:=0.
var _acid_visual_direction:=Vector2.ZERO
var _death_started: bool = false
var _step_swing:Dictionary={}
var _step_crawl_phase:float=-1.
var _step_sequence:int=0
var _step_cooldown:float=0.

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
		if parent.has_signal("acid_charge_started"):
			parent.acid_charge_started.connect(_on_queen_charge_started)
		if parent.has_signal("fireball_shot"):
			parent.fireball_shot.connect(_on_parent_fireball)
		if parent.has_signal("acid_spat"):parent.connect("acid_spat",_on_infected_acid_release)
		if parent.has_signal("grabbed_target"):parent.connect("grabbed_target",_on_infected_grab)
		if parent.has_signal("charge_impact"):parent.connect("charge_impact",_on_infected_charge_impact)
		if "zombie_variant" in parent:
			set_zombie_variant(str(parent.get("zombie_variant")))
	if char_sprite:
		char_sprite.animation_finished.connect(_on_animation_finished)
	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.name = "WeaponOverlaySprite"
	_weapon_sprite.z_index = 2
	_weapon_sprite.centered = true
	# Held art is animated in _process, not a physics transform. Interpolating
	# a newly created sprite from identity exposes the full-resolution image
	# for a rendered frame before the correct hand-sized transform.
	_weapon_sprite.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	_weapon_sprite.scale=Vector2.ONE*.01
	_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_weapon_sprite.visible = false
	add_child(_weapon_sprite)
	var rig_path:="res://assets/characters/enemy_reference_rig.gd" if _active_skin in ENEMY_SKINS else "res://assets/characters/hero_reference_rig.gd"
	_body_rig=load(rig_path).new()
	_body_rig.name="BodyParts"
	add_child(_body_rig)
	_body_rig.configure(_active_skin,char_sprite.scale,char_sprite.offset)
	_ground_shadow=Sprite2D.new()
	_ground_shadow.texture=load("res://assets/characters/contact_shadow.svg") as Texture2D
	_ground_shadow.z_index=-3
	_ground_shadow.name="GroundContactAnchor"
	_ground_shadow.hide()
	add_child(_ground_shadow)
	_illustration_light=GameGroundShadow.illustration_material()
	if _body_rig:
		for sprite in _body_rig.illustration_sprites():sprite.material=_illustration_light
	_weapon_sprite.material=_illustration_light
	_actor_sky_shadow=GameGroundShadow.actor_cast(self)
	_actor_light_occluder=GameGroundShadow.body_occluder(self)
	_sync_visuals(0.0)
	reset_physics_interpolation()


func set_skin(skin_name: String) -> void:
	character_skin = skin_name


func set_weapon_branch(w_id: String, b_id: String, accent: Color) -> void:
	var norm_w := w_id.strip_edges().to_lower()
	var norm_b := b_id.strip_edges().to_lower()
	if _weapon_branch_weapon_id == norm_w and _weapon_branch_id == norm_b and _weapon_branch_color == accent:
		return
	_weapon_branch_weapon_id = norm_w
	_weapon_branch_id = norm_b
	_weapon_branch_color = accent
	_branch_overlay_dirty = true
	if _weapon_branch_id.is_empty():
		_hide_weapon_branch_overlay()
	else:
		_ensure_weapon_branch_overlay()
		if is_instance_valid(_weapon_branch_overlay):
			_weapon_branch_overlay.queue_redraw()
	queue_redraw()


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
	_clear_backwear_visual()
	_step_swing.clear()
	_step_crawl_phase=-1.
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
	_idle_shadow_key=""
	_shadow_last_shape_frame=-1000;_shadow_last_pose_key=-1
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
			if scale!=Vector2(0.90,1.05):scale=Vector2(0.90,1.05)
			char_sprite.modulate = Color(1.15, 0.92, 0.58, 1.0)
			char_sprite.speed_scale = 1.6
			var lean_dir := 1.0 if facing.x >= 0.0 else -1.0
			var target_skew := (0.14 * lean_dir) if moving else 0.0
			var skew_value:=lerpf(char_sprite.skew, target_skew, minf(1.0, delta * 12.0)) if delta > 0.0 else target_skew
			if char_sprite.skew!=skew_value:char_sprite.skew=skew_value
		"brute":
			if scale!=Vector2(1.35,1.15):scale=Vector2(1.35,1.15)
			char_sprite.modulate = Color(0.58, 0.68, 0.56, 1.0)
			char_sprite.speed_scale = 0.85
			if moving:
				_sway_time += delta * 5.0
				var sway:=sin(_sway_time)*0.06
				if char_sprite.skew!=sway:char_sprite.skew=sway
			else:
				_sway_time = 0.0
				if char_sprite.skew!=0.0:char_sprite.skew=0.0
		_:
			if scale!=Vector2.ONE:scale=Vector2.ONE
			char_sprite.modulate = Color.WHITE
			char_sprite.speed_scale = 1.0
			if char_sprite.skew!=0.0:char_sprite.skew=0.0


func _on_parent_attack(_target: Node2D, _damage: float) -> void:
	if _active_skin in ENEMY_SKINS:
		_attack_anim_timer = 0.5


func _on_parent_fireball(_fireball: Node2D) -> void:
	if _active_skin == "devil":
		_attack_anim_timer = 0.5


func _on_infected_acid_release(_source:Node2D,_projectile:Node2D,direction:Vector2)->void:
	_acid_visual_direction=direction.normalized()
	_attack_anim_timer=.42

func _on_infected_grab(_source:Node2D,_target:Node2D)->void:
	_attack_anim_timer=.45

func _on_infected_charge_impact(_source:Node2D,_target:Node2D,_damage:float)->void:
	_attack_anim_timer=.48


static var _vis_players_frame: int = -1
static var _vis_vp_rect: Rect2 = Rect2()
static var _vis_cam_valid: bool = false
static var _vis_players: Array = []
static var _vis_enemy_count: int = 0
var _very_far_lod: bool = false

func _on_animation_finished() -> void:
	if _death_started and char_sprite and char_sprite.animation.begins_with("dying_"):
		var dir_suffix := char_sprite.animation.substr(6)
		var dead_anim := "dead_" + dir_suffix
		_play_anim(dead_anim, "dead", false)
		# Reference rigs are advanced by _process, not the legacy sprite.
		# A player can also resurrect on the same actor instance.
		var reference_pose:bool=is_instance_valid(_body_rig) and _body_rig.is_configured()
		if not reference_pose and not get_parent() is PlayerEntity:set_process(false)


func _process(delta: float) -> void:
	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	var actor:=get_parent()
	if actor is CreatureBase:actor.tick_replica_ground_emerge(delta)
	# Distance/offscreen LOD for non-player actors and network puppets.
	if actor and (actor.has_meta("network_visual_puppet") or not (actor is PlayerEntity)):
		var proc_frame := Engine.get_process_frames()
		if proc_frame != _vis_players_frame:
			_vis_players_frame = proc_frame
			var vp := get_viewport()
			var cam := vp.get_camera_2d() if vp else null
			_vis_cam_valid = cam != null
			_vis_vp_rect = vp.get_visible_rect().grow(220.0) if vp else Rect2()
			_vis_players = get_tree().get_nodes_in_group("players") if is_inside_tree() else []
			_vis_enemy_count = get_tree().get_nodes_in_group("enemies").size() if is_inside_tree() else 0
		if _vis_cam_valid:
			var canvas_pos := get_global_transform_with_canvas().origin
			if not _vis_vp_rect.has_point(canvas_pos):
				# Returning to the view must keep the original immediate
				# accumulated-pose update, not wait for a new phase offset.
				_crowd_first_pose_due=0.
				if visible:
					visible = false
				_offscreen_pose_delta = minf(_offscreen_pose_delta + delta, 0.24)
				return
			if not visible:
				visible = true
		var step := 0.0
		var min_dist_sq := INF
		if actor is Node2D and is_inside_tree():
			var actor_pos := (actor as Node2D).global_position
			for pl in _vis_players:
				if is_instance_valid(pl) and pl is Node2D:
					if pl is CreatureBase and (pl as CreatureBase).is_dead:
						continue
					min_dist_sq = minf(min_dist_sq, actor_pos.distance_squared_to((pl as Node2D).global_position))
			if min_dist_sq > 722500.0:
				step = 0.15
			elif min_dist_sq > 202500.0 or _vis_enemy_count > 60:
				step = 0.033
			elif _vis_enemy_count > 24:
				step = 0.022
		_very_far_lod = (_active_skin in ENEMY_SKINS) and (not _vis_players.is_empty()) and (min_dist_sq > 950.0 * 950.0)
		# In a densely populated view, all 30 Hz poses used to become
		# due on the same render frame. Offset only the first deadline;
		# subsequent intervals and real accumulated delta are unchanged.
		# Never fake elapsed time, change collision shape cadence or wait
		# to restore an already visible/offscreen-returned pose.
		var phased:=(_vis_enemy_count>60 and is_equal_approx(step,.033))
		if phased and not _crowd_pose_phase_active:
			_crowd_pose_phase_active=true
			var identity:=int(actor.get_meta("gait_visual_id",actor.get_meta("net_id",actor.get_instance_id())))
			_crowd_first_pose_due=step*.5 if posmod(identity,17)<8 and _offscreen_pose_delta<step*.5 else step
		elif not phased:
			_crowd_pose_phase_active=false
			_crowd_first_pose_due=0.
		if step > 0.0:
			_offscreen_pose_delta += delta
			var due:=_crowd_first_pose_due if _crowd_first_pose_due>0. else step
			if _offscreen_pose_delta < due:
				return
			_crowd_first_pose_due=0.
			delta = minf(_offscreen_pose_delta, 0.24)
		elif _offscreen_pose_delta > 0.0:
			delta = minf(delta + _offscreen_pose_delta, 0.12)
	_offscreen_pose_delta = 0.0
	_sync_visuals(delta)
	_update_queen_motion(delta)


func _on_queen_charge_started(queen:Node2D,target:Vector2)->void:
	_queen_cast_dir=(target-queen.global_position).normalized()
	_attack_anim_timer=.48

func _on_queen_acid_burst(queen:Node2D,_count:int)->void:
	if queen and "facing_direction" in queen:_queen_cast_dir=queen.get("facing_direction")
	_queen_cast_release=.40
	_attack_anim_timer=.45
	_queen_spring_vel+=.22
	_queen_secondary_vel+=.17

func get_queen_mouth_world(facing:Vector2)->Vector2:
	if not char_sprite or not char_sprite.sprite_frames:return global_position+facing*24.0
	var frame:=char_sprite.sprite_frames.get_frame_texture(char_sprite.animation,char_sprite.frame)
	if not frame:return global_position+facing*24.0
	var key: String = "%s:%d"%[str(char_sprite.animation),char_sprite.frame]
	var used:=Rect2(Vector2.ZERO,Vector2(frame.get_width(),frame.get_height()))
	if not _queen_anchor_cache.has(key):
		var img:=frame.get_image()
		if img and not img.is_empty():
			var bb:=img.get_used_rect()
			if bb.size.x>0:used=Rect2(bb)
		_queen_anchor_cache[key]=used
	else:used=_queen_anchor_cache[key]
	var direction:=posmod(roundi(facing.angle()/(PI*.25)),8)
	var frac:=Vector2(.365 if direction in [3,4,5,6] else .635,.175)
	return char_sprite.to_global(char_sprite.offset+used.position+used.size*frac)

var _queen_heat:=0.
var _last_scorch:=0
func _update_queen_motion(delta:float)->void:
	if not _queen_motion or not char_sprite:
		return
	var frame:=char_sprite.sprite_frames.get_frame_texture(char_sprite.animation,char_sprite.frame) as AtlasTexture
	if not frame:
		return
	_queen_time+=delta*2.0
	var dt:=minf(delta,.033)
	var goal:=sin(_queen_time)*.0045
	_queen_spring_vel+=((goal-_queen_spring_pos)*85.0-_queen_spring_vel*8.0)*dt
	_queen_spring_pos=clampf(_queen_spring_pos+_queen_spring_vel*dt,-.028,.028)
	_queen_secondary_vel+=((sin(_queen_time-.17)*.004-_queen_spring_secondary)*77.0-_queen_secondary_vel*8.8)*dt
	_queen_spring_secondary=clampf(_queen_spring_secondary+_queen_secondary_vel*dt,-.028,.028)
	var parent:=get_parent()
	var amount:float=float(parent.get("acid_charge_remaining")) if parent and "acid_charge_remaining" in parent else 0.0
	var charge:float=clampf(1.0-amount/.30,0,1) if amount>.0 else 0.0
	_queen_cast_release=maxf(0.0,_queen_cast_release-delta)
	var release:=clampf(_queen_cast_release/.40,0,1)
	if amount>0 and parent:
		_queen_cast_dir=(Vector2(parent.get("acid_cast_target"))-parent.global_position).normalized()
	var side:=1.0 if _queen_cast_dir.x>=0 else -1.0
	if not _ground_emerge_active:
		var walking:bool=parent is CreatureBase and not parent.is_dead and parent.velocity.length()>4.
		_queen_gait_strength=move_toward(_queen_gait_strength,1. if walking else 0.,dt*3.)
		if walking:_queen_gait_phase=fposmod(_queen_gait_phase+dt*TAU*clampf(parent.velocity.length()/85.,.35,1.5),TAU)
		var walk_weight:=_queen_gait_strength*(1.-maxf(charge,release))
		var sway:=sin(_queen_gait_phase)*walk_weight
		char_sprite.rotation=side*(-charge*.045+release*.08)+sway*.026
		char_sprite.position=Vector2(side*(-charge*1.8+release*2.7)+sway*.8,-charge*.7-absf(sway)*.9)
	else:
		var actor:=parent as CreatureBase
		var p:=actor.ground_emerge_progress() if actor else 1.
		char_sprite.rotation=sin(p*PI*2.)*.045*sin(p*PI)
	if not _queen_cast_fx:
		_queen_cast_fx=QueenAcidCast.new()
		_queen_cast_fx.z_index=8
		add_child(_queen_cast_fx)
	_queen_cast_fx.position=to_local(get_queen_mouth_world(_queen_cast_dir))
	_queen_cast_fx.update_cast(charge,release,_queen_cast_dir,delta)
	_queen_motion.set_shader_parameter("cast_charge",charge)
	_queen_motion.set_shader_parameter("cast_release",release)
	_queen_motion.set_shader_parameter("cast_side",side)
	var boss:=get_parent() as CreatureBase
	if boss:
		_queen_motion.set_shader_parameter("injury",1.-boss.health/maxf(1.,boss.max_health))
		var scorch:=int(boss.trauma_state.get("burn",0))
		_queen_heat=6. if scorch>_last_scorch or boss.is_burning() else maxf(0.,_queen_heat-delta)
		_last_scorch=scorch
		_queen_motion.set_shader_parameter("queen_heat",minf(1.,_queen_heat/2.))
		_queen_motion.set_shader_parameter("scorch",float(scorch))
	var reg:=frame.region
	_queen_motion.set_shader_parameter("pose_rect",Vector4(reg.position.x,reg.position.y,reg.size.x,reg.size.y))
	var direction:=int(String(char_sprite.animation).get_slice("_",String(char_sprite.animation).get_slice_count("_")-1))
	var key: String = "%s:%d"%[str(char_sprite.animation),char_sprite.frame]
	var used:Rect2=_queen_anchor_cache.get(key,Rect2(Vector2.ZERO,reg.size))
	var chest_frac:=Vector2(.377 if direction in [3,4,5,6] else .623,.33)
	_queen_motion.set_shader_parameter("chest_center",(used.position+used.size*chest_frac)/reg.size)
	_queen_motion.set_shader_parameter("spring_offset",_queen_spring_pos)
	_queen_motion.set_shader_parameter("spring_offset_secondary",_queen_spring_secondary)

func _clear_backwear_visual()->void:
	if is_instance_valid(_backwear_board):_backwear_board.release_live()
	_backwear_board=null;_backwear_id="";_backwear_age=-1.;_backwear_fit_at_ms=0

func is_fitting_backwear()->bool:
	return is_instance_valid(_backwear_board) and _backwear_age>=0.

func _sync_backwear(actor:Node,dir8:int,delta:float,suspended:bool)->bool:
	var id:=str(actor.get_meta("operation_backwear",""))
	var field_pack:=id.begins_with("pack_") and BACKWEAR_BOARDS.has(id)
	var requested:=bool(actor.get_meta("operation_backwear_animate",false))
	var network_actor:bool=actor.is_remote_controlled or actor.is_network_puppet
	# A fresh confirmed pickup of the same kind after a drop may arrive
	# between draw frames. Consume this one-shot flag just as for a new ID.
	if id!=_backwear_id or (field_pack and requested):
		_clear_backwear_visual()
		if not BACKWEAR_BOARDS.has(id):return false
		_backwear_id=id
		_backwear_board=load(BACKWEAR_BOARDS[id]).new()
		_backwear_board.live_mode=true
		# The vest gesture has two approved moving views. Its fitted art has all eight.
		if field_pack:
			_backwear_board.pack_id=id
			_backwear_board.legacy_fitting=_active_skin in ["chief","deadpool"] and not _body_rig.uses_reference_pose()
		_backwear_board.target_direction=dir8 if id!="flak_m69" else (0 if dir8 in [0,4] else 1)
		_backwear_board.expanded_hand_views=id=="prc25"
		add_child(_backwear_board)
		_backwear_board.bind_live(_body_rig)
		for art in _backwear_board.fitted_art():art.material=_illustration_light
		var compatible:bool=_body_rig.uses_reference_pose() or (field_pack and _backwear_board.legacy_fitting)
		_backwear_age=0. if requested and compatible and (field_pack or not network_actor) else -1.
		_backwear_fit_at_ms=int(actor.get_meta("operation_backwear_fit_at_ms",0))
		actor.set_meta("operation_backwear_animate",false)
		if actor.has_meta("operation_backwear_fit_at_ms"):actor.remove_meta("operation_backwear_fit_at_ms")
	if not is_instance_valid(_backwear_board):return false
	if suspended:_backwear_age=-1.
	# Replica dressing only affects presentation. Do not bend a running,
	# mounted, occupied or interrupted actor, or resume a long offscreen
	# gesture after the rest of the squad has already moved on.
	if field_pack and network_actor and _backwear_age>=0.:
		if actor.velocity.length()>22. or actor.is_diving or actor.is_stunned() or actor.is_healing or actor.is_aiding_ally() or actor.carrying_cargo or actor.stratagem_input_active or actor.stratagem_holding or actor.brush_clear_timer>0. or is_instance_valid(actor.network_mech) or actor.confirmed_shot_pose>0.:
			_backwear_age=-1.
		elif _backwear_fit_at_ms>0:
			_backwear_age=maxf(_backwear_age,float(Time.get_ticks_msec()-_backwear_fit_at_ms)/1000.)
	if _backwear_age>=0.:
		_backwear_age+=delta
		if _backwear_age<_backwear_board.duration():
			_body_rig.set_call_pose(false,false,0.,delta)
			_body_rig.set_reference_item_mode(false)
			_backwear_board.pose(_backwear_age)
			return true
		_backwear_age=-1.
	_backwear_board.finish_live(dir8)
	return false

func reset_life_pose()->void:
	_shadow_last_shape_frame=-1000;_shadow_last_pose_key=-1
	_backwear_age=-1.
	set_process(true)
	_offscreen_pose_delta=0.
	_death_started=false;_last_base_anim="";_last_full_anim=""
	_attack_anim_timer=0.;_step_cooldown=0.;_step_swing.clear();_step_crawl_phase=-1.
	rotation=0.;modulate=Color.WHITE
	if char_sprite:char_sprite.rotation=0.;char_sprite.modulate=Color.WHITE
	if is_instance_valid(_body_rig):_body_rig.reset_life_pose()
	reset_physics_interpolation()


static func crowd_shadow_refresh_allowed(frame:int,last_frame:int,pose_changed:bool,crowded:bool)->bool:
	return not crowded or pose_changed or frame-last_frame>=CROWD_SHADOW_MIN_FRAMES

func _sync_visuals(delta: float) -> void:
	var parent := get_parent()
	if not parent or not char_sprite:
		return

	if _ground_emerge_active:
		if is_instance_valid(_body_rig):_body_rig.position=_ground_rig_origin
		char_sprite.position=_ground_frame_origin
	# Check if player_index changed at runtime
	var expected_skin := _resolve_skin()
	if expected_skin != _active_skin:
		_apply_skin()

	if _active_skin == "zombie" and "zombie_variant" in parent:
		var p_variant := str(parent.get("zombie_variant")).strip_edges().to_lower()
		if p_variant != _zombie_variant and p_variant in ["normal", "runner", "brute"]:
			_zombie_variant = p_variant

	# Keep VisualRoot upright and keep Shadow grounded even during waddle bounce
	# Godot Node2D setters submit transforms and notify descendants even
	# when the value is identical. Compare the actual live state first.
	if rotation!=0.0:rotation=0.0
	if shadow_sprite and shadow_sprite.position.y!=-position.y:
		shadow_sprite.position.y=-position.y

	var facing: Vector2 = parent.facing_direction if "facing_direction" in parent else Vector2.DOWN
	var social:=parent is PlayerEntity and (bool(parent.get_meta("lobby_social_zone",false)) or parent.has_meta("oyster_collapse_age") or parent.has_meta("oyster_gag"))
	var seat_dir:=int(parent.get_meta("lobby_bar_seat_direction",-1)) if social else -1
	if seat_dir>=0:facing=LOBBY_SEATED_VISUAL.facing_for(seat_dir)
	var oyster_age:float=float(parent.get_meta("oyster_collapse_age",-1.)) if social and seat_dir<0 else -1.
	if oyster_age>=0.:facing=Vector2(float(parent.get_meta("oyster_collapse_side",1.)),0.)
	if social and seat_dir<0 and oyster_age<0. and str(parent.get_meta("oyster_gag",""))=="lotus_tea":
		facing=Vector2.from_angle(floorf(float(parent.get_meta("oyster_gag_age",0.))*2.2)*PI*.25)

	var suspended:bool=parent is PlayerEntity and parent.airlift_active
	var ejecting:bool=parent is PlayerEntity and parent.jeep_eject_active
	var brushing:bool=parent is PlayerEntity and parent.brush_clear_timer>0.0
	var aiding:bool=parent is PlayerEntity and parent.is_aiding_ally() and not suspended and not ejecting and not social
	if aiding:facing=Vector2(parent.get_meta("ally_aid_direction",facing))
	var brush_phase:=1.-clampf(parent.brush_clear_timer/PlayerEntity.BRUSH_ACTION_DURATION,0.,1.) if brushing else -1.
	if brushing:facing=parent.brush_clear_direction
	# The ranged mutant stops locomotion during its windup. Show the actual
	# cast direction rather than keeping the previous walking direction.
	if _active_skin=="spitter" and parent is SpitterEntity:
		if parent.spit_state=="windup" and is_instance_valid(parent.current_target):
			var cast_dir:Vector2=parent.current_target.global_position-parent.global_position
			if cast_dir.length_squared()>.01:facing=cast_dir.normalized()
		elif _attack_anim_timer>0. and _acid_visual_direction.length_squared()>.01:
			facing=_acid_visual_direction
	var angle := facing.angle()
	var dir8 := seat_dir if seat_dir>=0 else posmod(int(round(angle / (PI * 0.25))), 8)
	var dir4 := posmod(int(round(angle / (PI * 0.5))), 4)

	var dead: bool = bool(parent.get("is_dead")) and not suspended
	if dead:
		_backwear_age=-1.
		if parent is PlayerEntity:
			parent.set_meta("operation_backwear_animate",false)
			if parent.has_meta("operation_backwear_fit_at_ms"):parent.remove_meta("operation_backwear_fit_at_ms")
		if is_instance_valid(_backwear_board):_clear_backwear_visual()
		if _actor_light_occluder:_actor_light_occluder.set_meta("occluder_alive",false);_actor_light_occluder.visible=false
		if _actor_sky_shadow:_actor_sky_shadow.hide();GameGroundShadow.hide_actor_local_cast(_actor_sky_shadow)
		var damaged:bool=_body_rig!=null and _body_rig.is_configured() and "limb_mask" in parent and int(parent.get("limb_mask"))!=0
		var reference_death:bool=_body_rig!=null and _body_rig.has_method("uses_reference_pose") and _body_rig.uses_reference_pose()
		if not reference_death and _body_rig and _body_rig.has_method("uses_enemy_reference_pose"):
			reference_death=_body_rig.uses_enemy_reference_pose()
		damaged=damaged or reference_death
		char_sprite.visible=not damaged
		if _body_rig:
			if damaged:GameGroundShadow.restore_crowd_field(_body_rig.illustration_sprites(),_illustration_light)
			_body_rig.visible=damaged
			_body_rig.disable_hit_zones()
			if damaged:
				_body_rig.update_death_pose(delta,facing)
		if _weapon_sprite:
			_weapon_sprite.visible = false
		_hide_weapon_branch_overlay()
		if _active_skin == "zombie":
			if char_sprite.skew!=0.0:char_sprite.skew=0.0
			char_sprite.speed_scale = 1.0
		if not _death_started:
			_death_started = true
			_play_anim("dying_%d" % dir4, "dying", false)
		return
	elif _death_started:
		_death_started = false

	var vel: Vector2 = parent.velocity if "velocity" in parent else Vector2.ZERO
	if seat_dir>=0:vel=Vector2.ZERO
	var moving := vel.length() > 5.0

	if _active_skin == "zombie":
		_apply_zombie_variant_visuals(moving, facing, delta)

	var base_anim := ""
	var full_anim := ""

	if _active_skin in ENEMY_SKINS:
		if _weapon_sprite:
			_weapon_sprite.visible = false
		_hide_weapon_branch_overlay()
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
	var rig_ok:bool=_body_rig!=null and _body_rig.is_configured() and not _very_far_lod
	if _body_rig:
		_body_rig.visible=rig_ok
	char_sprite.visible=not rig_ok
	if shadow_sprite:
		shadow_sprite.visible=false
	if _ground_shadow and not rig_ok:
		var width:float=42.0
		var shadow_scale:=Vector2(width/144.0,width*.37/56.0)
		var shadow_position:=Vector2(0,-position.y)
		if _ground_shadow.scale!=shadow_scale:_ground_shadow.scale=shadow_scale
		if _ground_shadow.position!=shadow_position:_ground_shadow.position=shadow_position
	var fitting:=false
	if rig_ok:
		var weapon=parent.get("active_weapon") if "active_weapon" in parent else null
		_body_rig.set_weapon_mode(str(weapon.weapon_id) if weapon and not brushing and not aiding else "")
		_body_rig.set_brush_pose(brush_phase)
		var radio:bool="stratagem_input_active" in parent and bool(parent.get("stratagem_input_active"))
		var crouch:bool=radio or ("is_crouching" in parent and bool(parent.get("is_crouching"))) or (parent is PlayerEntity and parent.airlift_land_timer>0.)
		var throwing:float=float(parent.get("stratagem_throw_timer")) if "stratagem_throw_timer" in parent else 0.0
		var sprinting:bool="is_sprinting" in parent and bool(parent.get("is_sprinting"))
		_body_rig.set_locomotion_mode(sprinting and seat_dir<0)
		_body_rig.set_call_pose(radio and not social,crouch and seat_dir<0,throwing if not social else 0.,delta)
		if parent.has_method("is_crawling"):
			_body_rig.set_crawling(parent.is_crawling())
		var stage:=""
		var charge:=0.0
		if parent is ZombieEntity and parent.melee_draw_left>0.:
			stage="windup"
			charge=1.-parent.melee_draw_left/ZombieEntity.MELEE_DRAW
		elif _active_skin=="devil" and bool(parent.get("is_attacking")):
			stage="windup"
			charge=1.0-float(parent.get("windup_timer"))/maxf(.01,float(parent.get("attack_windup_duration")))
		elif _active_skin=="spitter" and str(parent.get("spit_state"))=="windup":
			stage="windup"
			charge=1.0-float(parent.get("spit_timer"))/maxf(.01,float(parent.get("spit_windup")))
		elif _active_skin=="screamer" and str(parent.get("scream_state"))=="screaming":
			stage="scream"
			charge=.75+sin(float(parent.get("scream_timer"))*TAU*1.7)*.23
		elif _active_skin=="bomber" and parent is BomberEntity and parent.fuse_active:
			stage="windup"
			charge=clampf(1.0-parent.fuse_timer/BomberEntity.FUSE_DURATION,.15,1.)
		elif _active_skin=="tank" and parent is TankEntity and parent.is_charging:
			stage="charge"
			charge=1.0
		_body_rig.set_attack_stage(stage,charge)
		var reference_hero:bool=_body_rig.has_method("uses_reference_pose") and _body_rig.uses_reference_pose()
		var beacon:bool="stratagem_holding" in parent and bool(parent.get("stratagem_holding"))
		var held_rig:bool=_body_rig.has_method("uses_held_pose") and _body_rig.uses_held_pose()
		if held_rig:
			if _body_rig.has_method("set_held_dual"):_body_rig.set_held_dual(is_instance_valid(weapon) and weapon.is_dual_pistol())
			_body_rig.set_held_presentation(parent is PlayerEntity and parent.is_game_focus_held(),float(parent.confirmed_shot_pose)/.12 if parent is PlayerEntity else 0.)
			_body_rig.set_reference_item_mode(not social and not radio and not beacon and throwing<=0. and not brushing and not aiding and not ejecting)
			if is_instance_valid(weapon) and not social and not radio and not beacon and throwing<=0. and not brushing and not aiding and not ejecting:
				var art:=_get_weapon_sprite_tex(str(weapon.weapon_id))
				var layout:=_held_art_layout(art,_body_rig.held_visual_is_compact())
				_body_rig.set_held_art_layout(float(layout.aspect),Vector2(layout.near),Vector2(layout.far))
		var armed:bool=_active_skin not in ENEMY_SKINS
		if held_rig:armed=weapon!=null or radio or beacon
		if brushing or suspended or ejecting or social or aiding:armed=false
		var pose_tint:Color=char_sprite.modulate
		if _body_rig.has_method("uses_enemy_reference_pose") and _body_rig.uses_enemy_reference_pose():
			# The newly authored materials already carry each infected's
			# identity. Keep only the temporary gameplay state color cues.
			pose_tint=Color.WHITE
			_body_rig.set_gait_identity(int(parent.get_meta("gait_visual_id",parent.get_meta("net_id",parent.get_instance_id()))),_zombie_variant,int(parent.get_meta("appearance_biome",0)))
			match _active_skin:
				"zombie":pose_tint=char_sprite.modulate # preserve legacy normal/runner/brute variant cues
				"devil":
					if bool(parent.get("is_attacking")):pose_tint=Color(1.07,.94,.87)
				"screamer":
					if str(parent.get("scream_state"))=="screaming":pose_tint=Color(1.12,.76,.87)
				"spitter":
					if str(parent.get("spit_state"))=="windup":pose_tint=Color(1.04,1.10,.83)
				"swamper":
					if bool(parent.get("submerged")):pose_tint=Color(.55,.78,.62,.42)
				"bomber":
					if bool(parent.get("fuse_active")) and int(floor(float(parent.get("fuse_timer"))*14.))%2==0:pose_tint=Color(1.12,.92,.57)
				"tank":
					if bool(parent.get("is_charging")):pose_tint=Color(1.10,.82,.65)
		_body_rig.update_pose(dir8,facing,vel,(_attack_anim_timer>0.0 or brushing) and not social,armed,delta,pose_tint)
		if seat_dir>=0 and reference_hero:
			var seated_measurement:=LOBBY_SEATED_VISUAL.apply(_body_rig,parent,seat_dir,float(parent.get_meta("lobby_bar_seat_height",11.952)),float(parent.get_meta("lobby_bar_footrest",0.)))
			_update_seated_contacts([] if float(parent.get_meta("lobby_bar_footrest",0.))>0. else seated_measurement.sole_contacts)
		else:_update_seated_contacts([])
		if reference_hero and _body_rig.has_method("clear_oyster_gag"):
			var gag:=str(parent.get_meta("oyster_gag","")) if social and oyster_age<0. else ""
			if gag.is_empty():_body_rig.clear_oyster_gag()
			else:_body_rig.apply_oyster_gag(gag,float(parent.get_meta("oyster_gag_age",0.)),float(parent.get_meta("oyster_gag_duration",5.)),seat_dir>=0,facing)
		if oyster_age>=0. and _body_rig.has_method("apply_oyster_collapse"):_body_rig.apply_oyster_collapse(oyster_age,facing)
		if suspended and _body_rig.has_method("apply_airlift_pose"):_body_rig.apply_airlift_pose(facing)
		if ejecting and _body_rig.has_method("apply_jeep_eject_pose"):_body_rig.apply_jeep_eject_pose(facing,parent.jeep_eject_progress)
		if aiding and reference_hero and _body_rig.has_method("apply_field_aid_pose"):_body_rig.apply_field_aid_pose(facing,float(parent.get_meta("ally_aid_progress",0.)))
		if parent is CreatureBase and parent.is_ground_emerging() and _body_rig.has_method("apply_ground_emerge_pose"):
			_body_rig.apply_ground_emerge_pose(parent.ground_emerge_progress(),facing)
		if parent is PlayerEntity:
			fitting=_sync_backwear(parent,dir8,delta,suspended or ejecting)
		if not suspended and not ejecting and seat_dir<0 and not fitting:_update_contact_audio(parent,vel,delta)
		# Crawling shifts the contact point; update after the real pose.
		if _ground_shadow:
			var width:float=_body_rig.shadow_width()
			var shadow_scale:=Vector2(width/144.0,width*.37/56.0)
			if _ground_shadow.scale!=shadow_scale:_ground_shadow.scale=shadow_scale
			var shadow_position:Vector2=_body_rig.ground_anchor()-(position if suspended else Vector2(0,position.y))
			if ejecting:shadow_position=_body_rig.ground_anchor()+Vector2(0,parent.jeep_eject_height)
			if _ground_shadow.position!=shadow_position:_ground_shadow.position=shadow_position
	if _actor_sky_shadow and _ground_shadow:
		var submerged:bool=_active_skin=="swamper" and bool(parent.get("submerged"))
		_actor_sky_shadow.visible=not submerged and not _very_far_lod
		_ground_shadow.modulate.a=.35 if submerged else 1.0
		var shadow_width:=float(_body_rig.shadow_width()) if rig_ok else 18.
		var ground:=_ground_shadow.position
		var height:=48.
		var crawl:bool=parent.has_method("is_crawling") and parent.is_crawling()
		if rig_ok:
			var head:=_body_rig.get_part("head") as Sprite2D
			if head:height=maxf(8.,ground.y-to_local(head.to_global(head.get_rect().position)).y)
		if _actor_sky_shadow.visible:
			GameGroundShadow.update_actor_cast(_actor_sky_shadow,ground,shadow_width,height,crawl)
		_silhouette_timer-=delta
		var shape_due:=_silhouette_timer<=0. or not _actor_sky_shadow.has_meta("pose_silhouette")
		# A truly stationary infected retains exactly the same projected
		# silhouette. Do not merge 15 alpha contours five times a second.
		# Movement, changed direction/limbs or an active pose invalidates it.
		var static_pose:bool=parent is CreatureBase and not parent is PlayerEntity and rig_ok and not moving and not parent.is_ground_emerging() and not crawl and _attack_anim_timer<=0. and str(_body_rig.get("_locomotion_mode"))=="idle" and float(_body_rig.get("_attack_blend"))<.01 and str(_body_rig.get("_attack_stage")).is_empty()
		if static_pose:
			var key:="%s:%d:%d"%[_active_skin,dir8,parent.limb_mask]
			if key==_idle_shadow_key and _actor_sky_shadow.has_meta("pose_silhouette"):shape_due=false
			else:shape_due=true;_idle_shadow_key=key
		else:_idle_shadow_key=""
		var shape_frame:=Engine.get_process_frames()
		# Changes of silhouette class (direction, damage, crawl, emerging,
		# attack or a first outline) retain the original refresh path. Only
		# another ordinary walking contour can be postponed during overload.
		var crowd_walk:bool=parent is CreatureBase and not parent is PlayerEntity and rig_ok and _active_skin in ENEMY_SKINS and _vis_enemy_count>60 and moving and not crawl and not parent.is_ground_emerging() and not _ground_emerge_active and _attack_anim_timer<=0. and str(_body_rig.get("_attack_stage")).is_empty() and float(_body_rig.get("_attack_blend"))<.01
		var pose_key:=-1
		if crowd_walk:pose_key=(int(parent.limb_mask)<<3)|dir8
		if shape_due and crowd_walk and _actor_sky_shadow.has_meta("pose_silhouette"):
			shape_due=crowd_shadow_refresh_allowed(shape_frame,_shadow_last_shape_frame,pose_key!=_shadow_last_pose_key,true)
		if shape_due:
			_shadow_last_shape_frame=shape_frame;_shadow_last_pose_key=pose_key
			_silhouette_timer=.12 if parent is PlayerEntity else .20
			if not _shadow_phase_initialized and not parent is PlayerEntity:
				_shadow_phase_initialized=true
				_silhouette_timer+=float(absi(get_instance_id())%13)/13.0*.20
		if rig_ok:
			var parts:Array=_body_rig.illustration_sprites()
			if is_instance_valid(_backwear_board):parts.append_array(_backwear_board.fitted_art())
			var crowd_material:bool=_active_skin in ENEMY_SKINS and _vis_enemy_count>60 and parent is CreatureBase and not parent.is_ground_emerging() and not _ground_emerge_active
			GameGroundShadow.update_actor_art_light(_actor_sky_shadow,_body_rig,parts,_illustration_light,height,shadow_width,ground,shape_due,crowd_material and parent.limb_mask==0,crowd_material and parent.limb_mask!=0)
		elif char_sprite.visible and not _very_far_lod:
			if not char_sprite.material:char_sprite.material=_illustration_light
			GameGroundShadow.update_frame_art_light(_actor_sky_shadow,char_sprite,char_sprite.material as ShaderMaterial,ground,shape_due)
		else:GameGroundShadow.hide_actor_local_cast(_actor_sky_shadow)
		if _actor_light_occluder:
			var mask:=GameGroundShadow.FLASHLIGHT_MASK
			if parent is PlayerEntity:mask=mask&~GameGroundShadow.player_light_bit(parent.player_index)
			GameGroundShadow.update_body_occluder(_actor_light_occluder,ground,shadow_width*.82,shadow_width*.43,mask,not submerged and not suspended and not ejecting and not _very_far_lod)
	if parent is CreatureBase and parent.is_ground_emerging():_apply_ground_emergence(parent,true)
	if social:
		if _actor_sky_shadow:_actor_sky_shadow.hide()
		if _ground_shadow:_ground_shadow.hide()
	if _active_skin not in ENEMY_SKINS:
		if suspended or ejecting or social or fitting:
			_weapon_sprite.visible=false
			_hide_weapon_branch_overlay()
		elif aiding and rig_ok and _body_rig.has_method("field_aid_hand_world"):
			_hide_weapon_branch_overlay()
			var kit:=preload("res://assets/missions/field_aid_roll.svg")
			_weapon_sprite.texture=kit
			_weapon_sprite.scale=Vector2.ONE*(14./float(kit.get_width()))
			_weapon_sprite.position=to_local(_body_rig.field_aid_hand_world(facing))
			_weapon_sprite.rotation=0.;_weapon_sprite.flip_v=false
			_weapon_sprite.z_index=-1 if facing.y<-.50 else 3
			_weapon_sprite.modulate=Color.WHITE;_weapon_sprite.show()
		else:
			if is_instance_valid(_weapon_branch_overlay) and _weapon_branch_overlay.visible and _has_animated_branch_fx():
				_branch_fx_time += delta
			_update_weapon_overlay(parent,facing)


# Native body parts are translated behind a world-space soil clip. No
# transparent scaling, no temporary oversized sprite, no changed skins.
func begin_ground_emergence()->void:
	if _ground_emerge_active:return
	_ground_emerge_active=true;_ground_fx_started=false
	_ground_rig_origin=_body_rig.position if is_instance_valid(_body_rig) else Vector2.ZERO
	_ground_frame_origin=char_sprite.position if is_instance_valid(char_sprite) else Vector2.ZERO
	if is_instance_valid(_body_rig):_body_rig.disable_hit_zones()
	var actor:=get_parent() as CreatureBase
	if is_instance_valid(actor):_apply_ground_emergence(actor,false)

func end_ground_emergence()->void:
	if not _ground_emerge_active:return
	_ground_emerge_active=false
	if is_instance_valid(_illustration_light):_illustration_light.set_shader_parameter("ground_reveal",0.)
	if is_instance_valid(_queen_motion):_queen_motion.set_shader_parameter("ground_reveal",0.)
	if is_instance_valid(_body_rig):
		_body_rig.position=_ground_rig_origin
		_body_rig._refresh_hit_zones()
	if is_instance_valid(char_sprite):char_sprite.position=_ground_frame_origin
	var glow:=get_node_or_null("EliteGlow") as CanvasItem
	if glow:glow.show()

func _apply_ground_emergence(actor:CreatureBase,allow_fx:bool)->void:
	if not _ground_emerge_active or not is_instance_valid(_illustration_light):return
	if is_instance_valid(_body_rig):GameGroundShadow.restore_crowd_field(_body_rig.illustration_sprites(),_illustration_light)
	var p:=actor.ground_emerge_progress()
	var rig_ok:bool=is_instance_valid(_body_rig) and _body_rig.is_configured()
	var ground_local:Vector2=_body_rig.ground_anchor()+_ground_rig_origin if rig_ok else Vector2.ZERO
	var ground_world:=to_global(ground_local)
	var height:=52.*absf(global_scale.y)
	if rig_ok:
		var head:=_body_rig.get_part("head") as Sprite2D
		if is_instance_valid(head):
			var rect:=head.get_rect();var top:=INF
			for corner:Vector2 in [rect.position,rect.end,Vector2(rect.end.x,rect.position.y),Vector2(rect.position.x,rect.end.y)]:
				top=minf(top,head.to_global(corner).y)
			top-=_body_rig.global_position.y-to_global(_ground_rig_origin).y
			height=clampf(ground_world.y-top+8.,29.,115.)
	if not rig_ok and is_instance_valid(char_sprite):
		height=maxf(height,-char_sprite.offset.y*absf(char_sprite.global_scale.y)+12.)
	var rise:=smoothstep(.13,.91,p)
	if actor.emerge_source=="nest":rise=smoothstep(.23,.94,p)
	elif actor.emerge_source=="water":rise=smoothstep(.07,.82,p)
	var displacement:=(1.-rise)*height/maxf(.05,absf(global_scale.y))
	if rig_ok:_body_rig.position=_ground_rig_origin+Vector2(0,displacement)
	if is_instance_valid(char_sprite):
		char_sprite.position=_ground_frame_origin+Vector2(0,displacement)
		if not char_sprite.material:char_sprite.material=_illustration_light
	_illustration_light.set_shader_parameter("ground_reveal",1.)
	_illustration_light.set_shader_parameter("ground_reveal_line",ground_world.y+1.)
	if is_instance_valid(_queen_motion):
		_queen_motion.set_shader_parameter("ground_reveal",1.)
		_queen_motion.set_shader_parameter("ground_reveal_line",ground_world.y+1.)
	if _actor_sky_shadow:_actor_sky_shadow.hide();GameGroundShadow.hide_actor_local_cast(_actor_sky_shadow)
	if _ground_shadow:_ground_shadow.hide()
	if _actor_light_occluder:_actor_light_occluder.visible=false
	var glow:=get_node_or_null("EliteGlow") as CanvasItem
	if glow:glow.hide()
	if not allow_fx or _ground_fx_started or not is_visible_in_tree() or not actor.is_inside_tree():return
	_ground_fx_started=true
	var world:Node=actor.get_parent()
	while is_instance_valid(world) and not ("current_room" in world):world=world.get_parent()
	var biome:="jungle"
	var surface:="grass"
	if is_instance_valid(world):
		var room:Node=world.get("current_room")
		if is_instance_valid(room):
			if room.has_method("get_biome_at"):biome=str(room.get_biome_at(actor.global_position))
			if room.has_method("footstep_surface_at"):surface=str(room.footstep_surface_at(actor.global_position))
	var fx:=GROUND_EMERGENCE_FX.new();fx.name="DisturbedSoil";fx.z_index=-1
	actor.get_parent().add_child(fx);fx.global_position=ground_world;fx.actor=actor
	fx.setup(biome,actor.global_position,clampf(height/45.,.8,1.65),actor.emerge_total,p,actor.emerge_source)
	if p<.70:
		var listener:=CreatureBase._action_sound_listener(actor,actor.global_position,250.)
		var sm:=get_node_or_null("/root/SoundManager")
		if listener and sm:sm.play_sound_positional("footsteps/water_2.ogg" if actor.emerge_source=="water" else ("footsteps/gravel_2.ogg" if surface=="gravel" or actor.emerge_source=="nest" else "brush/leaves_0.ogg"),listener.global_position,actor.global_position,250.,.55)


func _update_seated_contacts(points:Array)->void:
	if points.is_empty():
		for sp in _seat_contacts:sp.hide()
		return
	while _seat_contacts.size()<2:
		var sp:=Sprite2D.new();sp.name="LobbySeatSoleContact"
		sp.texture=load("res://assets/lobby/blue_oyster_runtime/seated_sole_contact.svg");sp.z_index=-6;sp.scale=Vector2.ONE*.72
		add_child(sp);_seat_contacts.append(sp)
	for i in range(2):
		var sp:=_seat_contacts[i];sp.visible=i<points.size()
		if sp.visible:sp.global_position=Vector2(points[i])+Vector2(0.,-.08)

# Use the exact transfer -> support transition of the animated foot.
# Do not replay continuously when stopped, turning, diving, or missing a leg.
func _update_contact_audio(actor:Node,vel:Vector2,dt:float)->void:
	if not actor is CreatureBase or _active_skin=="queen":return
	_step_cooldown=maxf(0.,_step_cooldown-dt)
	var swings:Dictionary=_body_rig.get("_foot_swing")
	var crawls:bool=actor.is_crawling()
	var mode:String=str(_body_rig.get("_locomotion_mode"))
	var eligible:bool=is_visible_in_tree() and not actor.is_dead and not actor.is_emerging and not (actor is PlayerEntity and actor.is_diving)
	var sm:=get_node_or_null("/root/SoundManager")
	if crawls:
		var phase:float=float(_body_rig.get("_crawl_phase"))
		var support:String=str(_body_rig.get("_crawl_support_mode"))
		if support=="right":phase=fposmod(phase+.5,1.0)
		if eligible and vel.length_squared()>.25 and _step_crawl_phase>=0 and phase<_step_crawl_phase and _step_cooldown<=0. and sm:
			sm.play_footstep(actor,actor.global_position,"crawl",_step_sequence)
			_step_sequence+=1
			_step_cooldown=.24
		_step_crawl_phase=phase
		_step_swing.clear()
		return
	_step_crawl_phase=-1.
	for side in ["left","right"]:
		var swinging:bool=bool(swings.get(side,false))
		var landed:bool=bool(_step_swing.get(side,false)) and not swinging
		_step_swing[side]=swinging
		if not landed or not eligible or _step_cooldown>0. or sm==null:continue
		if actor.has_lost_limb("leg_"+side):continue
		if mode=="idle" or (vel.length_squared()<=25. and mode!="stop"):continue
		var contacts:Dictionary=_body_rig.get("_foot_contacts")
		var point:Vector2=contacts.get(side,actor.global_position)
		sm.play_footstep(actor,point,mode,_step_sequence)
		_step_sequence+=1
		_step_cooldown=.08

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


func _get_utility_texture()->Texture2D:
	const path:="res://assets/utility/machete.svg"
	if not _weapon_sprite_cache.has("machete_utility"):
		_weapon_sprite_cache["machete_utility"]=load(path) as Texture2D
	return _weapon_sprite_cache.get("machete_utility") as Texture2D

# Inventory card canvases deliberately contain transparent margins. Use
# the actual visible illustration for hand scale and place its purely
# artistic contact markers on opaque pixels, never on a transparent margin.
func _art_contact_uv(img:Image,bounds:Rect2i,wanted:Vector2)->Vector2:
	var best:=wanted
	var score:=INF
	for y in range(bounds.position.y,bounds.end.y,2):
		for x in range(bounds.position.x,bounds.end.x,2):
			if img.get_pixel(x,y).a<.58:continue
			var uv:=(Vector2(x,y)+Vector2(.5,.5)-Vector2(bounds.position))/Vector2(bounds.size)
			var distance:=uv.distance_squared_to(wanted)
			if distance<score:score=distance;best=uv
	return best

func _held_art_layout(texture:Texture2D,compact:bool)->Dictionary:
	var fallback:Dictionary={"texture":texture,"aspect":.45,"near":Vector2(.29,.5),"far":Vector2(.65,.5)}
	if not is_instance_valid(texture):return fallback
	var key:="%d:%d"%[texture.get_instance_id(),int(compact)]
	if _held_art_layout_cache.has(key):return _held_art_layout_cache[key]
	var img:=texture.get_image()
	if img==null or img.is_empty():return fallback
	if img.is_compressed():img.decompress()
	var bounds:=img.get_used_rect()
	if bounds.size.x<2 or bounds.size.y<2:return fallback
	var cropped:Texture2D=texture
	if bounds.position!=Vector2i.ZERO or bounds.size!=Vector2i(texture.get_size()):
		var atlas:=AtlasTexture.new()
		atlas.atlas=texture;atlas.region=Rect2(bounds);atlas.filter_clip=true
		cropped=atlas
	var desired_near:=Vector2(.35,.68) if compact else Vector2(.27,.58)
	var desired_far:=Vector2(.56,.60) if compact else Vector2(.64,.52)
	var result:Dictionary={"texture":cropped,"aspect":float(bounds.size.y)/float(bounds.size.x),"near":_art_contact_uv(img,bounds,desired_near),"far":_art_contact_uv(img,bounds,desired_far)}
	_held_art_layout_cache[key]=result
	return result


func _update_weapon_overlay(parent: Node, facing: Vector2) -> void:
	if not _weapon_sprite:
		return
	if parent is PlayerEntity and parent.brush_clear_timer>0.:
		_hide_weapon_branch_overlay()
		var phase:=1.-clampf(parent.brush_clear_timer/PlayerEntity.BRUSH_ACTION_DURATION,0.,1.)
		var envelope:=smoothstep(.025,.22,phase)*(1.-smoothstep(.75,.99,phase))
		var tex:=_get_utility_texture()
		if not tex or envelope<.015:
			_weapon_sprite.visible=false;return
		var discontinuity:bool=_weapon_sprite.texture!=tex or not _weapon_sprite.visible
		_weapon_sprite.texture=tex
		var side:=1. if facing.x>=-.01 else -1.
		var arc:=side*lerpf(-.88,.64,smoothstep(.26,.66,phase))
		var axis:=facing.rotated(arc).normalized()
		var target_len:=29.
		_weapon_sprite.scale=Vector2.ONE*(target_len/float(tex.get_width()))
		_weapon_sprite.flip_v=facing.x<-.08
		_weapon_sprite.rotation=axis.angle()
		_weapon_sprite.position=(_body_rig.hand_anchor(facing) if _body_rig and _body_rig.is_configured() else Vector2(0,-14))+axis*target_len*.30
		_weapon_sprite.z_index=-1 if facing.y<-.50 else 3
		_weapon_sprite.modulate=Color(1,1,1,envelope)
		_show_held_sprite(discontinuity)
		return
	_weapon_sprite.modulate=Color.WHITE
	if "carrying_cargo" in parent and parent.carrying_cargo:
		_hide_weapon_branch_overlay()
		var shell: bool = parent.carrying_shell
		var cargo: Texture2D = parent.cargo_texture
		if cargo == null:
			cargo = preload("res://assets/missions/heavy_shell.svg") if shell else preload("res://assets/missions/op_samples.png")
		_weapon_sprite.texture = cargo
		_weapon_sprite.visible = true
		_weapon_sprite.flip_v = false
		_weapon_sprite.rotation = (PI + 0.22 if facing.x < 0 else -0.22) if shell else 0.0
		_weapon_sprite.scale = Vector2.ONE * ((39.0 if shell else 21.0) / cargo.get_width())
		_weapon_sprite.position = _body_rig.hand_anchor(facing) if _body_rig and _body_rig.is_configured() else Vector2(0, -14) + facing * 10
		_weapon_sprite.z_index = -1 if facing.y < -0.5 and not shell else 2
		return
	var wep = parent.get("active_weapon")
	var wid: String = str(wep.get("weapon_id")) if wep != null else ""
	var radio:bool="stratagem_input_active" in parent and bool(parent.get("stratagem_input_active"))
	var armed_beacon:bool="stratagem_holding" in parent and bool(parent.get("stratagem_holding"))
	var throwing:bool="stratagem_throw_timer" in parent and float(parent.get("stratagem_throw_timer"))>0.0
	if parent is PlayerEntity and parent.operation_slots_enabled and parent.operation_selected_slot==4 and not radio and not armed_beacon and not throwing:
		_hide_weapon_branch_overlay()
		var tool_tex:=_get_utility_texture()
		if not tool_tex:return
		var fresh:bool=_weapon_sprite.texture!=tool_tex or not _weapon_sprite.visible
		_weapon_sprite.texture=tool_tex
		var axis:=facing.rotated(.23 if facing.x>=0 else -.23).normalized()
		_weapon_sprite.position=(_body_rig.hand_anchor(facing) if _body_rig and _body_rig.is_configured() else Vector2(0,-14))+axis*8.
		_weapon_sprite.rotation=axis.angle();_weapon_sprite.scale=Vector2.ONE*29./maxf(1.,tool_tex.get_width())
		_weapon_sprite.flip_v=facing.x<-.08;_weapon_sprite.z_index=-1 if facing.y<-.50 else 3
		_show_held_sprite(fresh)
		return
	var tex:Texture2D=load("res://assets/stratagems/visuals/radio.svg") as Texture2D if radio else load("res://assets/stratagems/visuals/beacon.svg") as Texture2D if armed_beacon else _get_weapon_sprite_tex(wid)
	# Cosmetic replacement only; decorated artwork has the exact native
	# canvas and alpha silhouette. Remote actors keep their own visual data.
	if not radio and not armed_beacon and parent is PlayerEntity and not parent.is_remote_controlled and not parent.is_network_puppet:
		var nm:=get_node_or_null("/root/NetworkManager")
		var slot:int=nm.get_local_player_index() if nm and nm.is_network_active() else 1
		if parent.player_index==slot:
			var finish_tex:=GearFinishArt.selected_texture(wid)
			if finish_tex:tex=finish_tex
	if throwing:
		_weapon_sprite.visible=false
		_hide_weapon_branch_overlay()
		return
	if tex == null:
		_weapon_sprite.visible = false
		_hide_weapon_branch_overlay()
		return
	var reference_pose:bool=not radio and not armed_beacon and _body_rig and _body_rig.has_method("uses_held_pose") and _body_rig.uses_held_pose()
	var pose:Dictionary=_body_rig.held_visual_pose() if reference_pose else {}
	var art_layout:Dictionary={}
	if not radio and not armed_beacon:
		var compact:bool=_body_rig.held_visual_is_compact() if _body_rig and _body_rig.has_method("held_visual_is_compact") else false
		art_layout=_held_art_layout(tex,compact)
		tex=art_layout.texture
	var discontinuity:bool=_weapon_sprite.texture!=tex or not _weapon_sprite.visible
	_weapon_sprite.texture=tex
	if reference_pose:
		if bool(pose.visible):
			_weapon_sprite.position=pose.position
			_weapon_sprite.rotation=float(pose.angle)
			_weapon_sprite.scale=Vector2.ONE*float(pose.length)/maxf(1.,float(tex.get_width()))
			_weapon_sprite.flip_v=bool(pose.flip_v)
			_weapon_sprite.z_index=int(pose.z)
			_show_held_sprite(discontinuity)
			_sync_weapon_branch_overlay(wid, tex, discontinuity)
			return
	var target_len:=10.5 if radio else 8.0 if armed_beacon else 30.0
	if not radio and not armed_beacon:
		if wid in ["grenade","m26","m18_smoke","m34_wp"]:
			target_len=7.0
		elif wid in ["pistol","m1911","sw_model_10","flare_gun","mine","claymore","dynamite"]:
			target_len=16.0
		elif wid in ["m60","m67_recoilless","rocket","railgun","m72_law","flamethrower_m2a1"]:
			target_len=35.0
		elif wid in ["uzi","m3_grease_gun","tunnel_rat","xm177"]:
			target_len=23.0
		if not art_layout.is_empty():target_len=minf(target_len,(9. if wid in ["grenade","m26","m18_smoke","m34_wp"] else 21.)/maxf(.1,float(art_layout.aspect)))
	var max_dim := maxf(float(tex.get_width()), 1.0)
	var sc := clampf(target_len / max_dim, 0.001, 1.0)
	_weapon_sprite.scale = Vector2(sc, sc)
	_weapon_sprite.position = _body_rig.hand_anchor(facing)+facing*(1.0 if radio or armed_beacon else target_len*.20) if _body_rig and _body_rig.is_configured() else Vector2(0,-14)+facing*10
	_weapon_sprite.rotation = 0.0 if radio or armed_beacon else facing.angle()
	_weapon_sprite.flip_v = not (radio or armed_beacon) and facing.x < 0.0
	if not art_layout.is_empty() and _body_rig and _body_rig.is_configured():
		var contact:=Vector2(art_layout.near)-Vector2(.5,.5)
		var art_offset:=Vector2(contact.x*target_len,contact.y*target_len*float(art_layout.aspect)*(-1. if _weapon_sprite.flip_v else 1.))
		_weapon_sprite.position=_body_rig.hand_anchor(facing)-art_offset.rotated(_weapon_sprite.rotation)
	_weapon_sprite.z_index = -1 if facing.y < -0.5 else 2
	_show_held_sprite(discontinuity)
	if radio or armed_beacon:
		_hide_weapon_branch_overlay()
	else:
		_sync_weapon_branch_overlay(wid, tex, discontinuity)

func _get_held_art_tip_uv(texture: Texture2D) -> Vector2:
	var key := texture.get_instance_id()
	if not _held_art_tip_cache.has(key):
		var uv := Vector2(1.0, 0.5)
		var img := texture.get_image()
		if img and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			var used := img.get_used_rect()
			if used.size.x > 0 and used.size.y > 0:
				# Use the end of the opaque drawing rather than transparent
				# image padding or fixed world coordinates.
				var edge := used.end.x
				var begin := maxi(used.position.x, edge - maxi(2, roundi(used.size.x * 0.02)))
				var total_y := 0.0
				var n := 0
				for x in range(begin, edge):
					for y in range(used.position.y, used.end.y):
						if img.get_pixel(x, y).a >= 0.45:
							total_y += float(y) + 0.5
							n += 1
				uv = Vector2(float(edge) / float(img.get_width()), (total_y / float(n) if n > 0 else float(used.get_center().y)) / float(img.get_height()))
		_held_art_tip_cache[key] = uv
	return _held_art_tip_cache[key] as Vector2


func _canonical_branch_weapon_id(wid: String) -> String:
	match wid.strip_edges().to_lower():
		"pistol": return "m1911"
		"shotgun": return "ithaca_37"
		"flamethrower": return "flamethrower_m2a1"
		"rocket": return "m72_law"
		"m79": return "m79_thumper"
		"m67": return "m67_recoilless"
		var other: return other


func _has_animated_branch_fx() -> bool:
	if _weapon_branch_id.is_empty():
		return false
	var wid := _canonical_branch_weapon_id(_weapon_branch_weapon_id)
	if (wid == "ithaca_37" and _weapon_branch_id == "a") or (wid == "flamethrower_m2a1" and _weapon_branch_id in ["a", "b"]) or (wid == "flare_gun" and _weapon_branch_id == "b"):
		return true
	return false


func _ensure_weapon_branch_overlay() -> void:
	if is_instance_valid(_weapon_branch_overlay):
		return
	_weapon_branch_overlay = Node2D.new()
	_weapon_branch_overlay.name = "WeaponBranchOverlay"
	_weapon_branch_overlay.z_index = 2
	_weapon_branch_overlay.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_weapon_branch_overlay.visible = false
	_weapon_branch_overlay.draw.connect(_draw_weapon_branch_overlay)
	add_child(_weapon_branch_overlay)


func _hide_weapon_branch_overlay() -> void:
	if is_instance_valid(_dual_weapon_sprite):_dual_weapon_sprite.hide()
	if is_instance_valid(_weapon_branch_overlay) and _weapon_branch_overlay.visible:
		_weapon_branch_overlay.visible = false


func _sync_weapon_branch_overlay(wid: String, tex: Texture2D, discontinuity: bool) -> void:
	if _weapon_branch_id.is_empty():
		_hide_weapon_branch_overlay()
		return
	var canon_held := _canonical_branch_weapon_id(wid)
	var canon_branch := _canonical_branch_weapon_id(_weapon_branch_weapon_id)
	if not canon_branch.is_empty() and canon_held != canon_branch:
		_hide_weapon_branch_overlay()
		return
	if canon_branch=="m1911" and _weapon_branch_id=="b":
		_hide_weapon_branch_overlay()
		_sync_dual_weapon_sprite(tex)
		return
	if is_instance_valid(_dual_weapon_sprite):_dual_weapon_sprite.hide()
	_ensure_weapon_branch_overlay()
	var drawn_len := maxf(12.0, float(tex.get_width()) * _weapon_sprite.scale.x)
	var tip_uv := _get_held_art_tip_uv(tex)
	var muzzle := Vector2(
		(tip_uv.x - 0.5) * float(tex.get_width()) * _weapon_sprite.scale.x,
		(tip_uv.y - 0.5) * float(tex.get_height()) * _weapon_sprite.scale.y
	)
	var geom_changed := absf(drawn_len - _branch_overlay_len) > 0.25 or muzzle.distance_squared_to(_branch_overlay_muzzle) > 0.16
	if geom_changed:
		_branch_overlay_len = drawn_len
		_branch_overlay_muzzle = muzzle
		_branch_overlay_dirty = true
	var was_hidden := not _weapon_branch_overlay.visible
	_weapon_branch_overlay.position = _weapon_sprite.position
	_weapon_branch_overlay.rotation = _weapon_sprite.rotation
	_weapon_branch_overlay.scale = Vector2(1.0, -1.0 if _weapon_sprite.flip_v else 1.0)
	_weapon_branch_overlay.z_index = _weapon_sprite.z_index
	if discontinuity or was_hidden:
		_weapon_branch_overlay.reset_physics_interpolation()
	_weapon_branch_overlay.visible = true
	if _branch_overlay_dirty or _has_animated_branch_fx():
		_branch_overlay_dirty = false
		_weapon_branch_overlay.queue_redraw()


func _sync_dual_weapon_sprite(tex:Texture2D)->void:
	if not _body_rig or not _body_rig.has_method("held_secondary_visual_pose"):return
	var pose:Dictionary=_body_rig.held_secondary_visual_pose()
	if not bool(pose.get("visible",false)):return
	if not is_instance_valid(_dual_weapon_sprite):
		_dual_weapon_sprite=Sprite2D.new();_dual_weapon_sprite.name="AkimboSecondSprite";_dual_weapon_sprite.centered=true
		_dual_weapon_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		_dual_weapon_sprite.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_dual_weapon_sprite)
	var changed:=_dual_weapon_sprite.texture!=tex or not _dual_weapon_sprite.visible
	_dual_weapon_sprite.texture=tex
	_dual_weapon_sprite.position=pose.position;_dual_weapon_sprite.rotation=float(pose.angle)
	_dual_weapon_sprite.scale=Vector2.ONE*float(pose.length)/maxf(1.,float(tex.get_width()))
	_dual_weapon_sprite.flip_v=bool(pose.flip_v);_dual_weapon_sprite.z_index=int(pose.z)
	_dual_weapon_sprite.material=_weapon_sprite.material
	if changed:_dual_weapon_sprite.reset_physics_interpolation()
	_dual_weapon_sprite.show()

func _draw_weapon_branch_overlay() -> void:
	if not is_instance_valid(_weapon_branch_overlay) or _weapon_branch_id.is_empty():
		return
	var c := _weapon_branch_overlay
	var wid := _canonical_branch_weapon_id(_weapon_branch_weapon_id)
	var bid := _weapon_branch_id
	var accent := _weapon_branch_color if _weapon_branch_color.a > 0.05 else Color(0.95, 0.78, 0.25, 0.92)
	var muzzle := _branch_overlay_muzzle
	var half_len := _branch_overlay_len * 0.5

	# 1. Universal tactical wrap / branch indicator strip on the weapon body
	var wrap_x := clampf(muzzle.x * 0.12 - 2.0, -half_len * 0.35, half_len * 0.25)
	var wrap_y := muzzle.y + 0.5
	var wrap_w := clampf(_branch_overlay_len * 0.18, 3.5, 6.0)
	var wrap_h := 3.2
	c.draw_rect(Rect2(wrap_x - 0.6, wrap_y - wrap_h * 0.5 - 0.5, wrap_w + 1.2, wrap_h + 1.0), Color(0.06, 0.07, 0.09, 0.82), true)
	c.draw_rect(Rect2(wrap_x, wrap_y - wrap_h * 0.5, wrap_w, wrap_h), Color(accent.r, accent.g, accent.b, 0.90), true)
	c.draw_line(Vector2(wrap_x + 1.0, wrap_y - wrap_h * 0.5), Vector2(wrap_x + wrap_w - 1.0, wrap_y + wrap_h * 0.5), Color(1.0, 1.0, 1.0, 0.42), 1.0)
	c.draw_circle(Vector2(wrap_x + wrap_w * 0.5, wrap_y - wrap_h * 0.5 - 0.6), 0.95, Color(accent.r, accent.g, accent.b, 0.95))

	# 2. Sniper / Marksman / Recon: glowing laser sight beam extending in aim direction
	var is_laser := wid == "m21" or (wid == "m16a1" and bid == "b") or (wid == "xm177" and bid == "a") or (wid == "sw_model_10" and bid == "a")
	if is_laser:
		var is_night_recon := (wid == "m21" and bid == "b") or (wid == "xm177" and bid == "a") or (accent.g > accent.r * 1.18 and accent.g > accent.b * 1.15)
		var laser_col := Color(0.24, 1.0, 0.46, 1.0) if is_night_recon else (Color(1.0, 0.78, 0.24, 1.0) if wid == "sw_model_10" else Color(1.0, 0.22, 0.16, 1.0))
		var emit_pt := Vector2(muzzle.x - 1.0, muzzle.y + 0.8)
		var beam_len := 118.0 if wid == "m21" else 92.0
		var mid_pt := emit_pt + Vector2(beam_len * 0.48, 0.0)
		var end_pt := emit_pt + Vector2(beam_len, 0.0)
		# Emitter housing + glowing diode
		c.draw_rect(Rect2(emit_pt.x - 2.6, emit_pt.y - 1.1, 3.0, 2.2), Color(0.12, 0.14, 0.16, 0.95), true)
		c.draw_circle(emit_pt, 1.5, Color(laser_col.r, laser_col.g, laser_col.b, 0.95))
		# Outer soft beam + crisp core fading with distance
		c.draw_line(emit_pt, mid_pt, Color(laser_col.r, laser_col.g, laser_col.b, 0.24), 2.8)
		c.draw_line(mid_pt, end_pt, Color(laser_col.r, laser_col.g, laser_col.b, 0.09), 2.2)
		c.draw_line(emit_pt, mid_pt, Color(laser_col.r, laser_col.g, laser_col.b, 0.78), 1.0)
		c.draw_line(mid_pt, end_pt, Color(laser_col.r, laser_col.g, laser_col.b, 0.26), 0.8)
		c.draw_circle(emit_pt + Vector2(beam_len * 0.72, 0.0), 1.3, Color(laser_col.r, laser_col.g, laser_col.b, 0.55))

	# 3. Pyro / Thermite: animated glowing barrel tip (orange embers or cyan-blue pilot flame)
	var is_pyro := (wid == "ithaca_37" and bid == "a") or (wid == "flamethrower_m2a1" and bid in ["a", "b"]) or (wid == "flare_gun" and bid == "b")
	if is_pyro:
		var is_blue := bid == "b"
		var pulse := 0.82 + 0.18 * sin(_branch_fx_time * 15.0)
		var flicker := sin(_branch_fx_time * 27.0) * 0.85
		var outer_col := Color(0.18, 0.78, 1.0, 0.36 * pulse) if is_blue else Color(1.0, 0.36, 0.08, 0.38 * pulse)
		var mid_col := Color(0.42, 0.94, 1.0, 0.88 * pulse) if is_blue else Color(1.0, 0.62, 0.14, 0.90 * pulse)
		var core_col := Color(0.92, 0.99, 1.0, 0.96) if is_blue else Color(1.0, 0.95, 0.68, 0.96)
		var tip := Vector2(muzzle.x + 1.0, muzzle.y)
		# Heated barrel collar glow
		c.draw_line(Vector2(muzzle.x - 3.5, muzzle.y), Vector2(muzzle.x + 0.5, muzzle.y), Color(mid_col.r, mid_col.g, mid_col.b, 0.55), 2.4)
		# Pilot flame / ember halo
		c.draw_circle(tip + Vector2(1.2, flicker * 0.25), 3.6 * pulse, outer_col)
		c.draw_circle(tip + Vector2(1.6, flicker * 0.35), 2.1 * pulse, mid_col)
		c.draw_circle(tip + Vector2(0.8, 0.0), 1.1, core_col)
		# Drifting sparks/embers
		var spark_a := fposmod(_branch_fx_time * 3.4, 1.0)
		var spark_b := fposmod(_branch_fx_time * 2.7 + 0.48, 1.0)
		c.draw_circle(tip + Vector2(2.0 + spark_a * 6.0, sin(_branch_fx_time * 11.0) * 2.0 - spark_a * 1.4), 0.9 * (1.0 - spark_a * 0.5), Color(mid_col.r, mid_col.g, mid_col.b, (1.0 - spark_a) * 0.85))
		c.draw_circle(tip + Vector2(1.5 + spark_b * 5.0, cos(_branch_fx_time * 9.0) * 1.8 + spark_b * 1.2), 0.75 * (1.0 - spark_b * 0.5), Color(core_col.r, core_col.g, core_col.b, (1.0 - spark_b) * 0.8))

	# 4. Stealth / Suppressor: dark elongated suppressor barrel extension at muzzle
	var is_suppressor := (wid == "m3_grease_gun" and bid == "a") or (wid == "ak47" and bid == "b")
	if is_suppressor:
		var sup_len := 8.5 if wid == "ak47" else 7.2
		var sup_h := 3.0
		var sup_x := muzzle.x - 1.2
		var sup_y := muzzle.y - sup_h * 0.5
		c.draw_rect(Rect2(sup_x - 0.5, sup_y - 0.5, sup_len + 1.0, sup_h + 1.0), Color(0.05, 0.06, 0.07, 0.90), true)
		c.draw_rect(Rect2(sup_x, sup_y, sup_len, sup_h), Color(0.15, 0.17, 0.20, 0.98), true)
		c.draw_line(Vector2(sup_x + 0.6, sup_y + 0.6), Vector2(sup_x + sup_len - 0.8, sup_y + 0.6), Color(0.38, 0.42, 0.48, 0.78), 0.8)
		c.draw_line(Vector2(sup_x + sup_len * 0.38, sup_y), Vector2(sup_x + sup_len * 0.38, sup_y + sup_h), Color(0.07, 0.08, 0.10, 0.85), 0.8)
		c.draw_line(Vector2(sup_x + sup_len * 0.72, sup_y), Vector2(sup_x + sup_len * 0.72, sup_y + sup_h), Color(0.07, 0.08, 0.10, 0.85), 0.8)
		c.draw_rect(Rect2(sup_x + sup_len - 1.1, sup_y + 0.4, 1.1, sup_h - 0.8), Color(accent.r, accent.g, accent.b, 0.55), true)

	# 5. Heavy / Drum / Underbarrel / Twin silhouettes near weapon mount
	if (wid == "ak47" and bid == "a") or (wid == "m60" and bid == "a"):
		# Drum magazine underneath the receiver
		var drum_pos := Vector2(wrap_x + wrap_w * 0.55, muzzle.y + 4.4)
		var drum_r := 3.8 if wid == "m60" else 3.3
		c.draw_circle(drum_pos, drum_r + 0.7, Color(0.05, 0.06, 0.07, 0.92))
		c.draw_circle(drum_pos, drum_r, Color(0.18, 0.20, 0.23, 0.98))
		c.draw_arc(drum_pos, drum_r - 0.8, 0.0, TAU, 14, Color(0.42, 0.46, 0.52, 0.72), 0.8)
		c.draw_circle(drum_pos, 1.1, Color(accent.r, accent.g, accent.b, 0.88))
	elif wid == "m16a1" and bid == "c":
		# Underbarrel grenade launcher tube under forend
		var ub_x := wrap_x + 1.5
		var ub_len := maxf(7.5, muzzle.x - ub_x - 1.5)
		var ub_y := muzzle.y + 1.6
		c.draw_rect(Rect2(ub_x - 0.5, ub_y - 0.5, ub_len + 1.0, 3.8), Color(0.06, 0.07, 0.08, 0.92), true)
		c.draw_rect(Rect2(ub_x, ub_y, ub_len, 2.8), Color(0.20, 0.24, 0.19, 0.98), true)
		c.draw_line(Vector2(ub_x + 0.6, ub_y + 0.6), Vector2(ub_x + ub_len - 1.2, ub_y + 0.6), Color(0.45, 0.50, 0.42, 0.75), 0.8)
		c.draw_rect(Rect2(ub_x + ub_len - 1.4, ub_y - 0.2, 1.4, 3.2), Color(accent.r, accent.g, accent.b, 0.82), true)
	elif wid == "m72_law" and bid == "a":
		# Twin-barrel / twin-tube silhouette accent
		var tb_x := wrap_x - 0.5
		var tb_len := maxf(6.0, muzzle.x - tb_x + 1.2)
		var tb_y := muzzle.y + (2.6 if wid == "m72_law" else 1.8)
		var tb_h := 2.8 if wid == "m72_law" else 2.0
		c.draw_rect(Rect2(tb_x - 0.5, tb_y - 0.5, tb_len + 1.0, tb_h + 1.0), Color(0.05, 0.06, 0.08, 0.90), true)
		c.draw_rect(Rect2(tb_x, tb_y, tb_len, tb_h), Color(0.22, 0.24, 0.27, 0.98), true)
		c.draw_line(Vector2(tb_x + 0.5, tb_y + 0.5), Vector2(tb_x + tb_len - 0.8, tb_y + 0.5), Color(0.55, 0.58, 0.64, 0.75), 0.8)
		# Coupling band linking twin barrels
		var clamp_x := tb_x + tb_len * 0.62
		c.draw_rect(Rect2(clamp_x, muzzle.y - 1.2, 2.0, tb_y - muzzle.y + tb_h + 1.4), Color(accent.r, accent.g, accent.b, 0.85), true)


# Shared attachment position sampled from the actual rendered game sprite.
# The attached flash and the player game projectile use the same point.
func drawn_weapon_flash_pose(wid:String,secondary:bool=false)->Dictionary:
	var held:Sprite2D=_dual_weapon_sprite if secondary and is_instance_valid(_dual_weapon_sprite) and _dual_weapon_sprite.visible else _weapon_sprite
	if not is_instance_valid(held) or not held.visible:return {}
	var source:=_get_weapon_sprite_tex(wid)
	var texture:=held.texture
	if not source or not texture:return {}
	# Held illustrations are atlas-cropped to their opaque rectangle. Verify
	# identity against the original art, but sample the actual drawn region.
	if texture!=source and not (texture is AtlasTexture and texture.atlas==source):
		var actor:=get_parent() as PlayerEntity
		var finish:Texture2D=GearFinishArt.selected_texture(wid) if actor and not actor.is_remote_controlled and not actor.is_network_puppet else null
		if not finish or (texture!=finish and not (texture is AtlasTexture and texture.atlas==finish)):return {}
	var tip:Vector2=_get_held_art_tip_uv(texture)
	if held.flip_h:tip.x=1.-tip.x
	if held.flip_v:tip.y=1.-tip.y
	var drawn:=held.get_rect()
	var local_point:=drawn.position+drawn.size*tip
	var point:=held.to_global(local_point)
	var axis:=(held.to_global(local_point+Vector2(-1. if held.flip_h else 1.,0.))-point).normalized()
	return {"position":point,"angle":axis.angle()}


func stratagem_hand_world() -> Vector2:
	# Use the actual currently drawn held beacon location without moving the actor.
	if is_instance_valid(_weapon_sprite) and _weapon_sprite.visible:
		return _weapon_sprite.global_position
	return global_position + Vector2(0, -14)


func _show_held_sprite(discontinuity:bool)->void:
	# Update all actual texture, pose and scale fields before revealing.
	if discontinuity:_weapon_sprite.reset_physics_interpolation()
	_weapon_sprite.visible=true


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
