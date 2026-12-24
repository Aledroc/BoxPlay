extends Sprite2D

# Eight headings, each with eight samples of a 60-degree wheel rotation.
const ART := preload("res://assets/missions/jeep.svg")
const DIRECTIONS := 8
const PHASES := 8
const WHEEL_RADIUS := 14.0
const STEP_DISTANCE := TAU * WHEEL_RADIUS / (6.0 * PHASES)
var heading := -1
var rolling_distance := 0.0
var _replica_initialized:=false
var _replica_position:=Vector2.ZERO


func _ready() -> void:
	texture = ART
	region_enabled = true
	region_filter_clip_enabled = true
	scale = Vector2.ONE * (144.0 * PHASES / ART.get_width())
	offset.y = -19.0 / scale.y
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
	if turned:
		GameGroundShadow.clear(self)
		GameGroundShadow.attach(self, self, "jeep", -2)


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
