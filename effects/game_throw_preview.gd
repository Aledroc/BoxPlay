extends Node2D
## Native-style dashed arcade arc and ground marker: only during local hold.
var start:=Vector2.ZERO
var destination:=Vector2.ZERO
var charge:=0.
func show_path(from:Vector2,to:Vector2,amount:float)->void:
 start=to_local(from);destination=to_local(to);charge=amount
 show();queue_redraw()
func _ready()->void:
 z_index=10;hide()
func _draw()->void:
 var height:=clampf(start.distance_to(destination)*.24,8.,48.)
 var color:=Color("#d9c696");color.a=.84
 for i in range(1,16):
  var t:=float(i)/16.
  var p:=start.lerp(destination,t)-Vector2(0.,sin(PI*t)*height)
  draw_circle(p,1.8,color,true,-1.,true)
 draw_set_transform(destination,0.,Vector2(1.,.55))
 draw_arc(Vector2.ZERO,11.,0.,TAU,32,Color(.88,.77,.53,.78),1.5,true)
 draw_circle(Vector2.ZERO,2.,color,true,-1.,true)
 draw_set_transform(Vector2.ZERO)
 var meter:=Rect2(start+Vector2(-19.,-47.),Vector2(38.,4.))
 draw_rect(meter,Color(.1,.13,.09,.85));draw_rect(Rect2(meter.position,Vector2(meter.size.x*charge,meter.size.y)),color)
