extends Node2D
## Bounded, stylized ground-level air ripples and dust. No physical effects.
var strength:=0.
var age:=0.
var night:=0.
func present(center:Vector2,amount:float,darkness:float=0.)->void:
 global_position=center;strength=clampf(amount,0.,1.);night=darkness;visible=strength>.02
func _process(delta:float)->void:
 if not visible:return
 age+=delta;queue_redraw()
func _draw()->void:
 if strength<=.02:return
 for i in range(5):
  var t:=fposmod(age*.95+float(i)/5.,1.)
  var r:=lerpf(21.,165.,t)
  var fade:=sin(t*PI)*strength
  var start:=float(i)*1.69+age*.24
  var pts:=PackedVector2Array()
  for k in range(17):
   var a:=start+float(k)/16.*1.42
   pts.append(Vector2(cos(a)*r,sin(a)*r*.58))
  draw_polyline(pts,Color(.93,.87,.66,.20*fade).lerp(Color(.60,.78,.91,.15*fade),night),1.6,true)
 for i in range(12):
  var t:=fposmod(age*.62+float(i)*.27,1.)
  var a:=float(i)*2.399
  var pos:=Vector2(cos(a),sin(a)*.58)*lerpf(18.,145.,t)
  var fade:=sin(t*PI)*strength
  draw_circle(pos,lerpf(1.5,4.,t),Color(.80,.67,.40,.22*fade).lerp(Color(.56,.64,.65,.16*fade),night))
