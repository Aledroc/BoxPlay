extends Node2D
var duration:=1.
var left:=1.
var kind:=""
func configure(seconds:float,marker:String)->void:
 duration=maxf(.1,seconds);left=duration;kind=marker;z_index=0
func _process(delta:float)->void:
 left-=delta
 if left<=0.:queue_free();return
 queue_redraw()
func _draw()->void:
 var radius:=50. if kind=="gong" else 36.
 var color:=Color("#c87948") if kind=="gong" else Color("#c2ad73")
 var progress:=clampf(1.-left/duration,0.,1.)
 # Broken hand-painted-style dashes instead of a large glowing yellow ring.
 for i in 12:
  var angle:=float(i)*TAU/12.-PI*.5
  var tint:=Color(color,.78 if float(i)/12.<progress else .32)
  draw_arc(Vector2.ZERO,radius,angle,angle+.20,5,tint,1.35,true)
  if i%3==0:
   var edge:=Vector2.from_angle(angle)*radius
   var inner:=Vector2.from_angle(angle)*(radius-4.)
   draw_line(inner,edge,Color(color,.72),1.65,true)
 var marker:=PackedVector2Array([Vector2(0,-7),Vector2(5,-2),Vector2(0,3),Vector2(-5,-2)])
 draw_colored_polygon(marker,Color("#302c21",.86));draw_polyline(PackedVector2Array([marker[0],marker[1],marker[2],marker[3],marker[0]]),Color(color,.9),1.2,true)
