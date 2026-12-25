extends Node2D
# Commander-specific presentation. A real, separately painted archive table
# receives three confirmation marks. A local cosmetic badge follows the
# already server-authoritative fictional boss marker.
const TABLE := preload("res://assets/missions/commander_archive.png")
const CREAM := Color("#d1bc88")
const GOLD := Color("#c4a666")
const INK := Color("#20241b")
const GREEN := Color("#a5b77b")
var archive_progress := 0.0
var scanning := false
var complete := false
var archive_marks:Array=[]
var table: Sprite2D
var presence: Node2D
var _time := 0.0
var _ready_draw := false

class Presence extends Node2D:
	var active := false
	var hit_fraction := 0.0
	var pulse_age := 2.0
	var target := Vector2.ZERO
	var initialized := false

	func configure(pos: Vector2, show_target: bool, health: float) -> void:
		if show_target and not active:
			pulse_age = 0.0
			global_position = pos
			initialized = true
		target = pos
		hit_fraction = clampf(health, 0.0, 1.0)
		active = show_target
		visible = show_target
		queue_redraw()

	func _process(delta: float) -> void:
		if not active:
			return
		global_position = global_position.lerp(target, minf(delta * 12.0, 1.0)) if initialized else target
		initialized = true
		pulse_age += delta
		queue_redraw()

	func _draw() -> void:
		if not active:
			return
		# Restrained one-shot arrival cue and an actual health readout.
		if pulse_age < 0.9:
			var u := clampf(pulse_age / 0.9, 0.0, 1.0)
			draw_arc(Vector2.ZERO, lerpf(19.0, 50.0, u), 0.0, TAU, 48, Color(0.82, 0.59, 0.29, (1.0-u)*0.45), 2.0, true)
		var y := -46.0
		draw_rect(Rect2(-27, y, 54, 7), Color("#1c211a"), true)
		draw_rect(Rect2(-25, y+2, 50.0*hit_fraction, 3), Color("#c18b56"), true)
		var diamond := PackedVector2Array([Vector2(0,y-13), Vector2(6,y-7), Vector2(0,y-1), Vector2(-6,y-7)])
		draw_colored_polygon(diamond, Color("#c4a666"))
		var outline := diamond.duplicate()
		outline.append(diamond[0])
		draw_polyline(outline, Color("#20241b"), 1.6, true)

func _ready() -> void:
	var parent := get_parent() as Sprite2D
	if parent == null:
		return
	parent.self_modulate.a = 0.0
	table = Sprite2D.new()
	table.name = "PaintedArchive"
	table.texture = TABLE
	table.scale = Vector2.ONE * (88.0 / (float(TABLE.get_width()) * parent.scale.x))
	table.position = Vector2(0, -104)
	table.show_behind_parent = true
	add_child(table)
	GameGroundShadow.clear(parent)
	GameGroundShadow.attach(parent, table, "radio", -2)
	presence = Presence.new()
	presence.name = "CommanderPresence"
	presence.top_level = true
	presence.z_index = 20
	presence.hide()
	add_child(presence)
	_ready_draw = true

func configure(fraction: float, is_scanning: bool, boss_pos: Vector2, show_boss: bool, boss_health: float, done: bool, marks:Array=[]) -> void:
	archive_progress = clampf(fraction, 0.0, 1.0)
	archive_marks=marks.duplicate()
	scanning = is_scanning
	complete = done
	if is_instance_valid(presence):
		presence.configure(boss_pos, show_boss, boss_health)
	queue_redraw()

func _process(delta: float) -> void:
	if scanning:
		_time += delta
		queue_redraw()

func _draw() -> void:
	if not _ready_draw:
		return
	# Three clearly distinguished decorative archive acknowledgements. They
	# do not encode or simulate communications, targeting or real equipment.
	var y := -46.0
	draw_rect(Rect2(-78,y-11,156,22), INK, true)
	for i in 3:
		var progress:=clampf(float(archive_marks[i]),0.,1.) if archive_marks.size()==3 else clampf(archive_progress*3.-float(i),0.,1.)
		if progress>=1.:
			draw_rect(Rect2(-69+i*48,y-5,42,10),GREEN,true)
		else:
			draw_rect(Rect2(-69+i*48,y-5,42,10),GOLD.darkened(.55),true)
			if scanning and progress>0.:
				var color:=GOLD.lerp(CREAM,.5+.3*sin(_time*5.0+float(i)))
				draw_rect(Rect2(-69+i*48,y-5,42*progress,10),color,true)
