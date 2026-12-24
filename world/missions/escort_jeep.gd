extends Sprite2D

# Eight headings, each with eight samples of a 60-degree wheel rotation.
const ART := preload("res://assets/missions/jeep.svg")
const BASE := preload("res://assets/missions/jeep_base.svg")
const BACKRESTS := preload("res://assets/missions/jeep_seats.svg")
const SEATS := [Vector2(-5,-11), Vector2(-5,11), Vector2(-35,-11), Vector2(-35,11)]
const FRAME := Rect2(-72, -91, 144, 144)
signal draw_rider(slot: int, center: Vector2)
var cabin := Node2D.new()
var _base := Sprite2D.new()
var _layers := []
const DIRECTIONS := 8
const PHASES := 8
const WHEEL_RADIUS := 14.0
const STEP_DISTANCE := TAU * WHEEL_RADIUS / (6.0 * PHASES)
var _shadow := Node2D.new()
var heading := -1
var rolling_distance := 0.0
var _replica_initialized:=false
var _replica_position:=Vector2.ZERO


func _ready() -> void:
	_shadow.z_index = -2
	_shadow.name = "ChassisShadow"
	_shadow.draw.connect(_draw_shadow)
	add_child(_shadow)
	_base.name = "Chassis"
	_base.texture = BASE
	_base.region_enabled = true
	_base.region_filter_clip_enabled = true
	_base.show_behind_parent = true
	add_child(_base)
	cabin.name = "Interior"
	cabin.show_behind_parent = true
	cabin.draw.connect(_draw_cabin)
	add_child(cabin)
	texture = ART
	region_enabled = true
	region_filter_clip_enabled = true
	scale = Vector2.ONE * (144.0 * PHASES / ART.get_width())
	_shadow.scale = Vector2.ONE / scale
	offset.y = -19.0 / scale.y
	_base.offset = offset
	cabin.scale = Vector2.ONE / scale
	z_index = 2
	drive(Vector2(-1, 1), 0.0)


func drive(direction: Vector2, distance: float) -> void:
	var next := posmod(roundi(direction.angle() * DIRECTIONS / TAU), DIRECTIONS)
	var turned := next != heading
	heading = next
	rolling_distance = fposmod(rolling_distance + distance, STEP_DISTANCE * PHASES)
	var phase := floori(rolling_distance / STEP_DISTANCE) % PHASES
	var cell := ART.get_size() / Vector2(PHASES, DIRECTIONS)
	region_rect = Rect2(Vector2(phase, heading) * cell, cell)
	_base.region_rect = region_rect
	if turned:
		_sort_cabin()
		cabin.queue_redraw()
		_shadow.queue_redraw()


func _sort_cabin() -> void:
	var angle := heading * PI / 4.0
	_layers.clear()
	for i in SEATS.size():
		var seat: Vector2 = SEATS[i]
		var depth := seat.rotated(angle).y
		var back := Vector2(seat.x - 11.0, seat.y).rotated(angle)
		_layers.append(Vector2(back.y - 0.01, i + 4))
		_layers.append(Vector2(depth, i))
	_layers.sort()


func _draw_cabin() -> void:
	var angle := heading * PI / 4.0
	var cell := BACKRESTS.get_size() / Vector2(4, DIRECTIONS)
	for layer: Vector2 in _layers:
		var slot := int(layer.y) % 4
		if layer.y >= 4:
			cabin.draw_texture_rect_region(BACKRESTS, FRAME, Rect2(Vector2(slot, heading) * cell, cell))
		else:
			var anchor: Vector2 = SEATS[slot].rotated(angle)
			anchor.y = anchor.y * 0.5 - 47.0
			if heading == 6 and slot >= 2:
				anchor.y -= 3.0
			draw_rider.emit(slot, anchor.round())


func _draw_shadow() -> void:
	var angle := heading * PI / 4.0
	var depth := absf(sin(angle))
	var width := lerpf(134.0, 84.0, depth)
	var height := lerpf(44.0, 72.0, depth)
	_shadow.draw_texture_rect(GameGroundShadow.CONTACT, Rect2(-width * 0.5, -height * 0.5, width, height), false, Color(1,1,1,0.68))
	for x in [-32,33]:
		for y in [-24,24]:
			var contact := Vector2(x,y).rotated(angle)
			contact.y *= 0.5
			_shadow.draw_texture_rect(GameGroundShadow.CONTACT,Rect2(contact-Vector2(15,6), Vector2(30,12)), false)


func visual_phase()->int:
	return floori(rolling_distance/STEP_DISTANCE)%PHASES

# Position and wheel cell are confirmed by the host. A client does not
# run the escort objective or decide whether the vehicle can advance.
func apply_network_frame(pos:Vector2,dir:int,phase:int)->void:
	if not _replica_initialized or global_position.distance_to(pos)>64.:
		global_position=pos;reset_physics_interpolation()
	_replica_initialized=true;_replica_position=pos
	var target_dir:=posmod(dir,DIRECTIONS);var target_phase:=posmod(phase,PHASES)
	if heading!=target_dir or visual_phase()!=target_phase:
		rolling_distance=(float(target_phase)+.001)*STEP_DISTANCE
		drive(Vector2.from_angle(float(target_dir)*TAU/DIRECTIONS),0.)

func _process(delta:float)->void:
	if _replica_initialized:
		global_position=global_position.lerp(_replica_position,clampf(delta*25.,0.,1.))
