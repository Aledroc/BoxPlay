extends Node2D
## Standalone costume art gallery, no live character pool or game rules.
const Native=preload("res://assets/characters/enemy_reference_rig.gd")
const Resident=preload("res://assets/characters/resident_study/worker_rig.gd")
class DummyActor extends Node2D:
 var is_dead:bool=false
var rigs:Array[Native]=[]
func _ready()->void:
 var frames:=load("res://assets/characters/zombie_frames.tres") as SpriteFrames
 var den:=maxf(1.,float(frames.get_frame_texture(&"stand_2",0).get_width())/160.)
 for dir in 8:
  var actor:=DummyActor.new();actor.position=Vector2(45.+float(dir%4)*47.,44.+float(dir/4)*60.);add_child(actor)
  var carrier:=Node2D.new();actor.add_child(carrier)
  var rig:=Resident.new();carrier.add_child(rig)
  rig.configure("zombie",Vector2.ONE*.5/den,Vector2(-88,-108)*den);rig.disable_hit_zones()
  var f:=Vector2.from_angle(PI*.25*dir)
  for n in 40:rig.update_pose(dir,f,Vector2.ZERO,false,false,.035,Color.WHITE)
  rigs.append(rig)
 queue_redraw()
func _draw()->void:
 draw_rect(Rect2(10,4,221,167),Color("#70784b"))
 for i in 8:
  var center:=Vector2(45.+float(i%4)*47.,52.+float(i/4)*60.)
  draw_set_transform(center,0.,Vector2(1.,.32))
  draw_circle(Vector2.ZERO,11.,Color("#525936"))
 draw_set_transform(Vector2.ZERO)
