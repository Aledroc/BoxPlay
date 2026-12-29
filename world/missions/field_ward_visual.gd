extends Node2D
# Readable stylized ground markers for imaginary game status fields.
# Redraw only on state changes; no per-frame particles or physics objects.
var kind:=""
var radius:=0.
var charges:=0
var active:=false
var marked:=false
var _pulse:=0.
var _pulse_tween:Tween
func _set_pulse(v:float)->void:
 _pulse=v
 queue_redraw()
func configure(k:String,r:float,count:int,on:bool,highlight:bool)->void:
 if kind==k and radius==r and charges==count and active==on and marked==highlight:return
 if kind==k and charges>count and is_inside_tree():
  if is_instance_valid(_pulse_tween):_pulse_tween.kill()
  _pulse=1.
  _pulse_tween=create_tween();_pulse_tween.tween_method(_set_pulse,1.,0.,.32)
 kind=k;radius=r;charges=count;active=on;marked=highlight
 queue_redraw()
func _draw()->void:
 var col:=Color("#ceb078") if kind=="field_lotus" else Color("#81b7aa")
 if _pulse>0. and kind!="field_stasis":
  for i in 5:
   var direction:=Vector2.from_angle(TAU*i/5.)
   var center:=direction*(9.+(1.-_pulse)*13.)
   draw_colored_polygon(PackedVector2Array([center-direction*5.,center+direction.orthogonal()*3.,center+direction*4.,center-direction.orthogonal()*3.]),Color(col,_pulse*.7))
 if not active or charges<=0:return
 if kind=="field_stasis":
  # The physical illustration is the contact cue; no magic ground ring.
  return
 # Small irregular ink marks, offset inside the ground area instead of
 # a solid high-contrast circle. They remain behind the game actors.
 for i in 12:
  var direction:=Vector2.from_angle(TAU*float(i)/12.)
  var pos:=direction*radius
  var tangent:=direction.orthogonal()
  var tip:=pos-direction*5.
  draw_colored_polygon(PackedVector2Array([pos+tangent*4.,tip,pos-tangent*4.,pos+direction*2.]),Color(col,.72 if marked else .44))
  draw_polyline(PackedVector2Array([pos+tangent*4.,tip,pos-tangent*4.]),Color("#2b3328"),1.1,true)
 for i in charges:
  var x:float=(float(i)-float(charges-1)*.5)*7.
  var c:=Vector2(x,10.)
  draw_colored_polygon(PackedVector2Array([c+Vector2(0,-3),c+Vector2(3,0),c+Vector2(0,3),c+Vector2(-3,0)]),col)
