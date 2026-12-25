extends Node2D
## Decorative faceted illustrated rotor, not a physical model.
const MASK:Shader=preload("res://assets/missions/heli_rotor_mask.gdshader")
var angle:=0.
func _ready()->void:
 var sprite:=get_parent() as Sprite2D
 if sprite and sprite.texture and sprite.texture.get_width()==512:
  # Native new sprites contain no baked main blades.
  position=Vector2(0,-86);scale=Vector2.ONE*.5
 elif sprite:
  var mat:=ShaderMaterial.new();mat.shader=MASK;sprite.material=mat
  position=Vector2(-108.,-191.)
 z_index=1
func _process(delta:float)->void:
 angle=fposmod(angle+delta*15.,TAU);queue_redraw()
func _draw()->void:
 for trail in range(2):
  var offset:=float(trail+1)*.18
  var axis:=Vector2(cos(angle-offset),sin(angle-offset)*.38)
  draw_line(-axis*350.,axis*350.,Color(.82,.78,.62,.09-float(trail)*.025),20.,true)
 for side in [-1.,1.]:
  var a:=angle+(PI if side<0. else 0.)
  var axis:=Vector2(cos(a),sin(a)*.38)
  var tangent:=Vector2(-sin(a),cos(a)*.38)
  var p:=PackedVector2Array([axis*30.+tangent*12.,axis*350.+tangent*25.,axis*382.-tangent*14.,axis*35.-tangent*15.])
  draw_colored_polygon(p,Color("#d3bd8f"))
  draw_polyline(PackedVector2Array([p[0],p[1],p[2],p[3],p[0]]),Color("#201f19"),10.,true)
  draw_line(axis*47.-tangent*10.,axis*360.-tangent*9.,Color("#766e50"),13.,true)
