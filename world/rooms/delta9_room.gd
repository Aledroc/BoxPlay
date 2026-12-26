extends "res://world/rooms/blue_oyster_room.gd"
## Private salon, sharing the bar's prop anchors and rig helpers.
var duel := false
func _ready() -> void:
	name = "Delta9Salon"
	anchors = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	collider = StaticBody2D.new()
	add_child(collider)
	var floor_art := FloorArt.new()
	floor_art.position = iso(35,142,20)
	floor_art.z_index=-30
	add_child(floor_art)
	# Reuse native tent and bar props in the private cinematic set.
	# Scenery has lower depth than actors/table, so bodies remain readable.
	_decor("rush_mat",35,142,0,.68,-12)
	_decor("bottle_shelf",5,108,0,.56,-9)
	_decor("canvas_patched_north",17,92,0,.6,-15)
	_decor("canvas_patched_west",-18,142,0,.6,-15)
	_decor("bamboo_post",4,102,0,.72,-8)
	_decor("cask",76,110,0,.58,-7)
	_decor("hurricane_lamp",62,115,8,.55,-6)
	var table := _group("CardTable",iso(35,155))
	if duel:
		var bench := Bench.new()
		table.add_child(bench)
		bench.position = iso(35,142,20)-table.position
	else:
		var frame := CardFrame.new()
		table.add_child(frame)
		frame.position = iso(35,142,20)-table.position
	for layer in (0 if duel else 3):
		var felt := Polygon2D.new()
		var r := 14.-layer*.55
		felt.polygon = _box_vertices(35,142,r,r)
		felt.position = -table.position-Vector2(0,20)
		felt.color = [Color("#161d15"),Color("#cba764"),Color("#55683e")][layer]
		felt.z_index = 1
		table.add_child(felt)
	room_ready = true

class FloorArt extends Node2D:
	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 192
		draw_set_transform(Vector2.ZERO,.17)
		for y in range(-10,11):
			for i in range(-4,4):
				var p := Vector2(i*49+(y%3)*15,y*8)
				draw_rect(Rect2(p,Vector2(49,8)),Color("#866b48").darkened(rng.randf_range(0,.14)))
				draw_line(p,p+Vector2(49,0),Color("#584630"),.28)
				draw_line(p,p+Vector2(0,8),Color("#584630"),.22)
				var mark := p+Vector2(rng.randf_range(2,34),rng.randf_range(1,7))
				draw_line(mark,mark+Vector2(6,0),Color("#a18556"),.26)
		draw_set_transform(Vector2(0,20),0,Vector2(1,.31))
		draw_circle(Vector2.ZERO,25,Color(0,0,0,.26))

class CardFrame extends Node2D:
	const INK := Color("#17150d")
	func panel(points:PackedVector2Array,fill:Color,width:=.58) -> void:
		draw_colored_polygon(points,fill)
		points.append(points[0])
		draw_polyline(points,INK,width)
	func _draw() -> void:
		for p in [Vector2(0,-12),Vector2(-24,0),Vector2(24,0),Vector2(0,12)]:
			draw_line(p,p+Vector2(0,20),INK,3.8)
			draw_line(p,p+Vector2(0,19.5),Color("#855e36"),2.8)
			draw_line(p+Vector2(-.8,0),p+Vector2(-.8,19.3),Color("#cba467"),.72)
		for s in [-1,1]:
			var corner := Vector2(s*28,0)
			var near := Vector2(0,14)
			var rise := Vector2(0,6)
			panel([corner,near,near+rise,corner+rise],Color("#a07a46" if s<0 else "#714b28"))
			panel([corner,near,near+rise*.42,corner+rise*.42],Color("#c09454" if s<0 else "#916335"))
			draw_line(corner+Vector2(0,.6),near+Vector2(0,.6),Color("#f5d894"),.45)
			for k in [3,24]:
				var pin := Vector2(k*s,18.-k*.5)
				draw_circle(pin,.61,INK)
				draw_circle(pin,.31,Color("#daba79"))

class Bench extends Node2D:
	func _draw() -> void:
		var ink := Color("#18150d")
		draw_set_transform(Vector2.ZERO,.12)
		# Rear legs, stretchers, brass pegs and shorter front apron.
		for x in [-7,10]:
			draw_line(Vector2(x,-2),Vector2(x+2,15),ink,3.3)
			draw_line(Vector2(x,-2),Vector2(x+2,14.6),Color("#684327"),2.)
		draw_line(Vector2(-8,18),Vector2(11,18),ink,2.)
		draw_line(Vector2(-8,18),Vector2(11,18),Color("#976332"),1.)
		for x in [-9,9]:
			var foot := Vector2(x,6)
			draw_line(foot,foot+Vector2(2,18),ink,3.8)
			draw_line(foot,foot+Vector2(2,17.6),Color("#906435"),2.4)
			draw_line(foot+Vector2(-.8,1),foot+Vector2(1,17),Color("#d49c59"),.34)
		draw_rect(Rect2(-11,5,22,6),ink)
		draw_rect(Rect2(-10,6,20,4),Color("#74502d"))
		draw_rect(Rect2(-12,4,24,4),ink)
		draw_rect(Rect2(-11.5,4,23,3.3),Color("#dbab63"))
		var top := PackedVector2Array([Vector2(-12,5),Vector2(-8,-5),Vector2(12,-5),Vector2(11.5,5),Vector2(-12,5)])
		draw_colored_polygon(top,Color("#ae804c"))
		draw_polyline(top,ink,.65)
		draw_line(Vector2(-11,5.6),Vector2(11,5.6),Color("#f5d69c"),.42)
		for x in [-9,9]:
			draw_circle(Vector2(x,8.7),.61,ink)
			draw_circle(Vector2(x,8.6),.32,Color("#cdab69"))
		for y in [-2,1]:
			draw_line(Vector2(-9,y),Vector2(11,y),Color("#805631"),.23)
		for x in [-6,6]:
			draw_rect(Rect2(x-2.8,-1.7,5.6,4.6),ink)
			draw_rect(Rect2(x-2.4,-1.3,4.8,3.5),Color("#52442c"))
			draw_line(Vector2(x-2.3,2),Vector2(x+2.3,2),Color("#c79753"),.27)
