extends Sprite2D

# Eight headings, each with eight samples of a 60-degree wheel rotation.
const ART := preload("res://assets/missions/jeep.svg")
const DIRECTIONS := 8
const PHASES := 8
const WHEEL_RADIUS := 14.0
const STEP_DISTANCE := TAU * WHEEL_RADIUS / (6.0 * PHASES)
var heading := -1
var rolling_distance := 0.0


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
