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
 var color:=Color("#e6bc76") if kind=="gong" else Color("#bcaa73")
 draw_circle(Vector2.ZERO,radius,Color(color,.12))
 draw_arc(Vector2.ZERO,radius,0.,TAU,36,Color(color,.65),1.7,true)
 draw_arc(Vector2.ZERO,radius-3.,-PI*.5,-PI*.5+TAU*(1.-left/duration),36,color,2.4,true)
