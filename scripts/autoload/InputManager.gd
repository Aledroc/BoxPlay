extends Node

# Signal when actions are updated
signal input_remapped
const CONTROL_PROFILE=preload("res://scripts/util/ControlProfile.gd")

# Action name constants
const ACTION_P1_UP := "p1_move_up"
const ACTION_P1_DOWN := "p1_move_down"
const ACTION_P1_LEFT := "p1_move_left"
const ACTION_P1_RIGHT := "p1_move_right"
const ACTION_P1_FIRE := "p1_fire"
## The second trigger of the furry mech: the right mouse button.
const ACTION_P1_FIRE_ALT := "p1_fire_alt"
const ACTION_P1_NEXT_WEAPON := "p1_next_weapon"
const ACTION_P1_PREV_WEAPON := "p1_prev_weapon"
const ACTION_P1_RELOAD := "p1_reload"
const ACTION_P1_CROUCH := "p1_crouch"
const ACTION_P1_DIVE := "p1_dive"
const ACTION_P1_SPRINT := "p1_sprint"
const ACTION_P1_MEDKIT := "p1_medkit"
const ACTION_P1_CLEAR_BRUSH := "p1_clear_brush"

const ACTION_P2_UP := "p2_move_up"
const ACTION_P2_DOWN := "p2_move_down"
const ACTION_P2_LEFT := "p2_move_left"
const ACTION_P2_RIGHT := "p2_move_right"
const ACTION_P2_FIRE := "p2_fire"
const ACTION_P2_NEXT_WEAPON := "p2_next_weapon"
const ACTION_P2_PREV_WEAPON := "p2_prev_weapon"
const ACTION_P2_CLEAR_BRUSH := "p2_clear_brush"

const ACTION_PAUSE := "game_pause"
const ACTION_JEEP_RADIO := "jeep_radio_toggle"
const ACTION_JEEP_NEXT := "jeep_radio_next"
const ACTION_JEEP_LIGHTS := "jeep_headlights"
const ACTION_SELECT_PREFIX := "weapon_select_"

# Mouse state tracking
var is_mouse_down: bool = false
var mouse_position: Vector2 = Vector2.ZERO

## The bindings that are live right now.
var _bound_keys: Dictionary = {}
var _bound_mouse: Dictionary = {}


const MENU_POINTER := preload("res://assets/ui/cursors/field_pointer.svg")
const AIM_POINTER := preload("res://assets/ui/cursors/field_reticle.png")
var _aim_cursor := false

func _wants_aim_cursor(scene: Node) -> bool:
	if get_tree().paused or not scene is WorldScene:
		return false
	var world := scene as WorldScene
	if is_instance_valid(world.hud):
		if world.hud.is_paused or world.hud.game_over_overlay.visible:
			return false
	var player := world._get_local_player()
	return is_instance_valid(player) and not (player.is_dead or player.map_open or player.input_locked or player.airlift_active)

func _refresh_cursor() -> void:
	var aim := _wants_aim_cursor(get_tree().current_scene)
	if aim == _aim_cursor:
		return
	_aim_cursor = aim
	Input.set_custom_mouse_cursor(AIM_POINTER if aim else MENU_POINTER, Input.CURSOR_ARROW,
		Vector2(16, 16) if aim else Vector2(2, 2))

func _ready() -> void:
	Input.set_custom_mouse_cursor(MENU_POINTER, Input.CURSOR_POINTING_HAND, Vector2(2, 2))
	get_tree().process_frame.connect(_refresh_cursor)
	register_input_actions()
	if has_node("/root/SaveData"):
		var save_data = get_node("/root/SaveData")
		save_data.settings_changed.connect(register_input_actions)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			is_mouse_down = mouse_event.pressed
	elif event is InputEventMouseMotion:
		var motion_event := event as InputEventMouseMotion
		mouse_position = motion_event.position


func register_input_actions() -> void:
	# P1 Key Bindings (WASD default)
	var p1_up: Key = KEY_W
	var p1_down: Key = KEY_S
	var p1_left: Key = KEY_A
	var p1_right: Key = KEY_D
	var p1_fire: Key = KEY_SPACE
	var p1_next:Key=KEY_NONE
	var p1_prev:Key=KEY_NONE

	# P2 Key Bindings (Arrow keys default)
	var p2_up: Key = KEY_UP
	var p2_down: Key = KEY_DOWN
	var p2_left: Key = KEY_LEFT
	var p2_right: Key = KEY_RIGHT
	var p2_fire: Key = KEY_SLASH
	var p2_next: Key = KEY_PERIOD
	var p2_prev: Key = KEY_COMMA

	# Load from SaveData if available (fallback to AS2 defaults if unset/0)
	if has_node("/root/SaveData"):
		var save_data = get_node("/root/SaveData")
		if save_data.p1_key_move_up != 0: p1_up = save_data.p1_key_move_up as Key
		if save_data.p1_key_move_down != 0: p1_down = save_data.p1_key_move_down as Key
		if save_data.p1_key_move_left != 0: p1_left = save_data.p1_key_move_left as Key
		if save_data.p1_key_move_right != 0: p1_right = save_data.p1_key_move_right as Key
		if save_data.p1_key_shoot != 0: p1_fire = save_data.p1_key_shoot as Key
		if save_data.p1_key_next_weapon not in [0,KEY_Q,KEY_E]:p1_next=save_data.p1_key_next_weapon as Key
		if save_data.p1_key_prev_weapon not in [0,KEY_Q,KEY_E]:p1_prev=save_data.p1_key_prev_weapon as Key

		if save_data.p2_key_move_up != 0: p2_up = save_data.p2_key_move_up as Key
		if save_data.p2_key_move_down != 0: p2_down = save_data.p2_key_move_down as Key
		if save_data.p2_key_move_left != 0: p2_left = save_data.p2_key_move_left as Key
		if save_data.p2_key_move_right != 0: p2_right = save_data.p2_key_move_right as Key
		if save_data.p2_key_shoot != 0: p2_fire = save_data.p2_key_shoot as Key
		if save_data.p2_key_next_weapon not in [0,KEY_Q,KEY_E]:p2_next=save_data.p2_key_next_weapon as Key
		if save_data.p2_key_prev_weapon not in [0,KEY_Q,KEY_E]:p2_prev=save_data.p2_key_prev_weapon as Key

	# Weapon selection shortcuts 0-9
	var weapon_keys: Array[Key] = [
		KEY_0, KEY_1, KEY_2, KEY_3, KEY_4,
		KEY_5, KEY_6, KEY_7, KEY_8, KEY_9
	]

	## The bindings that are live right now. As long as nothing changes, the
	## actions must not be re-created: re-creating an action releases every key
	## that is held at that moment, and the player stops in the middle of a
	## walk. The game saves the progress on every killed monster and every
	## save re-registers the actions.
	var wanted_keys := {
		ACTION_P1_UP: [p1_up],
		ACTION_P1_DOWN: [p1_down],
		ACTION_P1_LEFT: [p1_left],
		ACTION_P1_RIGHT: [p1_right],
		ACTION_P1_FIRE: [p1_fire],
		ACTION_P1_NEXT_WEAPON: [p1_next],
		ACTION_P1_PREV_WEAPON: [p1_prev],
		ACTION_P1_RELOAD: [KEY_R],
		ACTION_P1_CROUCH: [KEY_C],
		ACTION_P1_DIVE: [KEY_SPACE],
		ACTION_P1_SPRINT: [KEY_SHIFT],
		ACTION_P1_MEDKIT: [KEY_F],
		ACTION_P1_CLEAR_BRUSH: [KEY_V],
		ACTION_P2_UP: [p2_up],
		ACTION_P2_DOWN: [p2_down],
		ACTION_P2_LEFT: [p2_left],
		ACTION_P2_RIGHT: [p2_right],
		ACTION_P2_FIRE: [p2_fire],
		ACTION_P2_NEXT_WEAPON: [p2_next],
		ACTION_P2_PREV_WEAPON: [p2_prev],
		ACTION_P2_CLEAR_BRUSH: [KEY_K],
		ACTION_PAUSE: [KEY_P, KEY_ESCAPE],
	}
	for i in range(10):
		wanted_keys[ACTION_SELECT_PREFIX + str(i)] = [weapon_keys[i]]
	var wanted_mouse := {
		ACTION_P1_FIRE: [MOUSE_BUTTON_LEFT],
		ACTION_P1_FIRE_ALT: [MOUSE_BUTTON_RIGHT],
	}
	var profile:=get_node_or_null("/root/SaveData")
	var existing:Dictionary=CONTROL_PROFILE.sanitize(profile.control_overrides) if is_instance_valid(profile) else {}
	_add_vehicle_defaults(wanted_keys,existing)
	_apply_personal_overrides(wanted_keys,existing)

	if _bound_keys == wanted_keys and _bound_mouse == wanted_mouse:
		return

	# The keys that are held right now must survive the re-binding.
	var held: Dictionary = {}
	for action_name: String in wanted_keys.keys():
		if not InputMap.has_action(action_name):
			continue
		var strength := Input.get_action_strength(action_name)
		if strength > 0.0:
			held[action_name] = strength

	var old_keys := _bound_keys
	_bound_keys = wanted_keys
	_bound_mouse = wanted_mouse

	# Register the exact final map (including personal aliases), once. The
	# prior gameplay consumers continue to query the same named actions.
	for action_name:String in held.keys():
		if old_keys.get(action_name)!=wanted_keys.get(action_name):Input.action_release(action_name)
	for action_name:String in wanted_keys:
		_bind_keys(action_name,wanted_keys[action_name],wanted_mouse.get(action_name,[]))
	for action_name:String in wanted_mouse:
		if not wanted_keys.has(action_name):_bind_keys(action_name,[],wanted_mouse[action_name])

	# The keys that were held are held again, but only the ones whose binding
	# did not change: a key that was rebound must not stay pressed forever.
	for action_name: String in held.keys():
		if old_keys.get(action_name) != wanted_keys.get(action_name):
			continue
		Input.action_press(action_name, held[action_name])

	input_remapped.emit()


# New transport aliases must not steal a pre-existing personal binding.
# A reserved default starts unassigned if a legacy/custom action uses it.
func _add_vehicle_defaults(wanted:Dictionary,existing:Dictionary)->void:
	var effective:=wanted.duplicate(true)
	for id in existing:
		if effective.has(id):effective[id]=_override_key_array(str(id),int(existing[id]))
	for item in [[ACTION_JEEP_RADIO,KEY_J],[ACTION_JEEP_NEXT,KEY_N],[ACTION_JEEP_LIGHTS,KEY_H]]:
		var id:String=item[0]
		var key:int=item[1]
		var already:=false
		for other in effective:
			if key in effective[other]:
				already=true
				break
		# Also protect a previously saved explicit transport binding.
		for other in existing:
			if other!=id and int(existing[other])==key:already=true
		wanted[id]=[KEY_NONE] if already else [key]
		effective[id]=_override_key_array(id,int(existing[id])) if existing.has(id) else wanted[id]

func _override_key_array(id:String,key:int)->Array:
	return [key,KEY_ESCAPE] if id==ACTION_PAUSE else [key]

func _conflicting_actions(map:Dictionary,id:String,key:int,skip:Array=[])->Array[String]:
	var out:Array[String]=[]
	if key==KEY_NONE:return out
	for other in map:
		if str(other)==id or str(other) in skip:continue
		if key in map[other] and not CONTROL_PROFILE.contextual_duplicate(id,str(other),key):out.append(str(other))
	return out

func _apply_personal_overrides(wanted:Dictionary,raw:Variant)->void:
	var base:=wanted.duplicate(true)
	var overrides:=CONTROL_PROFILE.sanitize(raw)
	for id in overrides:
		if wanted.has(id):wanted[id]=_override_key_array(id,int(overrides[id]))
	# Apply valid swaps simultaneously. For a manually corrupted config,
	# discard clashing override(s), never rewrite the existing legacy data.
	var pending:=overrides.keys()
	var changed:=true
	while changed:
		changed=false
		for id in pending.duplicate():
			if not wanted.has(id):pending.erase(id);continue
			if not _conflicting_actions(wanted,id,int(overrides[id])).is_empty():
				wanted[id]=base[id];pending.erase(id);changed=true

func get_control_catalog()->Array[Dictionary]:return CONTROL_PROFILE.SPECS.duplicate(true)
func get_fixed_controls()->Array:return CONTROL_PROFILE.FIXED.duplicate(true)
func get_control_key(id:String)->int:
	var row:=CONTROL_PROFILE.spec(id)
	var keys:Array=_bound_keys.get(id,[])
	return int(keys[0]) if not keys.is_empty() else int(row.get("default",KEY_NONE))
func get_control_key_label(id:String)->String:return CONTROL_PROFILE.key_label(get_control_key(id))
func get_control_label(id:String)->String:return str(CONTROL_PROFILE.spec(id).get("label",id))

func apply_control_binding(id:String,key:int,allow_swap:bool=false)->Dictionary:
	var row:=CONTROL_PROFILE.spec(id)
	if row.is_empty():return {"ok":false,"message":"Эта клавиша не переназначается."}
	if key==get_control_key(id):return {"ok":true,"message":"Назначение не изменилось."}
	var reserved:=CONTROL_PROFILE.reserved_reason(id,key)
	if not CONTROL_PROFILE.key_allowed(id,key):
		return {"ok":false,"message":"Клавиша закреплена: "+reserved if not reserved.is_empty() else "Эта клавиша недоступна для данного действия."}
	var other_actions:=_conflicting_actions(_bound_keys,id,key)
	var old_key:=get_control_key(id)
	var swap_id:=""
	if not other_actions.is_empty():
		var other:=str(other_actions[0]);var can_swap:=other_actions.size()==1 and not CONTROL_PROFILE.spec(other).is_empty() and CONTROL_PROFILE.key_allowed(other,old_key) and _conflicting_actions(_bound_keys,other,old_key,[id]).is_empty()
		if not allow_swap or not can_swap:
			return {"ok":false,"conflict":true,"other":other,"can_swap":can_swap,"message":"Клавиша уже назначена: "+get_control_label(other)}
		swap_id=other
	var profile:=get_node_or_null("/root/SaveData")
	if not is_instance_valid(profile):return {"ok":false,"message":"Личный профиль недоступен."}
	var previous:Dictionary=profile.control_overrides.duplicate(true)
	profile.control_overrides[id]=key
	if not swap_id.is_empty():profile.control_overrides[swap_id]=old_key
	if not profile.save_data():
		profile.control_overrides=previous
		return {"ok":false,"message":"Сохранить настройки не удалось. Назначение не изменено."}
	register_input_actions()
	return {"ok":true,"message":"Клавиши обменены и сохранены." if not swap_id.is_empty() else "Назначение сохранено."}

func reset_personal_controls()->bool:
	var profile:=get_node_or_null("/root/SaveData")
	if not is_instance_valid(profile):return false
	var previous:Dictionary=profile.control_overrides.duplicate(true)
	var old_fields:Dictionary={}
	for field in CONTROL_PROFILE.LEGACY_FIELDS:old_fields[field]=profile.get(field)
	profile.reset_controls_to_defaults()
	if not profile.save_data():
		profile.control_overrides=previous
		for field in old_fields:profile.set(field,old_fields[field])
		return false
	register_input_actions();return true


func _bind_keys(action_name: String, key_codes: Array, extra_mouse_buttons: Array = []) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	else:
		InputMap.action_erase_events(action_name)

	for key_code in key_codes:
		if int(key_code)==0:continue
		var key_event := InputEventKey.new()
		key_event.physical_keycode = key_code
		InputMap.action_add_event(action_name, key_event)

	for mb in extra_mouse_buttons:
		var mouse_event := InputEventMouseButton.new()
		mouse_event.button_index = mb
		InputMap.action_add_event(action_name, mouse_event)


func _bind_key(action_name: String, key_code: Key, extra_mouse_buttons: Array = []) -> void:
	_bind_keys(action_name, [key_code], extra_mouse_buttons)


# Player 1 Input Queries
func is_p1_action_pressed(action_suffix: String) -> bool:
	return Input.is_action_pressed("p1_" + action_suffix)

func is_p1_action_just_pressed(action_suffix: String) -> bool:
	return Input.is_action_just_pressed("p1_" + action_suffix)

func is_p1_action_just_released(action_suffix: String) -> bool:
	return Input.is_action_just_released("p1_" + action_suffix)

func _is_single_player_mode() -> bool:
	if is_inside_tree():
		var players_count := get_tree().get_nodes_in_group("players").size()
		if players_count > 1:
			return false
		if players_count == 1:
			return true
	if has_node("/root/GameManager"):
		return get_node("/root/GameManager").game_mode == GameManager.GameMode.SINGLE
	return true


func get_p1_move_vector() -> Vector2:
	var vec := Input.get_vector(ACTION_P1_LEFT, ACTION_P1_RIGHT, ACTION_P1_UP, ACTION_P1_DOWN)
	if vec != Vector2.ZERO or not _is_single_player_mode():
		return vec
	# In Single Player, also allow Arrow keys as secondary movement for P1
	var x := float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
	var y := float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP))
	if x != 0.0 or y != 0.0:
		return Vector2(x, y).normalized()
	return Input.get_vector(ACTION_P2_LEFT, ACTION_P2_RIGHT, ACTION_P2_UP, ACTION_P2_DOWN)

func is_p1_firing(allow_space_fallback: bool = false) -> bool:
	if not allow_space_fallback:
		return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if Input.is_action_pressed(ACTION_P1_FIRE):
		return true
	# AS2 CThing_Creature_Player: in Single Player, SPACE is an additional fire key for P1
	if Input.is_physical_key_pressed(KEY_SPACE):
		return true
	return false

## The right mouse button: the second gun of the furry mech.
func is_p1_fire_alt() -> bool:
	return Input.is_action_pressed(ACTION_P1_FIRE_ALT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)

func is_p1_next_weapon() -> bool:
	return Input.is_action_just_pressed(ACTION_P1_NEXT_WEAPON)

func is_p1_prev_weapon() -> bool:
	return Input.is_action_just_pressed(ACTION_P1_PREV_WEAPON)

func is_p1_reload_just_pressed() -> bool:
	return Input.is_action_just_pressed(ACTION_P1_RELOAD)

func is_p1_crouch_just_pressed() -> bool:
	return Input.is_action_just_pressed(ACTION_P1_CROUCH)

func is_p1_dive_just_pressed() -> bool:
	return Input.is_action_just_pressed(ACTION_P1_DIVE)

func is_p1_sprinting() -> bool:
	return Input.is_action_pressed(ACTION_P1_SPRINT)

func is_p1_clear_brush_just_pressed()->bool:
	return Input.is_action_just_pressed(ACTION_P1_CLEAR_BRUSH)

func is_p2_clear_brush_just_pressed()->bool:
	return Input.is_action_just_pressed(ACTION_P2_CLEAR_BRUSH)

func is_p1_medkit_just_pressed() -> bool:
	return Input.is_action_just_pressed(ACTION_P1_MEDKIT)


# Player 2 Input Queries
func is_p2_action_pressed(action_suffix: String) -> bool:
	return Input.is_action_pressed("p2_" + action_suffix)

func is_p2_action_just_pressed(action_suffix: String) -> bool:
	return Input.is_action_just_pressed("p2_" + action_suffix)

func is_p2_action_just_released(action_suffix: String) -> bool:
	return Input.is_action_just_released("p2_" + action_suffix)

func get_p2_move_vector() -> Vector2:
	return Input.get_vector(ACTION_P2_LEFT, ACTION_P2_RIGHT, ACTION_P2_UP, ACTION_P2_DOWN)

func is_p2_firing() -> bool:
	return Input.is_action_pressed(ACTION_P2_FIRE)

func is_p2_next_weapon() -> bool:
	return Input.is_action_just_pressed(ACTION_P2_NEXT_WEAPON)

func is_p2_prev_weapon() -> bool:
	return Input.is_action_just_pressed(ACTION_P2_PREV_WEAPON)


# Aim Helpers
func get_p1_aim_direction(player_screen_pos: Vector2, use_mouse: bool = false) -> Vector2:
	if use_mouse:
		var dir := (get_viewport().get_mouse_position() - player_screen_pos).normalized()
		return dir if dir != Vector2.ZERO else Vector2.RIGHT
	var move_vec := get_p1_move_vector()
	return move_vec.normalized() if move_vec != Vector2.ZERO else Vector2.ZERO

func get_p2_aim_direction() -> Vector2:
	var move_vec := get_p2_move_vector()
	return move_vec.normalized() if move_vec != Vector2.ZERO else Vector2.ZERO


# Weapon Select Shortcuts
func get_selected_weapon_shortcut() -> int:
	for i in range(10):
		if Input.is_action_just_pressed(ACTION_SELECT_PREFIX + str(i)):
			return i
	return -1


func is_pause_just_pressed() -> bool:
	return Input.is_action_just_pressed(ACTION_PAUSE)


func is_any_key_pressed() -> bool:
	return Input.is_anything_pressed()
