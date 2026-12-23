class_name TrophyPickup
extends Area2D

## Collectible Vietnam trophy / sample (§11.2, E9).
## Types: "dogtag" (common), "intel" (rare, diff 4+), "blackbox" (unique, diff 7+).
## Players press [E] within pickup_radius to collect; carried trophies are
## dropped on death and only credited to SaveData on successful extraction.

signal collected(trophy: TrophyPickup, player: PlayerEntity)

const TYPE_NAMES: Dictionary = {
	"dogtag": "Солдатские жетоны",
	"intel": "Разведпакет Вьетконга",
	"blackbox": "Чёрный ящик «Ранч Хэнд»"
}

const TYPE_COLORS: Dictionary = {
	"dogtag": Color(0.82, 0.86, 0.90),
	"intel": Color(0.92, 0.72, 0.25),
	"blackbox": Color(0.98, 0.44, 0.12)
}

@export var trophy_id: String = ""
@export var trophy_type: String = "dogtag"
@export var pickup_radius: float = 48.0
@export var hint_radius: float = 150.0

var is_collected: bool = false
var _near_player: bool = false
var _pulse: float = 0.0
var _e_was_pressed: bool = false


func _init() -> void:
	add_to_group("trophies")


func _ready() -> void:
	add_to_group("trophies")
	z_index = 5
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := CircleShape2D.new()
		shape.radius = 20.0
		col.shape = shape
		add_child(col)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if is_collected:
		return
	_pulse += delta * 3.5

	var nearest: PlayerEntity = null
	var nearest_dist := INF
	for node in get_tree().get_nodes_in_group("players"):
		if node is PlayerEntity and not (node as PlayerEntity).is_dead:
			var d := global_position.distance_to((node as Node2D).global_position)
			if d < nearest_dist:
				nearest_dist = d
				nearest = node as PlayerEntity

	var now_near := nearest != null and nearest_dist <= hint_radius
	if now_near != _near_player:
		_near_player = now_near
	if _near_player:
		queue_redraw()

	var e_down := Input.is_key_pressed(KEY_E)
	var e_just := e_down and not _e_was_pressed
	_e_was_pressed = e_down

	if e_just and nearest != null and nearest_dist <= pickup_radius:
		try_collect_local(nearest)


## Only the host or an offline player can authorize a local collection.
func try_collect_local(player: PlayerEntity) -> bool:
	if not NetworkManager or NetworkManager.is_host() or not NetworkManager.is_network_active():
		return collect_by(player)
	return false


func collect_by(player: PlayerEntity) -> bool:
	if is_collected or not is_instance_valid(player) or player.is_dead:
		return false
	is_collected = true
	if player.has_method("add_carried_trophy"):
		player.add_carried_trophy(trophy_type, 1)
	collected.emit(self, player)
	queue_free()
	return true


static func display_name(t_type: String) -> String:
	return String(TYPE_NAMES.get(t_type, "Трофей"))


static func color_for_type(t_type: String) -> Color:
	return TYPE_COLORS.get(t_type, Color(0.85, 0.85, 0.85))


func _draw() -> void:
	if is_collected:
		return
	var base_col: Color = color_for_type(trophy_type)

	# Ground shadow
	draw_circle(Vector2(0.0, 3.0), 9.0, Color(0.0, 0.0, 0.0, 0.32))

	# Yellow pulsing outline when player is within hint_radius (150 px)
	if _near_player:
		var a := 0.55 + 0.35 * sin(_pulse)
		draw_arc(Vector2.ZERO, 14.0 + 1.5 * sin(_pulse), 0.0, TAU, 24, Color(1.0, 0.88, 0.25, a), 2.0)

	match trophy_type:
		"intel":
			# Bamboo scroll / intelligence tube with red strap
			draw_rect(Rect2(-9.0, -4.0, 18.0, 8.0), Color(0.68, 0.52, 0.22), true)
			draw_rect(Rect2(-9.0, -4.0, 18.0, 8.0), Color(0.25, 0.18, 0.08), false, 1.5)
			draw_rect(Rect2(-2.0, -4.0, 4.0, 8.0), Color(0.82, 0.22, 0.16), true)
		"blackbox":
			# Orange "Ranch Hand" flight recorder box with white stripe
			draw_rect(Rect2(-9.0, -7.0, 18.0, 14.0), base_col, true)
			draw_rect(Rect2(-9.0, -7.0, 18.0, 14.0), Color(0.25, 0.10, 0.04), false, 1.8)
			draw_rect(Rect2(-7.0, -1.5, 14.0, 3.0), Color(0.95, 0.95, 0.92), true)
			draw_circle(Vector2(5.0, -3.5), 1.8, Color(0.2, 1.0, 0.3))
		_:
			# Pair of steel dogtags on a chain
			draw_arc(Vector2(0.0, -4.0), 6.0, 0.0, PI, 12, Color(0.55, 0.58, 0.62), 1.2)
			draw_rect(Rect2(-7.0, -2.0, 7.0, 9.0), base_col, true)
			draw_rect(Rect2(-7.0, -2.0, 7.0, 9.0), Color(0.22, 0.25, 0.28), false, 1.0)
			draw_rect(Rect2(1.0, -4.0, 7.0, 9.0), base_col.lightened(0.08), true)
			draw_rect(Rect2(1.0, -4.0, 7.0, 9.0), Color(0.22, 0.25, 0.28), false, 1.0)
