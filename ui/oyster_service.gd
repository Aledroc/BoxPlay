extends Node2D
## Close-up at the bar, in the same private viewport as the seated guests.
const ORIGIN := Vector2(260,0)
const INK := Color("#171711")
const GOLD := Color("#efbd6e")
const POUR := preload("res://world/rooms/oyster_party_rules.gd").POUR_SECONDS
var stage
var rig
var pitcher := Pitcher.new()
var mug:Node2D
var stream := Line2D.new()
var shine := Line2D.new()
var previous := -1
var flowing := false
var server:Node2D

func setup(view,glass:Node2D) -> void:
	stage = view
	stage.room.add_child(self)
	position = ORIGIN
	stage.room._add_npc("Server","oyster_counter",2,130,-130,false)
	server = stage.room.get_node("Server")
	server.z_index = 20
	rig = stage.room.npc_rigs.back()
	var counter := Counter.new()
	add_child(counter)
	counter.z_index = 100
	add_child(pitcher)
	pitcher.z_index = 901
	mug = glass
	add_child(mug)
	mug.z_index = 903
	mug.scale = Vector2.ONE*1.35
	for line in [stream,shine]:
		add_child(line)
		line.z_index = 904
		line.joint_mode = Line2D.LINE_JOINT_ROUND
	stream.width = .9
	stream.default_color = Color("#d58729")
	shine.width = .25
	shine.default_color = Color("#ffdf88")
	shine.position.x = -.16
	present(0,0.)

func present(index:int,t:float) -> void:
	show()
	server.show()
	stream.default_color = mug.liquid
	if previous!=index:
		previous = index
		flowing = false
	stage.camera.position = ORIGIN+Vector2(-1,-20)
	stage.camera.zoom = Vector2.ONE*(13.1+.45*sin(t*PI))
	var tilt := smoothstep(.03,.25,t)-smoothstep(.72,.93,t)
	var slide := smoothstep(.79,1.,t)
	pitcher.position = Vector2(-14,-14).lerp(Vector2(-10,-21),tilt)
	pitcher.rotation = .68*tilt
	mug.position = Vector2(6*(1.-smoothstep(0.,.20,t))+slide*8,-8+slide*4)
	mug.level = smoothstep(.23,.77,t)
	mug.queue_redraw()
	var grip := pitcher.global_position
	stage.position_arm(rig,"left",ORIGIN+Vector2(-10,-11-tilt),grip,900)
	stage.position_arm(rig,"right",ORIGIN+Vector2(10,-10),mug.global_position+Vector2(4,-3.6),902)
	rig.get_part("head").rotation = -.065*tilt+.09*slide
	var lip := pitcher.transform*Vector2(8,-5)
	var end := mug.position-Vector2(0,6.75*mug.level+.6)
	var length := smoothstep(.18,.25,t)-smoothstep(.71,.78,t)
	var points := PackedVector2Array()
	for i in 12:
		var u := float(i)/11.
		if t<.5:u *= length
		else:u = 1.-(1.-u)*length
		points.append(Vector2(lerpf(lip.x,end.x,u)+.65*sin(PI*u),lerpf(lip.y,end.y,u*u)))
	for line in [stream,shine]:
		line.visible = length>.01
		line.points = points
	if not flowing and length>.5:
		stage.sound("pour")
		flowing = true

func leave() -> void:
	server.hide()
	hide()
	stage.camera.position = stage.CENTER+Vector2(0,3)
	stage.camera.zoom = Vector2.ONE*6.2

func _draw() -> void:
	draw_rect(Rect2(-60,-52,120,64),Color("#353c2e"))
	for i in range(-6,7):
		draw_line(Vector2(i*9,-45),Vector2(i*9,-5),Color("#262a20"),.48)
	for s in [-1,1]:
		for y in [-27,-15]:
			for i in 5:
				var p := Vector2(s*(13+i*5),y)
				var h := 5.4+float(i%3)*.65
				var tint:Color = [Color("#8b542f"),Color("#456254"),Color("#777039")][(i+y+30)%3]
				draw_line(p,p+Vector2(0,-h),INK,1.9)
				draw_line(p,p+Vector2(0,-h+.3),tint,1.1)
				draw_rect(Rect2(p-Vector2(1.7,h-1.6),Vector2(3.4,h-1.6)),INK)
				draw_rect(Rect2(p-Vector2(1.25,h-2),Vector2(2.5,h-2.4)),tint)
				draw_rect(Rect2(p-Vector2(1.15,2.7),Vector2(2.3,1.7)),Color("#c1ab77"))
				draw_line(p-Vector2(.6,h-1.6),p+Vector2(.6,-h+1.6),GOLD,.25)
			draw_rect(Rect2(10 if s>0 else -38,y,28,2.3),INK)
			draw_rect(Rect2(10 if s>0 else -38,y+.35,28,1.),Color("#92663e"))

class Counter extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(-50,-11,100,20),INK)
		draw_rect(Rect2(-50,-10.5,100,6.8),Color("#ad8050"))
		draw_rect(Rect2(-50,-3,100,1.6),Color("#754626"))
		draw_line(Vector2(-50,-3.95),Vector2(50,-3.95),GOLD,.42)
		for i in range(-4,5):
			draw_line(Vector2(i*12,-10.5),Vector2(i*12+1,-4),Color("#71492c"),.21)
			draw_line(Vector2(i*12+3,-6),Vector2(i*12+7,-6),Color("#ce9e5e"),.24)

class Pitcher extends Node2D:
	func _draw() -> void:
		draw_arc(Vector2(1,0),2.6,PI*.45,PI*1.55,15,INK,1.65)
		draw_arc(Vector2(1,0),2.6,PI*.45,PI*1.55,15,GOLD,.64)
		var outline := PackedVector2Array([Vector2(1,-5),Vector2(8,-5),Vector2(6.6,-2.8),Vector2(7,3.8),Vector2(6.5,4.7),Vector2(1,4.7),Vector2(.4,4),Vector2(1,-5)])
		draw_colored_polygon(outline,Color("#a05c2d"))
		draw_polyline(outline,INK,.54)
		draw_rect(Rect2(1.35,-3.6,1.35,7.6),Color("#cc8842"))
		draw_line(Vector2(1,-4.42),Vector2(7.5,-4.42),GOLD,.59)
		draw_line(Vector2(.8,3.6),Vector2(6.8,3.6),GOLD,.75)
		draw_circle(Vector2(4.4,0),1.75,INK)
		draw_circle(Vector2(4.4,0),1.37,Color("#224252"))
		for i in [-1,0,1]:
			draw_line(Vector2(4.4,.8),Vector2(4.4+i*.85,-.68),GOLD,.34)
