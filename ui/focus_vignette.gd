extends CanvasLayer
## Local decorative edge shader. It does not own, consume, forward or
## reinterpret any of the game's controls or alter the entities in the scene.
const SHADE := preload("res://ui/focus_vignette.gdshader")
const FADE_IN_SPEED := 5.0
const FADE_OUT_SPEED := 6.25
# Close game entities must remain readable regardless of camera zoom.
const NEAR_SAFETY_WORLD := 150.0

var _world: Node
var _mission_hud: CanvasLayer
var _combat_hud: CanvasLayer
var _shade: ColorRect
var _material: ShaderMaterial
var _weight := 0.0
var _wait_release := false
var _focus_origin := Vector2(0.5, 0.5)
var _visual_direction := Vector2.RIGHT
var _presentation_alpha := {}
var _local_actor: Node2D
var _near_radius_px := 96.0

func configure(world: Node, mission_hud: CanvasLayer, combat_hud: CanvasLayer) -> void:
	_world = world
	_mission_hud = mission_hud
	_combat_hud = combat_hud

func _ready() -> void:
	# Atmosphere/terrain lie below this layer, while game HUD (10),
	# operation panels (12) and pause dialogs remain above it.
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	_shade = ColorRect.new()
	_shade.name = "FieldFocusEdges"
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.focus_mode = Control.FOCUS_NONE
	_shade.color = Color.WHITE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_material = ShaderMaterial.new()
	_material.shader = SHADE
	_shade.material = _material
	add_child(_shade)
	_shade.hide()

func _menus_clear() -> bool:
	if not is_instance_valid(_combat_hud) or not is_instance_valid(_mission_hud):
		return false
	if _combat_hud.is_paused or (is_instance_valid(_combat_hud.pause_overlay) and _combat_hud.pause_overlay.visible):
		return false
	if is_instance_valid(_combat_hud.game_over_overlay) and _combat_hud.game_over_overlay.visible:
		return false
	if is_instance_valid(_combat_hud._settings_overlay) and _combat_hud._settings_overlay.visible:
		return false
	if is_instance_valid(_mission_hud._tactical_panel) and _mission_hud._tactical_panel.visible:
		return false
	return true

func allowed() -> bool:
	if not is_instance_valid(_world) or get_tree().paused or not _menus_clear():
		return false
	if _world.phase == "landing" or _world._intro_hud_alpha < 0.99 or _world.is_game_over or _world._finished:
		return false
	var actor: Node = _world._get_local_player()
	if not is_instance_valid(actor) or actor.is_dead or actor.airlift_active or actor.input_locked or actor.map_open:
		return false
	if actor.stratagem_input_active or actor.operation_grenade_selected:
		return false
	if is_instance_valid(_world.stratagem_controller) and _world.stratagem_controller.menu_open:
		return false
	return true

func _process(delta: float) -> void:
	# Observe a mouse gesture for the presentation only. Nothing here changes
	# the mouse mode, cursor, input map, actor, network, camera or world.
	var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var dt := minf(delta, 0.1)
	var permitted := allowed() and (DisplayServer.get_name() == "headless" or get_window().has_focus())
	if permitted:
		_local_actor = _world._get_local_player()
		var xform := _local_actor.get_global_transform_with_canvas()
		var origin := xform * Vector2(0.0,-11.0)
		var rendered_facing := xform.basis_xform(_local_actor.facing_direction)
		var nearby_display_size := xform.basis_xform(Vector2(0.0,NEAR_SAFETY_WORLD)).length()
		_update_pointer_visual(dt, get_viewport().get_mouse_position(), get_viewport().get_visible_rect().size, origin, rendered_facing, nearby_display_size)
	_step(dt, held, permitted)
	_update_entity_presentation(dt)

func _update_pointer_visual(delta: float, pointer: Vector2, frame: Vector2, origin: Vector2, fallback: Vector2 = Vector2.RIGHT, near_px: float = 96.0) -> void:
	if frame.x <= 0.0 or frame.y <= 0.0:
		return
	_focus_origin = origin / frame
	_material.set_shader_parameter("frame_aspect", frame.x / frame.y)
	_material.set_shader_parameter("focus_origin", _focus_origin)
	# Match the fixed world-space safe area at every camera zoom. The old
	# viewport upper cap could place nearby enemies outside the lit circle.
	_near_radius_px = maxf(near_px,frame.y*0.11)
	_material.set_shader_parameter("near_radius",_near_radius_px/frame.y)
	_material.set_shader_parameter("near_feather",_near_radius_px*0.35/frame.y)
	var d := pointer - origin
	var next_dir := d.normalized() if d.length() >= 10.0 else fallback.normalized()
	if next_dir.length_squared() < 0.001:
		next_dir = _visual_direction
	if _weight <= 0.001:
		_visual_direction = next_dir
	else:
		_visual_direction = Vector2.from_angle(lerp_angle(_visual_direction.angle(),next_dir.angle(),1.0-exp(-21.0*delta)))
	_material.set_shader_parameter("visual_direction", _visual_direction)

func _cone_entity_visibility(screen_pos: Vector2, frame: Vector2) -> float:
	var relative := screen_pos - _focus_origin * frame
	if relative.length_squared() <= 0.001:
		return 1.0
	# Match the decorative mask's exact 30-degree opening and soft inside
	# edge. This applies only to other creature canvas items, not world
	# props, other peers' state, target selection or simulation.
	var along := relative.normalized().dot(_visual_direction)
	var forward := smoothstep(cos(deg_to_rad(19.0)),cos(deg_to_rad(11.0)),along)
	var nearby := 1.0-smoothstep(_near_radius_px,_near_radius_px*1.35,relative.length())
	return maxf(forward,nearby)

func _replace_presentation_alpha(node: CanvasItem, alpha: float) -> void:
	# Set the local RenderingServer canvas item, not the Node property.
	# Snapshot serialization, visibility flags, physics, shadows' source
	# state and all world/remote authority remain untouched.
	var original := node.modulate
	RenderingServer.canvas_item_set_modulate(node.get_canvas_item(),Color(original.r,original.g,original.b,original.a*alpha))

func _restore_presentation() -> void:
	for node in _presentation_alpha.keys():
		if is_instance_valid(node):
			_replace_presentation_alpha(node,1.0)
	_presentation_alpha.clear()

func _update_entity_presentation(delta: float) -> void:
	if _weight <= 0.001 or not is_instance_valid(_local_actor) or not is_instance_valid(_world) or not is_instance_valid(_world.entities):
		_restore_presentation()
		return
	var current_entities := {}
	var frame := get_viewport().get_visible_rect().size
	var strength := smoothstep(0.0,1.0,_weight)
	for node in _world.entities.get_children():
		if not node is CreatureBase or node == _local_actor:
			continue
		current_entities[node] = true
		# Restore immediately on entry into danger range, even if a distant
		# behind-the-player entity was previously completely hidden.
		if not node.is_dead and node.global_position.distance_squared_to(_local_actor.global_position)<=NEAR_SAFETY_WORLD*NEAR_SAFETY_WORLD:
			_replace_presentation_alpha(node,1.0)
			_presentation_alpha.erase(node)
			continue
		var visible_fraction := _cone_entity_visibility(node.get_global_transform_with_canvas().origin,frame)
		var goal := lerpf(1.0,visible_fraction,strength)
		if goal >= 0.999 and not _presentation_alpha.has(node):
			continue
		var before := float(_presentation_alpha.get(node,1.0))
		var alpha := move_toward(before,goal,maxf(0.0,delta)*12.0)
		_replace_presentation_alpha(node,alpha)
		if alpha >= 0.999:
			_presentation_alpha.erase(node)
		else:
			_presentation_alpha[node] = alpha
	for node in _presentation_alpha.keys():
		if not is_instance_valid(node):
			_presentation_alpha.erase(node)
		elif not current_entities.has(node):
			_replace_presentation_alpha(node,1.0)
			_presentation_alpha.erase(node)

func _exit_tree() -> void:
	_restore_presentation()

func _step(delta: float, held: bool, permit: bool) -> void:
	if not permit:
		# UI/cinematics must never carry a residual dim layer. A gesture
		# interrupted by a modal/spectator/arrival is stale; require a fresh
		# press when control becomes available again.
		_weight = 0.0
		_wait_release = held
	else:
		if not held:
			_wait_release = false
		var goal := 1.0 if held and not _wait_release else 0.0
		var rate := FADE_IN_SPEED if goal > _weight else FADE_OUT_SPEED
		_weight = move_toward(_weight, goal, delta * rate)
	_material.set_shader_parameter("opacity", smoothstep(0.0, 1.0, _weight))
	_shade.visible = _weight > 0.001
