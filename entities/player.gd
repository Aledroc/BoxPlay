class_name PlayerEntity
extends "res://entities/creature_base.gd"

signal weapon_fired(player: PlayerEntity)
signal confirmed_shot(player:PlayerEntity,payload:Dictionary)
signal weapon_next(player: PlayerEntity)
signal weapon_prev(player: PlayerEntity)
signal weapon_selected(player: PlayerEntity, index: int)
signal active_weapon_changed(player: PlayerEntity, weapon: WeaponBase)
signal stamina_changed(current: float, max_val: float)
signal posture_changed(is_crouching: bool, is_diving: bool)
signal medkits_changed(current: int, max_val: int)

const AVATAR_PERKS=preload("res://scripts/gameplay/avatar_weapon_perks.gd")
const MAX_MEDKITS: int = 4
const MEDKIT_USE_DURATION: float = 1.5

const CROUCH_SPEED_MULT: float = 0.5
const CROUCH_SPREAD_MULT: float = 0.6
const SPRINT_SPEED_MULT: float = 1.5
const SPRINT_SPREAD_MULT: float = 1.4
const DIVE_DURATION: float = 1.0
const DIVE_SPEED_MULT: float = 1.85
const DIVE_STAMINA_COST: float = 25.0
const MAX_STAMINA: float = 100.0
const STAMINA_SPRINT_DRAIN_PER_SEC: float = 100.0 / 6.0
const STAMINA_REGEN_DELAY: float = 1.5
const STAMINA_REGEN_PER_SEC: float = 30.0
# Recover one quarter of the reserve before starting another run.
const STAMINA_SPRINT_START_FRACTION: float = 0.25

const BOB_FRONT = preload("res://assets/sprites/characters/player_bob/DefineSprite_710_GIJOE_Body_Front.png")
const BOB_SIDE  = preload("res://assets/sprites/characters/player_bob/DefineSprite_711_GIJOE_Body_Side.png")
const BOB_TOP   = preload("res://assets/sprites/characters/player_bob/DefineSprite_712_GIJOE_Body_Top.png")
const BOB_BACK  = preload("res://assets/sprites/characters/player_bob/DefineSprite_710_GIJOE_Body_Front.png")

const BON_FRONT = preload("res://assets/sprites/characters/player_bon/DefineSprite_722_Bond_Body_Front.png")
const BON_SIDE  = preload("res://assets/sprites/characters/player_bon/DefineSprite_723_Bond_Body_Side.png")
const BON_BACK  = preload("res://assets/sprites/characters/player_bon/DefineSprite_720_Bond_Body_Back.png")
const BON_TOP   = preload("res://assets/sprites/characters/player_bon/DefineSprite_725_Bond_Body_Top.png")

const HEAD_FRONT = preload("res://assets/sprites/characters/head_front_mc.png")
const HEAD_SIDE  = preload("res://assets/sprites/characters/head_side_mc.png")
const HEAD_BACK  = preload("res://assets/sprites/characters/head_back_mc.png")

const MAX_NAME_LENGTH: int = 16
const WEAPON_SLOT_ORDER: Dictionary = {
	"pistol": 1,
	"shotgun": 2,
	"uzi": 3,
	"grenade": 4,
	"barrel": 5,
	"mine": 6,
	"rocket": 7,
	"railgun": 8,
	"fake_wall": 9
}
const DEFAULT_SLOT_SKINS: Dictionary = {
	1: "gijoe",
	2: "bond",
	3: "swat",
	4: "bambo"
}
const PLAYER_COLORS: Dictionary = {
	1: Color(0.95, 0.22, 0.22, 1.0),
	2: Color(0.22, 0.56, 1.0, 1.0),
	3: Color(0.22, 0.85, 0.30, 1.0),
	4: Color(1.0, 0.62, 0.12, 1.0)
}

@export var player_index: int = 1:
	set(val):
		player_index = clampi(val, 1, 4)
		_setup_player_appearance()
		_update_name_label()

@export var skin_id: String = "":
	set(val):
		skin_id = val.strip_edges().to_lower()
		_setup_player_appearance()

@export var player_name: String = "Player":
	set(val):
		var clean := val.strip_edges()
		if clean.length() > MAX_NAME_LENGTH:
			clean = clean.substr(0, MAX_NAME_LENGTH)
		player_name = "Player" if clean.is_empty() else clean
		_name_explicitly_set = true
		_update_name_label()

@export var use_mouse_aim: bool = true
@export var rotation_speed: float = 18.0
@export var regen_duration_seconds: float = 30.0 # AS2 CThing_Creature_Player.as:354: full regen in 30s (mMaxLife / (25 * 30) per tick)

var input_manager: Node = null
var current_aim_direction: Vector2 = Vector2.RIGHT
var move_velocity: Vector2 = Vector2.ZERO

var last_attacker: Node = null
var last_damage_type: String = ""
var last_attacker_peer_id: int = 0
var lobby_invulnerable: bool = false
var spawn_invulnerability_timer: float = 0.0
var fever_timer: float = 0.0
var stratagem_holding: bool = false
var stratagem_input_active: bool = false
var stratagem_throw_timer:float=0.0

func play_stratagem_throw()->void:
	stratagem_throw_timer=.42

var carried_trophies: Dictionary = {"dogtag": 0, "intel": 0, "blackbox": 0}

# Inventory of WeaponBase instances
var weapons: Array[WeaponBase] = []
var active_weapon_index: int = 0
var active_weapon: WeaponBase = null
# Fixed mission inventory; slot 3 exists only after a host-approved equipment
# pickup. The grenade belt is independent and slot 4 is a terrain tool.
var operation_slots_enabled:=false
var operation_slots:Dictionary={}
var operation_selected_slot:=1
var operation_grenade:WeaponBase=null
# A separate inventory UI selection, not the current hand item.
var operation_grenade_selected:=false
var operation_selection_seq:=0
var operation_selection_pending:=false
var operation_confirm_click_latch:=false
const GAME_THROW_CHARGE_SECONDS:=1.15
var game_throw_charging:=false
var game_throw_charge:=0.0
var _game_throw_point:Variant=null

# 2.5D visual components
var tex_front: Texture2D = BOB_FRONT
var tex_side: Texture2D = BOB_SIDE
var tex_back: Texture2D = BOB_BACK
var tex_top: Texture2D = BOB_TOP

var walk_anim_timer: float = 0.0
# Standard utility equipment for every operative; never consumes a firearm
# slot or ammunition. This action only interacts with terrain vegetation.
const DEFAULT_UTILITY_TOOL:String="machete"
const BRUSH_ACTION_DURATION:=.72
var utility_tool_id:String=DEFAULT_UTILITY_TOOL
var brush_clear_timer:float=0.
var brush_clear_direction:Vector2=Vector2.RIGHT
var _brush_pending_gate:int=-1
var _brush_swing_played:=false
var _forest_poison_icon:Label

var base_sprite_rotation: float = 0.0

# LAN Multiplayer state (inactive during offline Single / local Coop / local DeathMatch)
## Mission modifiers and heavy cargo change how fast the player moves.
## Terrain and cargo are independent so dropping a box preserves swamp speed.
var speed_multiplier: float = 1.0
var friction_multiplier: float = 1.0
var is_crouching: bool = false
var is_sprinting: bool = false
var is_diving: bool = false
var dive_timer: float = 0.0
var dive_direction: Vector2 = Vector2.ZERO
var stamina: float = MAX_STAMINA
var max_stamina: float = MAX_STAMINA
var squad_medical_mult:=1.0
var stamina_regen_delay_timer: float = 0.0
var medkits: int = MAX_MEDKITS
var is_healing: bool = false
var heal_timer: float = 0.0

var operation_upgrade_levels:Dictionary={}
var operation_weapon_branches:Dictionary={}
var last_shot_dual_hand:=false
var akimbo_momentum_left:=0.
var avatar_dash_left:=0.0
var avatar_reload_left:=0.0
var avatar_reload_item:WeakRef
var avatar_fire_left:=0.0
var avatar_fire_item: String=""
var _predicted_dual_count:=0
var use_operation_upgrade_levels:=false
var is_network_puppet: bool = false
var is_remote_controlled: bool = false
var map_open := false
var carrying_cargo := false
var cargo_texture: Texture2D
var carrying_shell := false

func cargo_speed_factor() -> float:
	return (0.45 if carrying_shell else (0.72 if carrying_cargo else 1.0))*clampf(float(get_meta("operation_stretcher_speed",1.)),.7,1.)*clampf(float(get_meta("operation_courier_speed",1.)),.7,1.)*clampf(float(get_meta("operation_screen_speed",1.)),.7,1.)

# A temporary game crossing moderates only the deep-water terrain penalty.
# All other overlapping terrain penalties and sprint restrictions survive.
func terrain_mobility_mult()->float:
	if not has_meta("operation_crossing_speed") or not bool(get_meta("in_deep_water",false)):
		return super.terrain_mobility_mult()
	var result:=float(get_meta("operation_crossing_speed"))
	var zones:Dictionary=get_meta("terrain_zones",{})
	var raised:=zones.values().any(func(entry):return entry.kind=="marsh_boardwalk")
	for entry in zones.values():
		if entry.kind=="deep_water" or (raised and entry.kind in ["swamp","marsh_mud"]):continue
		result=minf(result,float(entry.multiplier))
	return result

var input_locked: bool = false
# Cinematic presentation only: grounded game coordinates remain authoritative.
var airlift_active:=false
var airlift_offset:=Vector2.ZERO
var airlift_land_timer:=0.
var _airlift_collision_layer:=0
var _airlift_collision_mask:=0
var _airlift_old_lock:=false
var _airlift_old_z:=0
var _airlift_old_interpolation:=Node.PHYSICS_INTERPOLATION_MODE_INHERIT
var _airlift_visual_interpolation:=Node.PHYSICS_INTERPOLATION_MODE_INHERIT

# Short emergency exit presentation. The exit point is authoritative;
# the rig traces a visible arc from the seat to this grounded position.
const JEEP_EJECT_SECONDS:=.64
var jeep_eject_active:=false
var jeep_eject_progress:=0.
var jeep_eject_height:=0.
var _jeep_eject_start:=Vector2.ZERO
var _jeep_eject_dir:=Vector2.RIGHT
var _jeep_eject_tween:Tween
var _jeep_eject_old_lock:=false
var _jeep_eject_old_z:=0

func begin_jeep_eject(origin:Vector2,landing:Vector2,direction:Vector2)->bool:
	if is_dead or airlift_active or jeep_eject_active or not is_inside_tree() or not origin.is_finite() or not landing.is_finite():return false
	_jeep_eject_old_lock=input_locked;_jeep_eject_old_z=z_index
	jeep_eject_active=true;input_locked=true;visible=true;z_index=20
	global_position=landing;_jeep_eject_start=origin-landing
	_jeep_eject_dir=direction.normalized() if direction.length_squared()>.001 else Vector2.RIGHT
	facing_direction=_jeep_eject_dir;current_aim_direction=_jeep_eject_dir
	velocity=Vector2.ZERO;move_velocity=Vector2.ZERO;knockback_velocity=Vector2.ZERO
	remote_move_vec=Vector2.ZERO;remote_fire=false;remote_fire_alt=false;remote_run=false
	_prediction_move=Vector2.ZERO;_prediction_history.clear();_prediction_error=Vector2.ZERO
	is_sprinting=false;is_diving=false;dive_timer=0.
	if is_instance_valid(name_label):name_label.hide()
	if is_instance_valid(color_indicator):color_indicator.hide()
	reset_physics_interpolation()
	_advance_jeep_eject(0.)
	_jeep_eject_tween=create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_jeep_eject_tween.tween_method(_advance_jeep_eject,0.,1.,JEEP_EJECT_SECONDS)
	_jeep_eject_tween.tween_callback(func():_finish_jeep_eject(true))
	return true

func _advance_jeep_eject(t:float)->void:
	if not jeep_eject_active:return
	jeep_eject_progress=clampf(t,0.,1.)
	var u:=smoothstep(0.,.84,t)
	jeep_eject_height=30.*sin(PI*clampf(t/.84,0.,1.))
	if is_instance_valid(visual_root):
		visual_root.position=_jeep_eject_start*(1.-u)+Vector2(0,-jeep_eject_height)

func _finish_jeep_eject(landed:bool=false)->void:
	if not jeep_eject_active:return
	jeep_eject_active=false
	if _jeep_eject_tween and _jeep_eject_tween.is_valid() and not landed:_jeep_eject_tween.kill()
	_jeep_eject_tween=null
	jeep_eject_progress=0.;jeep_eject_height=0.;z_index=_jeep_eject_old_z;input_locked=_jeep_eject_old_lock
	if is_instance_valid(visual_root):visual_root.position=Vector2.ZERO
	_refresh_overhead_presentation()
	reset_physics_interpolation()
	if landed and not is_dead:play_action_sound("Creature.HitFloor.wav",360.,.54)

func set_airlift_visual(ground:Vector2,offset:Vector2,direction:Vector2,shown:bool)->void:
	if not airlift_active:
		_airlift_collision_layer=collision_layer;_airlift_collision_mask=collision_mask
		_airlift_old_lock=false if is_dead else input_locked;_airlift_old_z=z_index
		airlift_active=true;input_locked=true;collision_layer=0;collision_mask=0;z_index=6
		_airlift_old_interpolation=physics_interpolation_mode;physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		if is_instance_valid(visual_root):
			_airlift_visual_interpolation=visual_root.physics_interpolation_mode;visual_root.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		grant_spawn_invulnerability(10.)
		if is_dead and is_instance_valid(visual_root):
			if _death_visual_tween and _death_visual_tween.is_valid():_death_visual_tween.kill()
			visual_root.modulate=Color.WHITE
	global_position=ground;airlift_offset=offset
	velocity=Vector2.ZERO;move_velocity=Vector2.ZERO
	facing_direction=direction;current_aim_direction=direction
	visible=shown
	if is_instance_valid(name_label):name_label.hide()
	if is_instance_valid(color_indicator):color_indicator.hide()
	if is_instance_valid(visual_root):visual_root.position=offset

func finish_airlift()->void:
	if not airlift_active:return
	airlift_active=false;airlift_offset=Vector2.ZERO;airlift_land_timer=.23
	input_locked=_airlift_old_lock
	collision_layer=_airlift_collision_layer;collision_mask=_airlift_collision_mask;z_index=_airlift_old_z
	visible=true
	_refresh_overhead_presentation()
	if is_instance_valid(visual_root):
		visual_root.position=Vector2.ZERO;visual_root.physics_interpolation_mode=_airlift_visual_interpolation
	physics_interpolation_mode=_airlift_old_interpolation
	velocity=Vector2.ZERO;move_velocity=Vector2.ZERO
	remote_move_vec=Vector2.ZERO;remote_fire=false;remote_fire_alt=false
	_prediction_move=Vector2.ZERO;_prediction_seq=0;_prediction_history.clear();_prediction_error=Vector2.ZERO
	spawn_invulnerability_timer=2.
	reset_physics_interpolation()

var remote_move_vec: Vector2 = Vector2.ZERO
var remote_aim_vec: Vector2 = Vector2.ZERO
var remote_game_cursor:Variant=null
var remote_fire: bool = false
var remote_fire_alt:=false
var network_mech:CharacterBody2D=null
# A freed network vehicle may compare equal to null while it still owns
# the avatar's input/visibility. Track that ownership independently.
var _network_vehicle_claim:=false
var _network_vehicle_previous_lock:=false
var _network_vehicle_previous_visibility:=true
var remote_run:bool=false
var remote_input_seq:int=0
var remote_consumed_seq:int=0
var _remote_input_age:float=0.
var is_local_network_player:bool=false
var _prediction_move:=Vector2.ZERO
var _prediction_aim:=Vector2.ZERO
var _prediction_seq:int=0
var _prediction_history:Dictionary={}
var _prediction_error:=Vector2.ZERO
var _last_ack:int=0
var _shot_sequence:int=0
var confirmed_shot_pose:float=0.0
var _death_visual_tween:Tween
var _predicted_feedback: Array[Dictionary]=[]
var _visual_fire_cooldown:float=0.
var _visual_trigger_down:bool=false
var _puppet_target_pos: Vector2 = Vector2.ZERO
var _has_puppet_target: bool = false
var _name_explicitly_set: bool = false
var _single_player_cache_timer: float = 0.0
var _cached_single_player: bool = true

@onready var main_sprite: Sprite2D = get_node_or_null("VisualRoot/Sprite2D")
@onready var top_sprite: Sprite2D = get_node_or_null("VisualRoot/TopContainer/TopSprite")
@onready var body_sprite: Sprite2D = get_node_or_null("VisualRoot/BodySprite")
@onready var head_sprite: Sprite2D = get_node_or_null("VisualRoot/HeadSprite")
@onready var name_label: Label = get_node_or_null("NameLabel")
@onready var color_indicator: ColorRect = get_node_or_null("ColorIndicator")


func _init() -> void:
	add_to_group("players")


func _ready() -> void:
	var chest_lamp := ChestFlashlight.new()
	chest_lamp.name = "ChestFlashlight"
	add_child(chest_lamp)
	max_health = 100.0
	# AS2 CThing_Creature_Player: mSpeed = 0.16 cells/frame * 32 px/cell * 25 FPS = 128.0 px/s
	speed = 128.0
	# Reach full speed / stop within 1 physics tick at 25 TPS (128 / 0.04s = 3200)
	acceleration = 3200.0
	friction = 3200.0
	super._ready()

	# Add to players group for fast target querying by enemies
	add_to_group("players")
	# Water is deliberately passable only for infantry. Keep walls, other
	# actors and vehicle collision masks unchanged.
	for blocker in get_tree().get_nodes_in_group("wade_water_blocker"):
		if blocker is PhysicsBody2D:add_collision_exception_with(blocker)

	if has_node("/root/InputManager"):
		input_manager = get_node("/root/InputManager")

	if not _name_explicitly_set:
		_resolve_default_player_profile()

	_setup_player_appearance()
	_update_name_label()

	# Hook weapon signals to internal handlers
	weapon_fired.connect(_on_weapon_fired)
	weapon_next.connect(_on_weapon_next)
	weapon_prev.connect(_on_weapon_prev)
	weapon_selected.connect(_on_weapon_selected)

	# Equip default weapon (Pistol) if no weapons yet
	if weapons.is_empty():
		equip_weapon(WeaponPistol.new())
	else:
		_sync_visual_weapon_branch()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return
	if mb.button_index != MOUSE_BUTTON_WHEEL_UP and mb.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return
	if not _can_switch_weapon_with_wheel():
		return

	if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		prev_weapon()
	else:
		next_weapon()

	var vp := get_viewport()
	if vp:
		vp.set_input_as_handled()


func _can_switch_weapon_with_wheel() -> bool:
	if is_network_puppet or is_remote_controlled or is_dead or map_open or input_locked:
		return false
	if player_index != 1:
		return false
	var tree := get_tree()
	if tree and tree.paused:
		return false
	var p := get_parent()
	while p:
		if "is_game_over" in p and bool(p.is_game_over):
			return false
		if "hud" in p and p.hud != null and is_instance_valid(p.hud) and "is_paused" in p.hud and bool(p.hud.is_paused):
			return false
		p = p.get_parent()
	return true


func _physics_process(delta: float) -> void:
	delta = clampf(delta, 0.0, 0.1)
	if operation_confirm_click_latch and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):operation_confirm_click_latch=false
	if operation_grenade_selected and not is_network_puppet and is_remote_controlled and not can_select_operation_grenade():set_operation_grenade_selection(false)
	if is_network_puppet and _network_vehicle_claim and not is_instance_valid(network_mech):set_network_mech(null)
	_advance_avatar_perks(delta)
	if airlift_active or jeep_eject_active:return
	airlift_land_timer=maxf(0.,airlift_land_timer-delta)
	_update_brush_action(delta)
	_update_forest_poison_icon()
	stratagem_throw_timer=maxf(0.0,stratagem_throw_timer-delta)
	confirmed_shot_pose=maxf(0.0,confirmed_shot_pose-delta)
	akimbo_momentum_left=maxf(0.,akimbo_momentum_left-delta)
	_visual_fire_cooldown=maxf(0.,_visual_fire_cooldown-delta)
	if is_network_puppet:
		if is_instance_valid(network_mech):
			global_position=network_mech.global_position
			velocity=network_mech.velocity
			return
		var nm:=get_node_or_null("/root/NetworkManager")
		if is_local_network_player and (not nm or not nm.is_client() or nm.get_connected_peer_count()==0):
			_prediction_move=Vector2.ZERO;move_velocity=Vector2.ZERO;velocity=Vector2.ZERO
			_prediction_seq=0;_prediction_history.clear();_prediction_error=Vector2.ZERO;_predicted_feedback.clear();_visual_trigger_down=false
		if not is_dead and is_local_network_player and _prediction_seq>0:
			_predict_local_motion(delta)
		elif not is_dead and _has_puppet_target:
			if global_position.distance_squared_to(_puppet_target_pos) > 4096.0:
				global_position = _puppet_target_pos
			else:
				global_position = global_position.lerp(_puppet_target_pos, clampf(delta * 22.0, 0.0, 1.0))
		if not is_dead:
			_update_walk_waddle(delta)
		return

	if is_dead:
		return
	if is_remote_controlled:
		_remote_input_age+=delta
		if _remote_input_age>0.55:
			remote_move_vec=Vector2.ZERO
			remote_fire=false
			remote_fire_alt=false
			remote_run=false
			stratagem_input_active=false
			stratagem_holding=false
		elif _remote_input_age>0.25:
			remote_move_vec=remote_move_vec.lerp(Vector2.ZERO,clampf(delta*8.0,0.0,1.0))
			remote_fire=false
			remote_fire_alt=false

	if spawn_invulnerability_timer > 0.0:
		spawn_invulnerability_timer = maxf(0.0, spawn_invulnerability_timer - delta)
	if fever_timer > 0.0:
		fever_timer = maxf(0.0, fever_timer - delta)
	_single_player_cache_timer = maxf(0.0, _single_player_cache_timer - delta)

	super._physics_process(delta)
	_update_regen(delta)
	_update_medkit(delta)
	_handle_input(delta)
	_update_stamina_and_dive(delta)
	_handle_movement(delta)
	if is_remote_controlled:remote_consumed_seq=remote_input_seq
	_update_walk_waddle(delta)

func _update_forest_poison_icon()->void:
	if is_poisoned() and not is_dead:
		if not is_instance_valid(_forest_poison_icon):
			_forest_poison_icon=Label.new();_forest_poison_icon.name="PoisonStatus";_forest_poison_icon.text="ЯД";_forest_poison_icon.position=Vector2(12.,-54.);_forest_poison_icon.z_index=21
			_forest_poison_icon.add_theme_font_size_override("font_size",10);_forest_poison_icon.add_theme_color_override("font_color",Color("#cddd71"));_forest_poison_icon.add_theme_color_override("font_outline_color",Color("#202619"));_forest_poison_icon.add_theme_constant_override("outline_size",4);add_child(_forest_poison_icon)
		_forest_poison_icon.visible=true
	elif is_instance_valid(_forest_poison_icon):_forest_poison_icon.visible=false

func show_forest_hazard_notice(message:String,tint:Color)->void:
	var old:=get_node_or_null("ForestHazardNotice")
	if old:old.queue_free()
	var notice:=Label.new();notice.name="ForestHazardNotice";notice.text=message;notice.position=Vector2(-75.,-78.);notice.size=Vector2(150.,28.);notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;notice.z_index=22
	notice.add_theme_font_size_override("font_size",13);notice.add_theme_color_override("font_color",tint);notice.add_theme_color_override("font_outline_color",Color("#202619"));notice.add_theme_constant_override("outline_size",5)
	add_child(notice)
	var tween:=notice.create_tween();tween.tween_interval(1.0);tween.tween_property(notice,"modulate:a",0.,.5);tween.tween_callback(notice.queue_free)

func can_request_brush_clear()->bool:
	return utility_tool_id==DEFAULT_UTILITY_TOOL and not is_dead and not is_diving and not input_locked and not map_open and not stratagem_input_active and not is_stunned() and not is_aiding_ally() and not is_healing and not carrying_cargo and not airlift_active and not is_network_puppet and brush_clear_timer<=0.0

func request_brush_clear()->bool:
	if not can_request_brush_clear():return false
	var thickets:=get_tree().get_first_node_in_group("jungle_thicket_provider")
	if thickets!=null and thickets.try_clear(self):return true
	# A swing away from removable vegetation is an actual short game attack.
	begin_brush_action(current_aim_direction,-1)
	return true

func begin_brush_action(direction:Vector2,gate_id:int=-1)->void:
	brush_clear_direction=direction.normalized() if direction.length_squared()>.01 else facing_direction
	brush_clear_timer=BRUSH_ACTION_DURATION
	_brush_swing_played=false
	_brush_pending_gate=gate_id
	is_sprinting=false

func _update_brush_action(delta:float)->void:
	var previous:=brush_clear_timer
	brush_clear_timer=maxf(0.,brush_clear_timer-delta)
	if not _brush_swing_played and previous>BRUSH_ACTION_DURATION*.60 and brush_clear_timer<=BRUSH_ACTION_DURATION*.60:
		_brush_swing_played=true
		var sound:=get_node_or_null("/root/SoundManager")
		if sound:
			var listener:=global_position
			var nm:=get_node_or_null("/root/NetworkManager")
			var slot:int=nm.get_local_player_index() if nm and nm.is_network_active() else 1
			for player in get_tree().get_nodes_in_group("players"):
				if player is PlayerEntity and player.player_index==slot:listener=player.global_position;break
			sound.play_sound_positional("brush/swing.ogg",listener,global_position,360.,.66)
	if is_network_puppet:return
	# The authority resolves the swing at the visual release of the stroke,
	# not when the tool is drawn. Revalidate position at this instant.
	var release:=BRUSH_ACTION_DURATION*.47
	if previous>release and brush_clear_timer<=release:
		var id:=_brush_pending_gate
		_brush_pending_gate=-1
		if is_dead or is_diving:return
		if id>=0:
			var thickets:=get_tree().get_first_node_in_group("jungle_thicket_provider")
			if thickets:thickets.apply_brush_cut(self,id)
		_machete_game_hit()

func grant_avatar_dash()->void:
	if not is_network_puppet and not is_dead:avatar_dash_left=1.5

func grant_avatar_reload(item:WeaponBase)->void:
	if not is_network_puppet and not is_dead and is_instance_valid(item) and item.weapon_owner==self:
		avatar_reload_left=5.0
		avatar_reload_item=weakref(item)

func _mark_avatar_fire(item:WeaponBase)->void:
	if not is_instance_valid(item):return
	avatar_fire_left=.20
	avatar_fire_item=item.weapon_id

func _advance_avatar_perks(delta:float)->void:
	if is_dead:
		_clear_avatar_perks();return
	avatar_dash_left=maxf(0.0,avatar_dash_left-delta)
	avatar_reload_left=maxf(0.0,avatar_reload_left-delta)
	avatar_fire_left=maxf(0.0,avatar_fire_left-delta)
	if avatar_reload_left<=0.0:avatar_reload_item=null
	if avatar_fire_left<=0.0:avatar_fire_item=""

func _clear_avatar_perks()->void:
	avatar_dash_left=0.0;avatar_reload_left=0.0;avatar_reload_item=null;avatar_fire_left=0.0;avatar_fire_item=""
	if has_meta(SmokeCloudEffect.COVER_META):remove_meta(SmokeCloudEffect.COVER_META)

func grant_akimbo_momentum()->void:
	if not is_network_puppet and not is_dead:akimbo_momentum_left=2.

func _machete_game_hit()->void:
	if not is_inside_tree() or is_network_puppet or is_dead:return
	var near:Array[CreatureBase]=[]
	var scores:Array[float]=[]
	for candidate in get_tree().get_nodes_in_group("enemies"):
		if not candidate is CreatureBase or candidate.is_dead or candidate.is_ground_emerging() or candidate.get_meta("network_visual_puppet",false) or candidate.monster_id in ["sov_tank","sov_air"]:continue
		var offset:Vector2=candidate.global_position-global_position
		var distance:=offset.length_squared()
		if distance>40.*40. or (distance>9. and offset.normalized().dot(brush_clear_direction)<.20):continue
		var idx:=scores.size()
		while idx>0 and distance<scores[idx-1]:idx-=1
		if idx>=3:continue
		scores.insert(idx,distance);near.insert(idx,candidate)
		if near.size()>3:scores.pop_back();near.pop_back()
	for enemy in near:
		if not is_instance_valid(enemy) or enemy.is_dead:continue
		var query:=PhysicsRayQueryParameters2D.create(global_position,enemy.global_position,1,[get_rid()])
		if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():continue
		enemy.take_damage_info(DamageSystem.make_hit(24.,1,DamageSystem.TYPE_MELEE,self,DamageSystem.ZONE_BODY,brush_clear_direction,Vector2.ZERO,false))

func set_crouching(enabled: bool) -> void:
	if is_diving:
		return
	if enabled:
		is_sprinting = false
	if is_crouching == enabled:
		return
	is_crouching = enabled
	posture_changed.emit(is_crouching, is_diving)


func toggle_crouch() -> void:
	set_crouching(not is_crouching)


func try_dive(dir: Vector2 = Vector2.ZERO) -> bool:
	if brush_clear_timer>0.:return false
	if carrying_shell or is_dead or is_diving or is_stunned() or stamina < DIVE_STAMINA_COST:
		return false
	stamina = maxf(0.0, stamina - DIVE_STAMINA_COST)
	stamina_regen_delay_timer = STAMINA_REGEN_DELAY
	is_crouching = false
	is_sprinting = false
	is_diving = true
	dive_timer = DIVE_DURATION
	var base_dir: Vector2 = dir if dir != Vector2.ZERO else facing_direction
	dive_direction = base_dir.normalized() if base_dir != Vector2.ZERO else Vector2.RIGHT
	stamina_changed.emit(stamina, max_stamina)
	posture_changed.emit(is_crouching, is_diving)
	return true


func try_reload() -> bool:
	if brush_clear_timer>0. or is_aiding_ally():return false
	if active_weapon == null or is_dead or is_diving:
		return false
	return active_weapon.start_reload()


func is_aiding_ally()->bool:
	return bool(get_meta("ally_aid_active",false))

# The manifest is frozen at launch. Reapplication preserves the
# existing stamina fraction instead of creating a free refill.
func apply_squad_preparation(active:Array)->void:
	var fraction:=clampf(stamina/maxf(1.,max_stamina),0.,1.)
	max_stamina=MAX_STAMINA*1.15 if "march" in active else MAX_STAMINA
	stamina=max_stamina*fraction
	squad_medical_mult=.8 if "medic" in active else 1.
	stamina_changed.emit(stamina,max_stamina)

func try_use_medkit() -> bool:
	if is_dead or is_healing or is_aiding_ally() or medkits <= 0 or (health >= max_health and not is_burning() and not is_poisoned()):
		return false
	is_healing = true
	heal_timer = MEDKIT_USE_DURATION*squad_medical_mult
	return true


func cancel_medkit() -> void:
	if is_healing:
		is_healing = false
		heal_timer = 0.0


func refill_medkits(amount: int = MAX_MEDKITS) -> void:
	var next_val := clampi(medkits + amount, 0, MAX_MEDKITS)
	if next_val != medkits:
		medkits = next_val
		medkits_changed.emit(medkits, MAX_MEDKITS)


func _update_medkit(delta: float) -> void:
	if not is_healing:
		return
	heal_timer = maxf(0.0, heal_timer - delta)
	if heal_timer <= 0.0:
		is_healing = false
		heal_timer = 0.0
		medkits = maxi(0, medkits - 1)
		health = max_health
		clear_status(DamageSystem.STATUS_BURN)
		clear_status(DamageSystem.STATUS_POISON)
		health_changed.emit(health, max_health)
		medkits_changed.emit(medkits, MAX_MEDKITS)


# Arcade accuracy is separate from the cosmetic focus vignette.
func get_spread_multiplier() -> float:
	var mult:=CROUCH_SPREAD_MULT if is_crouching else (SPRINT_SPREAD_MULT if is_sprinting else (1.15 if move_velocity.length_squared()>16. else 1.0))
	if is_game_focus_held():mult*=.55
	return mult*AVATAR_PERKS.spread_mult(self,active_weapon)

func is_game_focus_held()->bool:
	if is_dead or input_locked or map_open or is_diving or stratagem_input_active or stratagem_holding or operation_grenade_selected or airlift_active:return false
	if is_remote_controlled:return remote_fire_alt
	return player_index==1 and use_mouse_aim and (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_action_pressed("p1_fire_alt"))

# A point in the 2D game world, never a physical trajectory. Remote peers
# retain their previous direction-only behavior until the LAN pass.
func local_game_cursor_point()->Variant:
	if not is_inside_tree() or not use_mouse_aim or player_index!=1 or is_remote_controlled or is_network_puppet:return null
	return _game_throw_point if _game_throw_point is Vector2 else get_global_mouse_position()


# Identical eligibility for the authoritative movement and local LAN prediction.
# Continuing a run may spend the last reserve; a new run needs useful stamina.
func _can_sprint(move_dir:Vector2,run:bool)->bool:
	if not run or move_dir.length_squared()<.0001 or is_dead or is_diving or is_crouching or is_stunned() or input_locked or map_open or stratagem_input_active or is_fitting_backwear() or airlift_active:return false
	if brush_clear_timer>0. or carrying_cargo or speed_multiplier<.85 or bool(get_meta("in_deep_water",false)) or int(get_meta("lobby_bar_seat",-1))>=0 or is_instance_valid(network_mech):return false
	if active_weapon!=null and active_weapon.weapon_category==WeaponData.CAT_HEAVY:return false
	return stamina>0.0 if is_sprinting else stamina>=max_stamina*STAMINA_SPRINT_START_FRACTION

func _update_stamina_and_dive(delta: float) -> void:
	if is_diving:
		dive_timer = maxf(0.0, dive_timer - delta)
		if dive_timer <= 0.0:
			is_diving = false
			dive_timer = 0.0
			posture_changed.emit(is_crouching, is_diving)
		return

	var move_dir := Vector2.ZERO
	var want_sprint := false
	if not is_stunned() and not input_locked and not map_open and not stratagem_input_active and not is_fitting_backwear():
		if is_remote_controlled or (input_manager and player_index==1):
			move_dir=remote_move_vec if is_remote_controlled else input_manager.get_p1_move_vector()
			var sprint_key:bool=remote_run if is_remote_controlled else input_manager.is_p1_sprinting()
			want_sprint=_can_sprint(move_dir,sprint_key)

	if want_sprint:
		is_sprinting = true
		stamina = maxf(0.0, stamina - STAMINA_SPRINT_DRAIN_PER_SEC * delta)
		stamina_regen_delay_timer = STAMINA_REGEN_DELAY
		stamina_changed.emit(stamina, max_stamina)
		if stamina <= 0.0:
			is_sprinting = false
	else:
		is_sprinting = false

	if not is_diving and not is_sprinting and stamina < max_stamina:
		if stamina_regen_delay_timer > 0.0:
			stamina_regen_delay_timer = maxf(0.0, stamina_regen_delay_timer - delta)
		else:
			stamina = minf(max_stamina, stamina + STAMINA_REGEN_PER_SEC * delta)
			stamina_changed.emit(stamina, max_stamina)


func apply_fever(duration: float = 6.0) -> void:
	fever_timer = maxf(fever_timer, duration)


func _update_walk_waddle(delta: float) -> void:
	# The approved independent hero rig already supplies articulated support
	# and bobbing. Do not lift the entire actor a second time.
	if visual_root:
		var rig=visual_root.get("_body_rig")
		if rig and rig.has_method("uses_reference_pose") and rig.uses_reference_pose():
			visual_root.position.y=0.0
			return
	# 2.5D walking waddle animation
	var vel_len_sq := velocity.length_squared()
	if vel_len_sq > 25.0:
		walk_anim_timer += delta * (sqrt(vel_len_sq) / maxf(speed, 1.0)) * 14.0
		var waddle_tilt = sin(walk_anim_timer) * 0.06
		var waddle_bounce = absf(sin(walk_anim_timer)) * 1.5
		if visual_root:
			visual_root.position.y = -waddle_bounce
		if main_sprite:
			main_sprite.rotation = base_sprite_rotation + waddle_tilt
	else:
		if visual_root:
			visual_root.position.y = move_toward(visual_root.position.y, 0.0, delta * 20.0)
		if main_sprite:
			main_sprite.rotation = move_toward(main_sprite.rotation, base_sprite_rotation, delta * 10.0)


func _is_single_player() -> bool:
	if _single_player_cache_timer <= 0.0:
		_single_player_cache_timer = 0.5
		if is_inside_tree():
			_cached_single_player = get_tree().get_nodes_in_group("players").size() <= 1
		else:
			_cached_single_player = true
	return _cached_single_player


func is_fitting_backwear()->bool:
	if is_remote_controlled or is_network_puppet:return false
	return bool(get_meta("operation_backwear_animate",false)) or (is_instance_valid(visual_root) and visual_root.has_method("is_fitting_backwear") and visual_root.is_fitting_backwear())

func _handle_input(delta: float) -> void:
	if is_stunned() or map_open or input_locked or is_fitting_backwear():
		return
	if not input_manager and has_node("/root/InputManager"):
		input_manager = get_node("/root/InputManager")
	if not input_manager:
		return

	var move_vec := Vector2.ZERO
	var aim_vec := Vector2.ZERO
	var is_firing := false
	var next_wep := false
	var prev_wep := false
	var single_player := _is_single_player()

	if is_remote_controlled:
		move_vec = remote_move_vec
		aim_vec = remote_aim_vec if remote_aim_vec != Vector2.ZERO else move_vec
		is_firing = remote_fire
	elif player_index == 1:
		move_vec = Vector2.ZERO if stratagem_input_active else input_manager.get_p1_move_vector()
		if use_mouse_aim:
			var to_mouse := get_global_mouse_position() - global_position
			if to_mouse.length_squared() > 1.0:
				aim_vec = to_mouse.normalized()
			if not stratagem_input_active:
				is_firing = input_manager.is_p1_firing(false)
				if input_manager.is_p1_dive_just_pressed():
					try_dive(move_vec)
		else:
			aim_vec = move_vec
			if not stratagem_input_active:
				is_firing = input_manager.is_p1_firing(single_player or _is_lan_host())
		if not stratagem_input_active:
			if input_manager.is_p1_reload_just_pressed():
				try_reload()
			if input_manager.is_p1_crouch_just_pressed():
				toggle_crouch()
			if input_manager.is_p1_medkit_just_pressed():
				try_use_medkit()
			if input_manager.is_p1_clear_brush_just_pressed():
				request_brush_clear()
			next_wep = input_manager.is_p1_next_weapon()
			prev_wep = input_manager.is_p1_prev_weapon()
	else:
		move_vec = input_manager.get_p2_move_vector()
		aim_vec = move_vec
		is_firing = input_manager.is_p2_firing()
		next_wep = input_manager.is_p2_next_weapon()
		prev_wep = input_manager.is_p2_prev_weapon()
		if input_manager.is_p2_clear_brush_just_pressed():request_brush_clear()

	# Aim / Facing handling
	if aim_vec != Vector2.ZERO:
		current_aim_direction = aim_vec.normalized()
		if use_mouse_aim and player_index == 1 and not is_remote_controlled:
			facing_direction = current_aim_direction
		else:
			# Smooth or direct rotation towards aim direction
			var target_angle = current_aim_direction.angle()
			var current_angle = facing_direction.angle()
			var new_angle = rotate_toward(current_angle, target_angle, rotation_speed * delta)
			facing_direction = Vector2.from_angle(new_angle)

	# A selected inventory card owns the confirmation click, not the
	# ordinary hand-item input. Keep the existing common facing/movement.
	if operation_grenade_selected or operation_confirm_click_latch or bool(get_meta("lobby_social_zone",false)):return
	# Firing & Weapon Switch
	if is_firing and brush_clear_timer<=0. and not stratagem_holding and not stratagem_input_active and not is_healing and not is_aiding_ally():
		weapon_fired.emit(self)

	if next_wep:
		weapon_next.emit(self)
	elif prev_wep:
		weapon_prev.emit(self)

	# AS2 CThing_Creature_Player: number shortcuts 0-9 only apply in Single Player mode (and LAN Host P1)
	if player_index == 1 and (single_player or _is_lan_host()):
		var shortcut_idx = input_manager.get_selected_weapon_shortcut()
		if shortcut_idx != -1:
			select_weapon_by_slot(shortcut_idx)


func _is_lan_host() -> bool:
	return has_node("/root/NetworkManager") and get_node("/root/NetworkManager").is_host()


func _handle_movement(delta: float) -> void:
	if int(get_meta("lobby_bar_seat",-1))>=0:
		move_velocity=Vector2.ZERO;velocity=Vector2.ZERO;return
	if map_open:
		move_velocity = Vector2.ZERO
		velocity = Vector2.ZERO
		return
	if not input_manager and has_node("/root/InputManager"):
		input_manager = get_node("/root/InputManager")

	var move_dir := Vector2.ZERO
	if is_stunned() or map_open or input_locked or stratagem_input_active or is_fitting_backwear():
		move_dir = Vector2.ZERO
	elif is_remote_controlled:
		move_dir = remote_move_vec
	elif is_local_network_player:
		move_dir = _prediction_move
	elif input_manager:
		if player_index == 1:
			move_dir = input_manager.get_p1_move_vector()
		else:
			move_dir = input_manager.get_p2_move_vector()

	if is_diving:
		var dive_factor: float = 0.4 + 0.6 * clampf(dive_timer / DIVE_DURATION, 0.0, 1.0)
		move_velocity = dive_direction * speed * DIVE_SPEED_MULT * dive_factor * (terrain_mobility_mult() if bool(get_meta("in_deep_water",false)) else 1.)
	elif move_dir != Vector2.ZERO:
		var meta_speed_mult := float(get_meta("speed_mult")) if has_meta("speed_mult") else 1.0
		var wep_speed_mult: float = (active_weapon.move_speed_mult if active_weapon != null else 1.0)*AVATAR_PERKS.movement_mult(self,active_weapon)
		var posture_mult: float = CROUCH_SPEED_MULT if is_crouching else (SPRINT_SPEED_MULT if is_sprinting else 1.0)
		if is_sprinting and akimbo_momentum_left>0.:posture_mult*=1.15
		if bool(get_meta("in_deep_water",false)):posture_mult=minf(posture_mult,1.)
		var brush_mult:=.35 if brush_clear_timer>0. else 1.
		var target_vel = move_dir.normalized() * speed * brush_mult * speed_multiplier * cargo_speed_factor() * hazard_speed_mult * terrain_mobility_mult() * meta_speed_mult * wep_speed_mult * posture_mult
		move_velocity = move_velocity.move_toward(target_vel, acceleration * delta)
	else:
		move_velocity = move_velocity.move_toward(Vector2.ZERO, friction * friction_multiplier * delta)

	# Combine base movement velocity with external knockback without corrupting move_velocity on wall impact
	velocity = move_velocity + knockback_velocity
	move_and_slide()


# ==============================================================================
# WEAPON & INVENTORY MANAGEMENT
# ==============================================================================

func configure_operation_slots(selection:Array,replica:bool=false)->void:
	operation_slots_enabled=true
	for old in weapons:
		if is_instance_valid(old):old.queue_free()
	weapons.clear();active_weapon=null;active_weapon_index=-1
	operation_slots.clear();operation_grenade=null;operation_selected_slot=1
	operation_grenade_selected=false;operation_selection_pending=false;cancel_game_throw_charge()
	for i in 3:
		var id:String=str(selection[i]) if i<selection.size() else ["shotgun","pistol","grenade"][i]
		var item:=MissionWorld._make_weapon(id)
		if not item:item=MissionWorld._make_weapon(["shotgun","pistol","grenade"][i])
		item.weapon_category=[WeaponData.CAT_PRIMARY,WeaponData.CAT_SECONDARY,WeaponData.CAT_GRENADE][i]
		if i==2:WeaponData.prepare_operation_grenade(item)
		equip_weapon(item)
		if replica:item.set_physics_process(false)
		if i<2:operation_slots[i+1]=item
		else:operation_grenade=item
	select_weapon_by_slot(1)


func equip_operation_support(item:WeaponBase)->bool:
	if not operation_slots_enabled or not is_instance_valid(item):return false
	if item.weapon_id not in ["m60","flamethrower_m2a1","m79","m67","m79_thumper","m67_recoilless","m72_law"]:return false
	var previous:WeaponBase=operation_slots.get(3)
	item.weapon_category=WeaponData.CAT_HEAVY
	if is_instance_valid(previous) and WeaponData.resolve_id(previous.weapon_id)==WeaponData.resolve_id(item.weapon_id):
		if item.ammo!=WeaponBase.INFINITE_AMMO:previous.add_ammo(item.ammo)
		item.queue_free()
		return true
	var selected:=operation_selected_slot
	if is_instance_valid(previous):
		weapons.erase(previous)
		if active_weapon==previous:active_weapon=null
		previous.queue_free()
	equip_weapon(item)
	operation_slots[3]=item
	if selected==3:select_weapon_by_slot(3)
	else:select_weapon_by_slot(selected)
	return true


func operation_loadout_ids()->Array:
	var ids:Array=[]
	for slot in [1,2,3]:
		var item:WeaponBase=operation_slots.get(slot)
		ids.append(item.weapon_id if is_instance_valid(item) else "")
	ids.append(operation_grenade.weapon_id if is_instance_valid(operation_grenade) else "")
	return ids


func operation_loadout_ammo()->PackedInt32Array:
	var counts:=PackedInt32Array()
	for slot in [1,2,3]:
		var item:WeaponBase=operation_slots.get(slot)
		counts.append(item.ammo if is_instance_valid(item) else -1)
	counts.append(operation_grenade.ammo if is_instance_valid(operation_grenade) else 0)
	return counts


func apply_operation_slots_snapshot(record:Array)->void:
	if not operation_slots_enabled or record.size()!=3:return
	var ids:Array=record[1]
	var counts:PackedInt32Array=record[2]
	if ids.size()!=4 or counts.size()!=4:return
	# Spawn only visual inventory replicas from the host-selected items.
	for i in 4:
		var item:WeaponBase=operation_slots.get(i+1) if i<3 else operation_grenade
		var id:=str(ids[i])
		if is_instance_valid(item) and item.weapon_id!=id:
			weapons.erase(item)
			if active_weapon==item:active_weapon=null
			item.queue_free()
			if i<3:operation_slots.erase(i+1)
			else:operation_grenade=null
			item=null
		if not id.is_empty() and not is_instance_valid(item):
			item=MissionWorld._make_weapon(id)
			if item:
				item.weapon_category=[WeaponData.CAT_PRIMARY,WeaponData.CAT_SECONDARY,WeaponData.CAT_HEAVY,WeaponData.CAT_GRENADE][i]
				if i==3:WeaponData.prepare_operation_grenade(item)
				equip_weapon(item);item.set_physics_process(false)
				if i<3:operation_slots[i+1]=item
				else:operation_grenade=item
		if is_instance_valid(item):item.ammo=int(counts[i])
	var selected:=int(record[0])
	if selected!=operation_selected_slot or (selected!=4 and active_weapon!=operation_slots.get(selected)) or (selected==4 and active_weapon!=null):
		select_weapon_by_slot(selected)


func can_select_operation_grenade()->bool:
	return operation_slots_enabled and is_instance_valid(operation_grenade) and operation_grenade.ammo!=0 and not is_dead and not input_locked and not map_open and not carrying_cargo and not is_diving and not is_healing and not is_aiding_ally() and not stratagem_input_active and not stratagem_holding and brush_clear_timer<=0. and not airlift_active and not is_fitting_backwear()

func set_operation_grenade_selection(enabled:bool)->bool:
	operation_grenade_selected=enabled and can_select_operation_grenade()
	if not operation_grenade_selected:cancel_game_throw_charge()
	if operation_grenade_selected:remote_fire=false
	return operation_grenade_selected

func acknowledge_operation_selection(sequence:int,selected:bool)->void:
	if sequence<operation_selection_seq:return
	operation_selection_seq=sequence
	operation_selection_pending=false
	operation_grenade_selected=selected


func begin_game_throw_charge()->bool:
	if not operation_grenade_selected or not can_select_operation_grenade() or game_throw_charging:return false
	game_throw_charging=true;game_throw_charge=0.
	return true

func advance_game_throw_charge(dt:float)->void:
	if not game_throw_charging:return
	if not operation_grenade_selected or not can_select_operation_grenade():cancel_game_throw_charge();return
	game_throw_charge=clampf(game_throw_charge+maxf(0.,dt)/GAME_THROW_CHARGE_SECONDS,0.,1.)

func cancel_game_throw_charge()->void:
	game_throw_charging=false;game_throw_charge=0.

# An arcade interaction: map the hold meter to a distance in game pixels.
func game_throw_destination(pointer:Vector2)->Vector2:
	if not is_instance_valid(operation_grenade):return global_position
	var offset:=pointer-global_position
	var reach:=operation_grenade.range_px*lerpf(.18,1.,game_throw_charge)
	return global_position+offset.limit_length(reach)

func throw_operation_grenade(game_point:Variant=null)->bool:
	if not operation_slots_enabled or not is_instance_valid(operation_grenade) or is_network_puppet or is_dead or input_locked or map_open or carrying_cargo or is_diving or is_healing or is_aiding_ally() or stratagem_input_active or stratagem_holding or brush_clear_timer>0.:
		return false
	if operation_grenade.weapon_id=="signal_decoy" and operation_grenade.has_method("deploy_signal"):
		var stage:Node=get_parent()
		while is_instance_valid(stage) and not stage is MissionWorld:stage=stage.get_parent()
		return operation_grenade.deploy_signal(stage as MissionWorld,self,game_point)
	var direction:=current_aim_direction.normalized() if current_aim_direction.length_squared()>.01 else facing_direction
	if game_point is Vector2 and game_point.is_finite():
		var offset:Vector2=game_point-global_position
		if offset.length_squared()>.01:direction=offset.normalized()
	var origin:=global_position+direction*15.
	_game_throw_point=game_point
	var ok:=operation_grenade.fire(origin,direction)
	_game_throw_point=null
	if ok:
		_shot_sequence+=1
		confirmed_shot.emit(self,operation_grenade.network_shot_feedback(origin,direction,_shot_sequence,remote_input_seq))
	return ok


func _cycle_operation_slots(offset:int)->void:
	var choices:Array[int]=[1,2]
	if is_instance_valid(operation_slots.get(3)):choices.append(3)
	choices.append(4)
	var i:=choices.find(operation_selected_slot)
	select_weapon_by_slot(choices[posmod(i+offset,choices.size())])


## Add and equip a weapon instance by §24.3 WeaponData id (or alias).
func equip_weapon_by_id(weapon_id: String) -> WeaponBase:
	var w: WeaponBase = WeaponData.create_weapon_instance(weapon_id)
	if w == null:
		return null
	equip_weapon(w)
	return w


## Add and equip a weapon instance
func equip_weapon(weapon: WeaponBase) -> void:
	if not weapon:
		return

	const LEGACY_WEAPON_IDS: Array[String] = [
		"pistol", "shotgun", "uzi", "grenade", "barrel", "mine", "rocket", "railgun", "fake_wall"
	]
	if not weapon.data_applied and not LEGACY_WEAPON_IDS.has(weapon.weapon_id) and WeaponData.has_weapon(weapon.weapon_id):
		weapon.apply_weapon_data(WeaponData.get_weapon(weapon.weapon_id))

	# Check if player already possesses this weapon type
	for existing in weapons:
		if existing.weapon_id == weapon.weapon_id:
			# Replenish ammo instead of duplicating
			if weapon.ammo != WeaponBase.INFINITE_AMMO:
				existing.add_ammo(weapon.ammo)
			weapon.queue_free()
			return

	weapons.append(weapon)
	weapons.sort_custom(func(a: WeaponBase, b: WeaponBase) -> bool:
		return int(WEAPON_SLOT_ORDER.get(a.weapon_id, 99)) < int(WEAPON_SLOT_ORDER.get(b.weapon_id, 99))
	)
	add_child(weapon)
	weapon.weapon_owner = self
	UpgradeManager.apply_to_weapon(weapon,UpgradeManager.level_from_profile(operation_upgrade_levels,weapon.weapon_id,"weapon") if use_operation_upgrade_levels else -1,str(operation_weapon_branches.get(UpgradeManager.storage_key(weapon.weapon_id,"weapon"),"a")) if use_operation_upgrade_levels else "")

	# If this is the first weapon, select it; otherwise keep active_weapon_index synchronized after sort
	if active_weapon == null:
		select_weapon_index(0)
	else:
		var idx := weapons.find(active_weapon)
		if idx != -1:
			active_weapon_index = idx
		_sync_visual_weapon_branch()


## Sync the active weapon's armory branch visuals onto BoxheadVisual.
func _sync_visual_weapon_branch() -> void:
	var visual := visual_root if is_instance_valid(visual_root) else get_node_or_null("VisualRoot")
	if is_instance_valid(visual) and visual.has_method("set_weapon_branch"):
		if is_instance_valid(active_weapon):
			visual.set_weapon_branch(active_weapon.weapon_id, active_weapon.branch_id, active_weapon.tracer_color)
		else:
			visual.set_weapon_branch("", "", Color.TRANSPARENT)


## Switch weapon by index in inventory
func select_weapon_index(idx: int) -> void:
	if weapons.is_empty():
		active_weapon = null
		active_weapon_index = -1
		_sync_visual_weapon_branch()
		return

	active_weapon_index = posmod(idx, weapons.size())
	active_weapon = weapons[active_weapon_index]
	_sync_visual_weapon_branch()
	active_weapon_changed.emit(self, active_weapon)


## Cycle to next weapon
func next_weapon() -> void:
	if operation_slots_enabled:_cycle_operation_slots(1);return
	if weapons.size() > 1:
		select_weapon_index(active_weapon_index + 1)


## Cycle to previous weapon
func prev_weapon() -> void:
	if operation_slots_enabled:_cycle_operation_slots(-1);return
	if weapons.size() > 1:
		select_weapon_index(active_weapon_index - 1)


## Cursor-aligned game vector starts at the same animated origin as the shot.
static func game_cursor_direction(origin:Vector2,default_direction:Vector2,cursor:Variant)->Vector2:
	if not cursor is Vector2 or not cursor.is_finite():return default_direction
	var delta:Vector2=cursor-origin
	return delta.normalized() if delta.length_squared()>4. else default_direction

## Attempt to fire active weapon towards current facing direction
func fire_active_weapon() -> bool:
	if is_fitting_backwear():return false
	if operation_slots_enabled and operation_selected_slot==4:
		return false if is_network_puppet else request_brush_clear()
	if not active_weapon or stratagem_throw_timer>0. or brush_clear_timer>0. or carrying_cargo or is_dead or map_open or input_locked or is_diving:
		return false

	var fire_dir = facing_direction
	if current_aim_direction != Vector2.ZERO:
		fire_dir = current_aim_direction

	if is_network_puppet:return false
	# Use the same current drawn position as the game's attached flash.
	# Placement/throwable origins retain their existing separate behavior.
	last_shot_dual_hand=active_weapon.is_dual_pistol() and _shot_sequence%2==1
	var muzzle_pos:Vector2=global_position+fire_dir.normalized()*15.0
	if active_weapon.weapon_category!=WeaponData.CAT_GRENADE and is_instance_valid(visual_root) and visual_root.has_method("drawn_weapon_flash_pose"):
		var pose:Dictionary=visual_root.drawn_weapon_flash_pose(active_weapon.weapon_id,last_shot_dual_hand)
		if pose.is_empty() and visual_root.has_method("_sync_visuals"):
			visual_root._sync_visuals(0.)
			pose=visual_root.drawn_weapon_flash_pose(active_weapon.weapon_id,last_shot_dual_hand)
		if pose.has("position"):muzzle_pos=Vector2(pose.position)
	if active_weapon.weapon_category!=WeaponData.CAT_GRENADE and active_weapon.weapon_id not in ["mine","barrel","fake_wall"]:
		var cursor:Variant=remote_game_cursor if is_remote_controlled else (get_global_mouse_position() if player_index==1 and use_mouse_aim else null)
		fire_dir=game_cursor_direction(muzzle_pos,fire_dir,cursor)
	var ok:=active_weapon.fire(muzzle_pos,fire_dir)
	if ok:
		confirmed_shot_pose=.12
		_mark_avatar_fire(active_weapon)
		_shot_sequence+=1
		confirmed_shot.emit(self,active_weapon.network_shot_feedback(muzzle_pos,fire_dir,_shot_sequence,remote_input_seq))
	return ok


func _on_weapon_fired(_player: PlayerEntity) -> void:
	fire_active_weapon()


func _on_weapon_next(_player: PlayerEntity) -> void:
	next_weapon()


func _on_weapon_prev(_player: PlayerEntity) -> void:
	prev_weapon()


## Select weapon by slot number (1-9), e.g. from number keys
func select_weapon_by_slot(slot: int) -> void:
	if operation_slots_enabled:
		if slot==4:
			operation_selected_slot=4;active_weapon=null;active_weapon_index=-1
			_sync_visual_weapon_branch()
			active_weapon_changed.emit(self,null)
		elif slot in [1,2,3] and is_instance_valid(operation_slots.get(slot)):
			operation_selected_slot=slot
			select_weapon_index(weapons.find(operation_slots[slot]))
		return
	const SLOT_WEAPON_IDS: Dictionary = {
		1: "pistol",
		2: "shotgun",
		3: "uzi",
		4: "grenade",
		5: "barrel",
		6: "mine",
		7: "rocket",
		8: "railgun",
		9: "fake_wall"
	}
	if not SLOT_WEAPON_IDS.has(slot):
		return
	var target_id: String = SLOT_WEAPON_IDS[slot]
	for i in range(weapons.size()):
		if weapons[i].weapon_id == target_id:
			select_weapon_index(i)
			return


func _on_weapon_selected(_player: PlayerEntity, index: int) -> void:
	select_weapon_by_slot(index)


# ==============================================================================
# HEALTH & DEATH HANDLING
# ==============================================================================

func is_invulnerable() -> bool:
	return lobby_invulnerable or spawn_invulnerability_timer > 0.0


func grant_spawn_invulnerability(duration: float = 3.0) -> void:
	spawn_invulnerability_timer = maxf(spawn_invulnerability_timer, duration)


func take_damage(amount: float, attacker: Node = null, knockback_force: Vector2 = Vector2.ZERO, source_type: String = "") -> void:
	if is_invulnerable():
		return
	if attacker:
		last_attacker = attacker
		if attacker is PlayerEntity:
			var ap := attacker as PlayerEntity
			last_attacker_peer_id = int(ap.get("network_peer_id")) if "network_peer_id" in ap else ap.player_index
		else:
			last_attacker_peer_id = 0
	last_damage_type = source_type
	var dmg_mult := float(get_meta("damage_taken_mult")) if has_meta("damage_taken_mult") else 1.0
	var actual:=amount*dmg_mult
	if not is_dead and not is_ground_emerging() and not is_network_puppet and has_meta("operation_screen_effect"):
		var effect:Variant=get_meta("operation_screen_effect").get_ref()
		if is_instance_valid(effect):actual=effect.absorb(self,actual)
	super.take_damage(actual, attacker, knockback_force, source_type)


func _update_regen(delta: float) -> void:
	if is_network_puppet or is_dead or delta <= 0.0:
		return
	if health <= 0.0 or health >= max_health or regen_duration_seconds <= 0.0:
		return
	var prev_int := int(floor(health))
	var regen_per_sec := max_health / regen_duration_seconds
	health = minf(max_health, health + regen_per_sec * delta)
	if int(floor(health)) != prev_int or health >= max_health:
		health_changed.emit(health, max_health)


func apply_pickup(prefer_primary_inventory:bool=false)->Dictionary:
	if is_dead:
		return {"applied": false, "type": "none", "message": ""}
	if operation_slots_enabled:
		# One operation supply serves each carried finite-ammo inventory,
		# including the optional support slot and separate grenades.
		# An empty support slot stays empty; selected item is unchanged.
		var refilled:Array[Dictionary]=[]
		var items:Array[WeaponBase]=[]
		for slot in [1,2,3]:
			var item:=operation_slots.get(slot) as WeaponBase
			if is_instance_valid(item):items.append(item)
		if is_instance_valid(operation_grenade):items.append(operation_grenade)
		for item in items:
			if item.max_ammo<=0 or item.max_ammo==WeaponBase.INFINITE_AMMO or item.ammo>=item.max_ammo:continue
			var added:=item.refill_operation_supply()
			if added>0:refilled.append({"weapon_id":item.weapon_id,"added":added,"ammo":item.ammo,"max_ammo":item.max_ammo})
		if not refilled.is_empty():return {"applied":true,"type":"ammo","items":refilled,"message":"Боезапас пополнен"}
		# Do not fall through to the arcade lottery with full ammunition:
		# a fully stocked weapon is not a real reward. Preserve the existing
		# health reward when no ammunition is missing.
		if health<max_health:
			var healed:=max_health-health
			health=max_health
			health_changed.emit(health,max_health)
			return {"applied":true,"type":"health","healed":healed,"message":"Здоровье восстановлено"}
		return {"applied":false,"type":"none","message":""}
	if prefer_primary_inventory:
		# A delivered squad supply box always serves the missing primary
		# inventory first, regardless of which card is currently selected.
		# Other ordinary legacy pickups keep their original random choice.
		var order:Array[WeaponBase]=[]
		for item in weapons:
			if is_instance_valid(item) and item.weapon_category==WeaponData.CAT_PRIMARY:order.append(item)
		for item in weapons:
			if is_instance_valid(item) and not order.has(item):order.append(item)
		for item in order:
			if item.max_ammo>0 and item.max_ammo!=WeaponBase.INFINITE_AMMO and item.ammo<item.max_ammo:
				return _apply_supply_inventory(item)

	# AS2 CThing_Creature_Player.as:528-570 (RandomPickup):
	# Weighted selection among unlocked finite-ammo weapons and (if wounded) full HP heal.
	var candidates: Array[Dictionary] = []
	var total_weight: float = 0.0

	for w in weapons:
		if not is_instance_valid(w):
			continue
		if w.weapon_id == "pistol" or w.max_ammo == WeaponBase.INFINITE_AMMO or w.max_ammo <= 0:
			continue
		var ratio := clampf(float(w.ammo) / float(w.max_ammo), 0.0, 1.0)
		var weight := (1.0 - ratio) * 0.75 + 0.25
		total_weight += weight
		candidates.append({
			"type": "ammo",
			"weapon": w,
			"cumulative": total_weight
		})

	var weapon_weight_sum := total_weight
	if health < max_health:
		var missing_hp_ratio := clampf(1.0 - health / maxf(max_health, 1.0), 0.0, 1.0)
		var health_weight := missing_hp_ratio * weapon_weight_sum if weapon_weight_sum > 0.0 else 1.0
		if health_weight > 0.0:
			total_weight += health_weight
			candidates.append({
				"type": "health",
				"cumulative": total_weight
			})

	if candidates.is_empty() or total_weight <= 0.0:
		return {"applied": false, "type": "none", "message": ""}

	var roll := randf() * total_weight
	var chosen: Dictionary = candidates[candidates.size() - 1]
	for cand in candidates:
		if roll < float(cand["cumulative"]):
			chosen = cand
			break

	if chosen["type"] == "health":
		var healed := max_health - health
		health = max_health
		health_changed.emit(health, max_health)
		return {
			"applied": true,
			"type": "health",
			"healed": healed,
			"message": "Health Full"
		}

	return _apply_supply_inventory(chosen["weapon"])

# Finite optional field supplies restore stored game resources, not full
# health or a free refill of every carried item. Actual stock is checked.
func _field_supply_items()->Array[WeaponBase]:
	var result:Array[WeaponBase]=[]
	var inventory:Array[WeaponBase]=[]
	if operation_slots_enabled:
		for slot in [1,2,3]:
			var item:=operation_slots.get(slot) as WeaponBase
			if is_instance_valid(item):inventory.append(item)
	else:
		for item in weapons:
			if is_instance_valid(item):inventory.append(item)
	for item in inventory:
		if not is_instance_valid(item) or item.max_ammo<=0 or item.max_ammo==WeaponBase.INFINITE_AMMO:continue
		if item.ammo>=item.max_ammo:continue
		if item.uses_magazines() and item.mag_count>=0 and item.magazines_left>=maxi(0,item.mag_count-1):continue
		result.append(item)
	return result

func field_supply_available()->bool:
	if is_dead:return false
	return medkits<MAX_MEDKITS or not _field_supply_items().is_empty() or (is_instance_valid(operation_grenade) and operation_grenade.max_ammo>0 and operation_grenade.ammo<operation_grenade.max_ammo)

func apply_field_supply()->Dictionary:
	if not field_supply_available():return {"applied":false,"type":"field_cache"}
	var recovered:=0
	var items:=_field_supply_items()
	# Only the most depleted available inventory gets a modest reserve top-up.
	items.sort_custom(func(a,b):return float(a.ammo)/float(a.max_ammo)<float(b.ammo)/float(b.max_ammo))
	if not items.is_empty():
		var item:=items[0]
		var before:=item.ammo
		item.add_ammo(maxi(1,ceili(float(item.max_ammo)*.25)))
		recovered=maxi(0,item.ammo-before)
	var grenade_added:=0
	if is_instance_valid(operation_grenade) and operation_grenade.max_ammo>0 and operation_grenade.ammo<operation_grenade.max_ammo:
		var before:=operation_grenade.ammo
		operation_grenade.add_ammo(1)
		grenade_added=maxi(0,operation_grenade.ammo-before)
	var before_med:=medkits
	refill_medkits(1)
	return {"applied":recovered>0 or grenade_added>0 or medkits>before_med,"type":"field_cache","reserve":recovered,"grenades":grenade_added,"medkits":medkits-before_med,"message":"Полевые припасы"}

func _apply_supply_inventory(item:WeaponBase)->Dictionary:
	# Use the existing inventory-supply API rather than overwriting just a
	# displayed aggregate; both the actual stored reserve and HUD agree.
	var before:=item.ammo
	var missing:=maxi(0,item.max_ammo-before)
	if missing>0:item.add_ammo(missing)
	return {"applied":true,"type":"ammo","weapon_id":item.weapon_id,"weapon_name":item.weapon_name,"added":maxi(0,item.ammo-before),"ammo":item.ammo,"max_ammo":item.max_ammo,"message":"Ammo: %s"%item.weapon_name}



# The previous life's posture must not survive either a local reset or an
# authoritative network resurrection. Inventory and arrival flow stay intact.
func _reset_respawn_pose()->void:
	_finish_jeep_eject()
	_clear_avatar_perks()
	for meta in ["ally_aid_active","ally_aid_direction","ally_aid_progress"]:
		if has_meta(meta):remove_meta(meta)
	is_crouching=false;is_sprinting=false;is_diving=false
	dive_timer=0.;dive_direction=Vector2.ZERO;walk_anim_timer=0.
	airlift_land_timer=0.;confirmed_shot_pose=0.
	brush_clear_timer=0.;_brush_swing_played=false;_brush_pending_gate=-1;akimbo_momentum_left=0.
	limb_mask=0;limb_health.clear()
	operation_grenade_selected=false;operation_selection_pending=false;operation_confirm_click_latch=false;cancel_game_throw_charge()
	if is_instance_valid(visual_root) and visual_root.has_method("reset_life_pose"):
		visual_root.reset_life_pose()
	posture_changed.emit(false,false)


func reset_state(spawn_pos: Vector2) -> void:
	_kill_hit_flash_tween()
	if _death_visual_tween and _death_visual_tween.is_valid():_death_visual_tween.kill()
	is_dead = false
	active_statuses.clear()
	stun_timer = 0.0
	is_healing = false
	heal_timer = 0.0
	fever_timer = 0.0
	spawn_invulnerability_timer = 0.0
	stratagem_throw_timer = 0.0
	stamina = max_stamina
	stamina_regen_delay_timer = 0.0
	_reset_respawn_pose()
	health = max_health
	last_attacker = null
	last_damage_type = ""
	last_attacker_peer_id = 0
	velocity = Vector2.ZERO
	move_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	global_position = spawn_pos
	if collision_shape:
		collision_shape.set_deferred("disabled", false)
	if visual_root:
		visual_root.visible = true
		visual_root.modulate = Color.WHITE
		visual_root.position = Vector2.ZERO
	_refresh_overhead_presentation()
	health_changed.emit(health, max_health)


func die() -> void:
	if is_dead:
		return
	_finish_jeep_eject()
	_kill_hit_flash_tween()
	if _death_visual_tween and _death_visual_tween.is_valid():_death_visual_tween.kill()
	is_dead = true
	_clear_avatar_perks()
	if has_meta("operation_backwear_animate"):set_meta("operation_backwear_animate",false)
	active_statuses.clear()
	stun_timer = 0.0
	health = 0.0
	velocity = Vector2.ZERO
	move_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO

	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	if has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		# AS2 CThing_Creature_Player.as:150 + CThing_Creature.as:353,366:
		# Death plays Creature.Player.Scream.1.wav (base vol 0.7) and hit floor plays Creature.HitFloor.wav (1.0)
		sm.play_sound(sm.SOUND_PLAYER_SCREAM_1, 1.0)
		sm.play_sound(sm.SOUND_CREATURE_HIT_FLOOR, 1.0)

	died.emit(self)
	_spawn_blood_pool()

	# In Boxhead, downed player corpse becomes transparent/semi-transparent and stays on the floor
	if visual_root:
		var tree = get_tree() if is_inside_tree() else null
		if tree:
			_death_visual_tween=tree.create_tween()
			if _death_visual_tween:_death_visual_tween.tween_property(visual_root,"modulate:a",.35,.5)
		else:
			visual_root.modulate.a = 0.35


func resurrect(revive_hp: float = 100.0, spawn_pos: Vector2 = Vector2.ZERO) -> void:
	_kill_hit_flash_tween()
	if _death_visual_tween and _death_visual_tween.is_valid():_death_visual_tween.kill()
	_prediction_history.clear();_prediction_error=Vector2.ZERO;_predicted_feedback.clear()
	active_statuses.clear();stun_timer=0.0;is_healing=false;heal_timer=0.0;fever_timer=0.0;is_diving=false;dive_timer=0.0;stratagem_throw_timer=0.
	is_dead=false
	_reset_respawn_pose()
	max_health = maxf(max_health, 100.0)
	health = clampf(revive_hp, 1.0, max_health)
	velocity = Vector2.ZERO
	move_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	if spawn_pos != Vector2.ZERO:
		global_position = spawn_pos
		reset_physics_interpolation()
	if collision_shape:
		collision_shape.set_deferred("disabled", false)
	if visual_root:
		visual_root.visible = true
		visual_root.modulate = Color.WHITE
		visual_root.position = Vector2.ZERO
	_refresh_overhead_presentation()
	health_changed.emit(health, max_health)


func set_remote_input(move_v:Vector2,aim_v:Vector2,fire_pressed:bool,seq:int=0,run:bool=false,radio:bool=false,holding:bool=false,alt:bool=false,cursor:Variant=null)->void:
	if seq>0 and seq<remote_input_seq:return
	remote_move_vec=move_v.limit_length(1.) if move_v.is_finite() and not radio else Vector2.ZERO
	remote_aim_vec=aim_v.normalized() if aim_v.is_finite() else Vector2.ZERO
	remote_game_cursor=cursor if cursor is Vector2 and cursor.is_finite() and global_position.distance_squared_to(cursor)<5000.*5000. else null
	remote_fire=fire_pressed and not radio and not holding
	remote_fire_alt=alt and not radio and not holding
	remote_run=run and not radio
	stratagem_input_active=radio
	stratagem_holding=holding
	remote_input_seq=seq
	_remote_input_age=0.

# Seat ownership comes from the host snapshot, not from local keyboard
# state. Suspend on-foot prediction while the local camera follows the hull.
func set_network_mech(vehicle:CharacterBody2D)->void:
	if not is_network_puppet:return
	var mounted:=is_instance_valid(vehicle)
	var had_claim:=_network_vehicle_claim
	if not mounted and not had_claim:
		network_mech=null
		return
	var changed:=not mounted or not had_claim or vehicle!=network_mech
	if mounted and not had_claim:
		_network_vehicle_previous_lock=input_locked
		_network_vehicle_previous_visibility=visible
	network_mech=vehicle if mounted else null
	_network_vehicle_claim=mounted
	if mounted:
		input_locked=true;visible=false
	elif not airlift_active:
		input_locked=_network_vehicle_previous_lock
		visible=_network_vehicle_previous_visibility
	var shape:=get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape and changed and not airlift_active:shape.set_deferred("disabled",mounted or is_dead)
	if changed:
		_prediction_move=Vector2.ZERO;_prediction_seq=0;_prediction_history.clear();_prediction_error=Vector2.ZERO
		_predicted_feedback.clear();_visual_trigger_down=false;move_velocity=Vector2.ZERO;velocity=Vector2.ZERO
		is_sprinting=false
		if not airlift_active:global_position=vehicle.global_position if mounted else _puppet_target_pos
		reset_physics_interpolation()


func set_prediction_input(move_v:Vector2,aim_v:Vector2,seq:int,run:bool=false)->void:
	_prediction_move=move_v.limit_length(1.) if move_v.is_finite() else Vector2.ZERO
	_prediction_aim=aim_v if aim_v.is_finite() else Vector2.ZERO
	_prediction_seq=seq
	if _prediction_aim.length_squared()>.001:
		current_aim_direction=_prediction_aim.normalized()
		facing_direction=current_aim_direction
	is_sprinting=_can_sprint(_prediction_move,run)

# Immediate cosmetic response. No local shot, ammo consumption or damage;
# the host's confirmed shot later consumes the matching visual receipt.
func predict_shot_feedback(root:Node,firing:bool,seq:int,include_tracer:bool=true)->void:
	var just_pressed:=firing and not _visual_trigger_down
	_visual_trigger_down=firing
	if not firing or not active_weapon or _visual_fire_cooldown>0. or is_dead or is_stunned() or is_healing or is_aiding_ally() or is_diving or carrying_cargo or brush_clear_timer>0. or active_weapon.is_reloading or active_weapon.is_empty():return
	if not just_pressed and not active_weapon.is_auto:return
	last_shot_dual_hand=active_weapon.is_dual_pistol() and _predicted_dual_count%2==1
	if active_weapon.is_dual_pistol():_predicted_dual_count+=1
	var pos:=global_position+current_aim_direction.normalized()*15.
	var fire_dir:=current_aim_direction
	if active_weapon.weapon_category!=WeaponData.CAT_GRENADE and is_instance_valid(visual_root) and visual_root.has_method("drawn_weapon_flash_pose"):
		var pose:Dictionary=visual_root.drawn_weapon_flash_pose(active_weapon.weapon_id,last_shot_dual_hand)
		if pose.has("position"):pos=Vector2(pose.position)
		if use_mouse_aim:fire_dir=game_cursor_direction(pos,fire_dir,get_global_mouse_position())
	var event:=active_weapon.network_shot_feedback(pos,fire_dir,0,seq)
	event["slot"]=player_index;event["actor_pos"]=global_position
	_visual_fire_cooldown=AVATAR_PERKS.cooldown(active_weapon,self)
	_mark_avatar_fire(active_weapon)
	_predicted_feedback.append({"seq":seq,"id":active_weapon.weapon_id,"time":Time.get_ticks_msec()})
	while _predicted_feedback.size()>16:_predicted_feedback.pop_front()
	WeaponBase.replay_network_feedback(root,self,self,event,include_tracer)

func consumes_predicted_feedback(payload:Dictionary)->bool:
	var now:=Time.get_ticks_msec()
	for i in range(_predicted_feedback.size()-1,-1,-1):
		if now-int(_predicted_feedback[i]["time"])>1800:_predicted_feedback.remove_at(i)
	var ack:=int(payload.get("input_seq",0))
	for i in _predicted_feedback.size():
		var rec:Dictionary=_predicted_feedback[i]
		if str(rec["id"])==str(payload.get("id","")) and ack>=int(rec["seq"]) and ack-int(rec["seq"])<=7:
			_predicted_feedback.remove_at(i);return true
	return false

func _predict_local_motion(delta:float)->void:
	# Presentation/body movement only; no damage, projectiles, inventory,
	# cooldown, pickups or mission state are executed on a client.
	if _prediction_error.length_squared()>.001:
		var correction:=_prediction_error.limit_length(maxf(.5,180.*delta))
		var before:=global_position
		move_and_collide(correction)
		var actual:=global_position-before
		_prediction_error-=actual
		if actual.length_squared()<.0001:_prediction_error=Vector2.ZERO
		for k in _prediction_history.keys():_prediction_history[k]=Vector2(_prediction_history[k])+actual
	if _prediction_aim.length_squared()>.001:
		current_aim_direction=_prediction_aim.normalized();facing_direction=current_aim_direction
	_handle_movement(delta)
	_prediction_history[_prediction_seq]=global_position
	while _prediction_history.size()>120:_prediction_history.erase(_prediction_history.keys()[0])

func _reconcile_prediction(pos:Vector2,ack:int,vel:Vector2)->void:
	if not pos.is_finite() or not vel.is_finite():
		return
	if not _has_puppet_target or ack<=0:
		if not _has_puppet_target or global_position.distance_squared_to(pos)>4096.:
			global_position=pos;reset_physics_interpolation();move_velocity=vel
		_has_puppet_target=true
		return
	if ack<=_last_ack:return
	_last_ack=ack
	if _prediction_history.has(ack):
		var error:=pos-Vector2(_prediction_history[ack])
		var err_len:=error.length()
		if err_len>128.:
			global_position=pos;reset_physics_interpolation();move_velocity=vel;_prediction_history.clear();_prediction_error=Vector2.ZERO
		elif err_len<4.:
			_prediction_error=Vector2.ZERO
		else:
			_prediction_error=error if err_len<=115. else error.normalized()*115.
	elif global_position.distance_squared_to(pos)>16384.:
		global_position=pos;reset_physics_interpolation();move_velocity=vel;_prediction_history.clear();_prediction_error=Vector2.ZERO
	for k in _prediction_history.keys():
		if int(k)<=ack:_prediction_history.erase(k)


# The lobby's personal portal changes the presentation space in one
# authoritative step, without respawning an actor, inventory or loadout.
func accept_lobby_portal_position(pos:Vector2)->void:
	if not pos.is_finite():return
	global_position=pos
	velocity=Vector2.ZERO;move_velocity=Vector2.ZERO
	_prediction_move=Vector2.ZERO;_prediction_seq=0
	_prediction_history.clear();_prediction_error=Vector2.ZERO
	_puppet_target_pos=pos;_has_puppet_target=true
	remote_move_vec=Vector2.ZERO;remote_fire=false;remote_fire_alt=false
	reset_physics_interpolation()

func apply_network_state(
	pos: Vector2,
	vel: Vector2,
	facing_ang: float,
	hp: float,
	m_hp: float,
	dead: bool,
	wep_id: String,
	wep_ammo: int,
	wep_max_ammo: int,
	snap: bool = false,
	weapon_state:Dictionary={}
) -> void:
	if not is_inside_tree():
		return
	if not pos.is_finite():
		pos = global_position
	if not vel.is_finite():
		vel = Vector2.ZERO
	if not is_finite(facing_ang):
		facing_ang = facing_direction.angle()
	if not is_finite(m_hp):
		m_hp = maxf(max_health, 1.0)
	if not is_finite(hp):
		hp = health
	_puppet_target_pos=pos
	if airlift_active or jeep_eject_active:
		_has_puppet_target=true
	elif is_instance_valid(network_mech):
		# The hull's interpolated transform owns the seated actor.
		_last_ack=maxi(_last_ack,int(weapon_state.get("ack",0)))
		_has_puppet_target=true
	elif is_local_network_player and not dead and not snap:
		_reconcile_prediction(pos,int(weapon_state.get("ack",0)),vel)
	else:
		if snap or not _has_puppet_target:
			global_position=pos
			_has_puppet_target=true
		velocity=vel
		facing_direction=Vector2.from_angle(facing_ang)
		current_aim_direction=facing_direction
	akimbo_momentum_left=clampf(float(weapon_state.get("akimbo_momentum",0.)),0.,2.)
	avatar_dash_left=clampf(float(weapon_state.get("avatar_dash",0.)),0.,1.5)
	if weapon_state.has("stamina"):
		stamina=float(weapon_state.stamina)
		# A held run input cannot override the host's recovery state at low stamina.
		if is_local_network_player and (stamina<=0. or (stamina<max_stamina*STAMINA_SPRINT_START_FRACTION and not bool(weapon_state.get("run",is_sprinting)))):
			is_sprinting=false
	if weapon_state.has("medkits") and medkits!=int(weapon_state.medkits):
		medkits=int(weapon_state.medkits);medkits_changed.emit(medkits,MAX_MEDKITS)
	if weapon_state.get("trophies") is PackedInt32Array and weapon_state.trophies.size()==3:
		for i in 3:carried_trophies[TrophyPickup.TROPHY_TYPES[i]]=maxi(0,weapon_state.trophies[i])

	var hp_changed := (not is_equal_approx(health, hp)) or (not is_equal_approx(max_health, m_hp))
	max_health = maxf(m_hp, 1.0)
	health = clampf(hp, 0.0, max_health)
	if hp_changed:
		health_changed.emit(health, max_health)

	if dead and not is_dead:
		_apply_network_death_visual()
	elif not dead and is_dead:
		resurrect(health, pos)

	if not wep_id.is_empty():
		var wep_changed:=active_weapon==null or active_weapon.weapon_id!=wep_id
		if wep_changed:
			# Select the matching puppet inventory instance; never rename the
			# old active weapon and accidentally overwrite its own ammo.
			var item:WeaponBase=null
			for candidate in weapons:
				if candidate.weapon_id==wep_id:item=candidate;break
			if item==null:
				item=WeaponData.create_weapon_instance(wep_id) if WeaponData.has_weapon(wep_id) and WeaponData.resolve_id(wep_id)==wep_id else WeaponBase.new()
				if item==null:item=WeaponBase.new()
				item.weapon_id=wep_id
				if item.weapon_name=="Weapon":item.weapon_name=wep_id.capitalize()
				weapons.append(item)
				add_child(item)
			active_weapon=item
			active_weapon_index=weapons.find(active_weapon)
		active_weapon.set_physics_process(false)
		var ammo_changed_now:=active_weapon.ammo!=wep_ammo or active_weapon.max_ammo!=wep_max_ammo
		active_weapon.ammo=wep_ammo
		active_weapon.max_ammo=wep_max_ammo
		var mags_changed:=false
		if weapon_state.has("mag"):
			var mag:int=int(weapon_state.get("mag",active_weapon.mag_ammo))
			var size:int=int(weapon_state.get("size",active_weapon.mag_size))
			var spare:int=int(weapon_state.get("spare",active_weapon.magazines_left))
			mags_changed=active_weapon.mag_ammo!=mag or active_weapon.mag_size!=size or active_weapon.magazines_left!=spare
			active_weapon.mag_ammo=mag
			active_weapon.mag_size=size
			active_weapon.magazines_left=spare
			active_weapon.is_reloading=bool(weapon_state.get("reload",false))
			active_weapon.reload_timer=float(weapon_state.get("rt",0.0))
		if wep_changed:
			_sync_visual_weapon_branch()
			active_weapon_changed.emit(self,active_weapon)
		if ammo_changed_now:active_weapon.ammo_changed.emit(active_weapon.ammo,active_weapon.max_ammo)
		if mags_changed:active_weapon.mag_changed.emit(active_weapon.mag_ammo,active_weapon.mag_size,active_weapon.magazines_left)


func _apply_network_death_visual() -> void:
	_finish_jeep_eject()
	_kill_hit_flash_tween()
	if _death_visual_tween and _death_visual_tween.is_valid():_death_visual_tween.kill()
	is_dead = true
	_clear_avatar_perks()
	active_statuses.clear()
	stun_timer = 0.0
	is_healing = false
	heal_timer = 0.0
	is_diving = false
	dive_timer = 0.0
	is_sprinting = false
	is_crouching = false
	brush_clear_timer = 0.0
	akimbo_momentum_left=0.
	_brush_pending_gate = -1
	stratagem_throw_timer = 0.0
	remote_fire = false
	remote_fire_alt = false
	health = 0.0
	velocity = Vector2.ZERO
	move_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	_spawn_blood_pool()
	if visual_root:
		var tree = get_tree() if is_inside_tree() else null
		if tree:
			_death_visual_tween=tree.create_tween()
			if _death_visual_tween:_death_visual_tween.tween_property(visual_root,"modulate:a",.35,.5)
		else:
			visual_root.modulate.a = 0.35


# ==============================================================================
# 2.5D BOXHEAD VISUAL APPEARANCE & PROJECTION
# ==============================================================================

func get_resolved_skin_id() -> String:
	if not skin_id.is_empty() and skin_id in ["boxhead", "gijoe", "swat", "bond", "bambo", "chief", "gordon", "mando", "deadpool", "rambo", "robocop", "kratos", "leon", "boykisser"]:
		return skin_id
	return str(DEFAULT_SLOT_SKINS.get(player_index, "gijoe"))


func get_slot_color() -> Color:
	return PLAYER_COLORS.get(player_index, Color(0.95, 0.22, 0.22, 1.0))


func _resolve_default_player_profile() -> void:
	if player_index == 1 and not is_network_puppet and not is_remote_controlled:
		var resolved := ""
		if has_node("/root/Settings"):
			var settings := get_node("/root/Settings")
			if settings.has_method("get_player_name"):
				resolved = str(settings.call("get_player_name"))
			elif "player_name" in settings:
				resolved = str(settings.get("player_name"))
		if resolved.strip_edges().is_empty() and has_node("/root/SaveData"):
			var sd := get_node("/root/SaveData")
			if "username" in sd:
				resolved = str(sd.username)
		var clean := resolved.strip_edges()
		if clean.length() > MAX_NAME_LENGTH:
			clean = clean.substr(0, MAX_NAME_LENGTH)
		player_name = "Player" if clean.is_empty() else clean
		_name_explicitly_set = false
	elif player_index > 1:
		player_name = "Player %d" % player_index
		_name_explicitly_set = false


func _update_name_label() -> void:
	var lbl := name_label if name_label else get_node_or_null("NameLabel") as Label
	if lbl:
		lbl.text = player_name
		lbl.rotation = 0.0
	var ind := color_indicator if color_indicator else get_node_or_null("ColorIndicator") as ColorRect
	if ind:
		ind.color = get_slot_color()
	_refresh_overhead_presentation()


# Viewer-side identity follows the existing roster slot, not input,
# collision, authority, life state or transmitted player profile.
func is_local_view_avatar()->bool:
	var network:=get_node_or_null("/root/NetworkManager") if is_inside_tree() else null
	var local_slot:int=network.get_local_player_index() if is_instance_valid(network) and network.is_network_active() else 1
	return player_index==local_slot


func _refresh_overhead_presentation()->void:
	var show_remote:=not is_local_view_avatar() and not airlift_active and not jeep_eject_active
	var lbl:=name_label if is_instance_valid(name_label) else get_node_or_null("NameLabel") as Label
	var stripe:=color_indicator if is_instance_valid(color_indicator) else get_node_or_null("ColorIndicator") as ColorRect
	if is_instance_valid(lbl):lbl.visible=show_remote
	if is_instance_valid(stripe):stripe.visible=show_remote


func _setup_player_appearance() -> void:
	if player_index == 1:
		tex_front = BOB_FRONT
		tex_side = BOB_SIDE
		tex_back = BOB_BACK
		tex_top = BOB_TOP
	else:
		tex_front = BON_FRONT
		tex_side = BON_SIDE
		tex_back = BON_BACK
		tex_top = BON_TOP

	if visual_root and visual_root.has_method("_apply_skin"):
		visual_root.call("_apply_skin")

	if not body_sprite:
		body_sprite = get_node_or_null("VisualRoot/BodySprite")
	if not head_sprite:
		head_sprite = get_node_or_null("VisualRoot/HeadSprite")
	if not main_sprite:
		main_sprite = get_node_or_null("VisualRoot/Sprite2D")
	if not top_sprite:
		top_sprite = get_node_or_null("VisualRoot/TopContainer/TopSprite")

	if top_sprite:
		top_sprite.texture = tex_top

	_update_facing_visual()


func _update_facing_visual() -> void:
	if not visual_root:
		visual_root = get_node_or_null("VisualRoot")
	if not body_sprite:
		body_sprite = get_node_or_null("VisualRoot/BodySprite")
	if not head_sprite:
		head_sprite = get_node_or_null("VisualRoot/HeadSprite")
	if not main_sprite:
		main_sprite = get_node_or_null("VisualRoot/Sprite2D")
	if not top_sprite:
		top_sprite = get_node_or_null("VisualRoot/TopContainer/TopSprite")

	if visual_root:
		visual_root.rotation = 0.0

	var angle = facing_direction.angle()
	var deg = rad_to_deg(angle)

	# 4-quadrant projection switching with authentic stacked Boxhead head and body
	var cur_body_tex: Texture2D = tex_front
	var cur_head_tex: Texture2D = HEAD_FRONT
	var flip: bool = false
	var sub_rot: float = 0.0
	var scale_x: float = 0.5

	if deg >= 45.0 and deg < 135.0:
		# South / Down -> Front view
		cur_body_tex = tex_front
		cur_head_tex = HEAD_FRONT
		flip = false
		var rel = deg - 90.0
		sub_rot = deg_to_rad(rel * 0.15)
		scale_x = 0.5 * (1.0 - absf(rel) / 90.0 * 0.08)
	elif deg >= -135.0 and deg < -45.0:
		# North / Up -> Back view
		cur_body_tex = tex_back
		cur_head_tex = HEAD_BACK
		flip = false
		var rel = deg - (-90.0)
		sub_rot = deg_to_rad(rel * 0.15)
		scale_x = 0.5 * (1.0 - absf(rel) / 90.0 * 0.08)
	elif deg >= -45.0 and deg < 45.0:
		# East / Right -> Side view
		cur_body_tex = tex_side
		cur_head_tex = HEAD_SIDE
		flip = false
		var rel = deg
		sub_rot = deg_to_rad(rel * 0.15)
		scale_x = 0.5 * (1.0 - absf(rel) / 90.0 * 0.08)
	else:
		# West / Left -> Side view flipped
		cur_body_tex = tex_side
		cur_head_tex = HEAD_SIDE
		flip = true
		var rel = wrapf(deg - 180.0, -180.0, 180.0)
		sub_rot = deg_to_rad(rel * 0.15)
		scale_x = 0.5 * (1.0 - absf(rel) / 90.0 * 0.08)

	if body_sprite:
		body_sprite.texture = cur_body_tex
		body_sprite.flip_h = flip
		body_sprite.rotation = sub_rot
		body_sprite.scale.x = scale_x

	if head_sprite:
		head_sprite.texture = cur_head_tex
		head_sprite.flip_h = flip
		head_sprite.rotation = sub_rot
		head_sprite.scale.x = scale_x

	if main_sprite:
		main_sprite.texture = cur_body_tex
		main_sprite.flip_h = flip
		main_sprite.rotation = sub_rot
		main_sprite.scale.x = scale_x

	if top_sprite:
		top_sprite.texture = tex_top
		top_sprite.rotation = angle - PI * 0.5


func add_carried_trophy(trophy_type: String, count: int = 1) -> void:
	if count <= 0:
		return
	carried_trophies[trophy_type] = int(carried_trophies.get(trophy_type, 0)) + count


func get_carried_trophies() -> Dictionary:
	return carried_trophies.duplicate()


func has_carried_trophies() -> bool:
	for k in carried_trophies.keys():
		if int(carried_trophies[k]) > 0:
			return true
	return false


func take_all_carried_trophies() -> Dictionary:
	var taken := carried_trophies.duplicate()
	carried_trophies = {"dogtag": 0, "intel": 0, "blackbox": 0}
	return taken
