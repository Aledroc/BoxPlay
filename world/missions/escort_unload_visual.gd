extends Node2D
# Decorative unloading animation; gameplay position and time are host-owned.
const CARGO:=preload("res://assets/missions/escort_cargo.png")
var target:=0.0
var fraction:=0.0
var arriving:=false
var drive_fraction:=0.0
var initialized:=false
var crates:Array[Sprite2D]=[]

func _ready()->void:
	top_level=true
	z_index=4
	for i in 2:
		var s:=Sprite2D.new()
		s.texture=CARGO
		s.scale=Vector2.ONE*((36.0 if i==0 else 31.0)/float(CARGO.get_width()))
		s.hide()
		add_child(s)
		crates.append(s)

func configure(road:float,unloading:bool,progress:float)->void:
	drive_fraction=clampf(road,0.0,1.0)
	arriving=unloading
	target=clampf(progress,0.0,1.0)
	if not initialized:
		fraction=target
		initialized=true
	_apply()

func _process(delta:float)->void:
	fraction=move_toward(fraction,target,delta*.9)
	_apply()
	queue_redraw()

func _apply()->void:
	var jeep:=get_parent() as Node2D
	if not is_instance_valid(jeep):
		return
	global_position=jeep.global_position
	for i in crates.size():
		var v:=clampf(fraction*2.0-float(i),0.0,1.0)
		crates[i].visible=arriving and (i==0 or fraction>=.5)
		crates[i].position=Vector2(-8,-20).lerp(Vector2(50,13+float(i)*17),smoothstep(0.,1.,v))
		crates[i].self_modulate.a=clampf(v*6.0,0.0,1.0)

func _draw()->void:
	if not initialized:
		return
	draw_rect(Rect2(-30,25,60,7),Color("#20241b"),true)
	draw_rect(Rect2(-28,27,56*(fraction if arriving else drive_fraction),3),Color("#a5b77b") if arriving else Color("#c7a86c"),true)
