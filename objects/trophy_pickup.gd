class_name TrophyPickup
extends Area2D

## Collectible Vietnam trophy / sample (§11.2, E9).
## Types: "dogtag" (common), "intel" (rare, diff 4+), "blackbox" (unique, diff 7+).
## Players press [E] within pickup_radius to collect; carried trophies are
## dropped on death and only credited to SaveData on successful extraction.

signal collected(trophy: TrophyPickup, player: PlayerEntity)

const TROPHY_TYPES:Array[String]=["dogtag","intel","blackbox"]
const TROPHY_ART:Dictionary={
	"dogtag":preload("res://assets/stratagems/visuals/trophy_dogtag.svg"),
	"intel":preload("res://assets/stratagems/visuals/trophy_intel.svg"),
	"blackbox":preload("res://assets/stratagems/visuals/trophy_blackbox.svg")
}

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
var visual_replica:=false
# Mission chart discovery is an authoritative, per-item lifetime flag.
var map_discovered:=false
var _near_player: bool = false
var _mission_hint_focus:=true
var _pulse: float = 0.0
var _e_was_pressed: bool = false
var _check_timer: float = 0.0
var _redraw_timer: float = 0.0


func _init() -> void:
	add_to_group("trophies")


func _ready() -> void:
	add_to_group("trophies")
	monitoring = false
	monitorable = false
	z_index = 5
	_check_timer = randf_range(0.0, 0.2)
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := CircleShape2D.new()
		shape.radius = 20.0
		col.shape = shape
		add_child(col)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if is_collected or not is_inside_tree():
		return
	if not _near_player:
		_check_timer -= delta
		if _check_timer > 0.0:
			return
		_check_timer = 0.2
	_pulse += delta * 3.5

	var hint_sq := hint_radius * hint_radius
	var pickup_sq := pickup_radius * pickup_radius
	var nearest: PlayerEntity = null
	var nearest_dist_sq := INF
	for node in get_tree().get_nodes_in_group("players"):
		if node is PlayerEntity and not (node as PlayerEntity).is_dead:
			if NetworkManager and NetworkManager.is_network_active() and node.player_index!=NetworkManager.get_local_player_index():continue
			var d_sq := global_position.distance_squared_to((node as Node2D).global_position)
			if d_sq < nearest_dist_sq:
				nearest_dist_sq = d_sq
				nearest = node as PlayerEntity

	var now_near := nearest != null and nearest_dist_sq <= hint_sq
	if now_near != _near_player:
		_near_player = now_near
		_redraw_timer = 0.0
		queue_redraw()
	elif _near_player and _mission_hint_focus:
		_redraw_timer += delta
		if _redraw_timer >= 0.066:
			_redraw_timer = 0.0
			queue_redraw()

	# Operation input is arbitrated once, for the actual local slot.
	if visual_replica or get_tree().current_scene is MissionWorld:return
	var e_just := false
	if InputMap.has_action("interact"):
		e_just = Input.is_action_just_pressed("interact")
	else:
		var e_down := Input.is_key_pressed(KEY_E)
		e_just = e_down and not _e_was_pressed
		_e_was_pressed = e_down

	if e_just and nearest != null and nearest_dist_sq <= pickup_sq:
		try_collect_local(nearest)


## Only the host or an offline player can authorize a local collection.
func try_collect_local(player: PlayerEntity) -> bool:
	if not NetworkManager or NetworkManager.is_host() or not NetworkManager.is_network_active():
		return collect_by(player)
	return false


func collect_by(player: PlayerEntity) -> bool:
	if visual_replica or (NetworkManager and NetworkManager.is_client()) or is_collected or not is_instance_valid(player) or player.is_dead:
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


func set_mission_hint_focus(focused:bool)->void:
	if focused==_mission_hint_focus:return
	_mission_hint_focus=focused;queue_redraw()


func _draw() -> void:
	if is_collected:
		return

	# Ground shadow
	draw_texture_rect(GameGroundShadow.CONTACT,Rect2(-11,1,22,6),false)

	# Only the nearest item pulses in operation clusters. The actual
	# individual items and pickup rules remain unchanged.
	if _near_player and _mission_hint_focus:
		var a := 0.52 + 0.18 * sin(_pulse)
		draw_arc(Vector2.ZERO,14.+1.0*sin(_pulse),0.,TAU,24,Color(.82,.76,.53,a),1.6,true)

	var art:=TROPHY_ART.get(trophy_type,TROPHY_ART["dogtag"]) as Texture2D
	if art:
		var width:=21.0
		var h:=width*art.get_height()/art.get_width()
		draw_texture_rect(art,Rect2(-width*.5,-h*.65,width,h),false)
