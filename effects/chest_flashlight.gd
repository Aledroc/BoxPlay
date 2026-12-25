class_name ChestFlashlight
extends Node2D
var lamp: PointLight2D
var _source: PlayerEntity

func _ready() -> void:
	_source = get_parent() as PlayerEntity
	position = Vector2(0,-12)
	z_index = 9
	lamp = PointLight2D.new()
	lamp.texture = load("res://assets/effects/chest_flashlight.svg") as Texture2D
	lamp.offset = Vector2(140.8,0)
	lamp.texture_scale = 0.88
	lamp.color = Color(0.94,0.94,0.78)
	lamp.range_z_min = -100
	lamp.range_z_max = 100
	lamp.blend_mode = Light2D.BLEND_MODE_ADD
	# The rendered beam still lights sprites normally; projected artwork
	# supplies finite shadows instead of infinite floor-blocker wedges.
	lamp.shadow_enabled = false
	lamp.shadow_item_cull_mask=1|GameGroundShadow.player_light_bit(_source.player_index)
	lamp.shadow_filter=Light2D.SHADOW_FILTER_PCF5
	lamp.shadow_filter_smooth=1.5
	lamp.shadow_color=Color(0,0,0,0)
	lamp.enabled = false
	add_child(lamp)
	lamp.add_to_group(GameGroundShadow.CHEST_LIGHTS)

func _process(delta: float) -> void:
	if not is_instance_valid(_source):
		return
	var atmo := get_tree().get_first_node_in_group("mission_atmosphere")
	var darkness := float(atmo.get("darkness")) if is_instance_valid(atmo) else 0.0
	var on := darkness > 0.15 and not _source.is_dead
	var cam:=get_viewport().get_camera_2d()
	if on and cam:
		var zoom:=cam.zoom.abs()
		var visible_half:=get_viewport_rect().size/(zoom*2.)
		var d:=(_source.global_position-cam.get_screen_center_position()).abs()
		on=d.x<visible_half.x+360. and d.y<visible_half.y+360.
	lamp.shadow_item_cull_mask=1|GameGroundShadow.player_light_bit(_source.player_index)
	lamp.enabled = on
	visible = on
	if not on:
		return
	var dir := _source.current_aim_direction
	if dir.length_squared() > 0.01:
		rotation = dir.angle()
	var aiming := _source.use_mouse_aim and not _source.is_network_puppet and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not _source.stratagem_holding
	lamp.scale = lamp.scale.lerp(Vector2(1.25,0.60) if aiming else Vector2.ONE,minf(1.0,delta*10.0))
	lamp.energy = lerpf(lamp.energy, (1.25 if aiming else 0.85)*darkness,minf(1.0,delta*8.0))
	queue_redraw()

func _draw() -> void:
	if lamp and lamp.enabled:
		draw_rect(Rect2(-2.2,-2.2,4.4,4.4),Color("#242a20"))
		draw_circle(Vector2(1.0,0),1.6,Color("#edf3ba"))
