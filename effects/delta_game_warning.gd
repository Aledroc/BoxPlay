extends Node2D
# Presentation only: clearly distinct game cues, no collision or damage.
# Support/command are deliberately compact badges rather than huge circles.
const KINDS:Array[String]=["action","tree","trap","gong","support","command"]
const RADIUS:Dictionary={"action":30.,"tree":36.,"trap":30.,"gong":50.,"support":0.,"command":0.}
const TINT:Dictionary={"action":Color("#d0bd83"),"tree":Color("#b0bb83"),"trap":Color("#cba068"),"gong":Color("#d78057"),"support":Color("#91b4a0"),"command":Color("#d5c18b")}
const TITLE:Dictionary={"action":"УДАР","tree":"ВЕТВИ","trap":"ЗОНА","gong":"ГОНГ","support":"ПОДДЕРЖКА","command":"ПРИКАЗ"}
var duration:=1.
var left:=1.
var kind:=""
var cue_token:=0
var cancelled:=false
static var _cached_label:StyleBoxFlat
func configure(seconds:float,marker:String)->void:
 duration=maxf(.1,seconds);left=duration;kind=marker;z_index=4
func cancel()->void:
 cancelled=true;left=minf(left,.18);queue_redraw()
func _process(delta:float)->void:
 left-=delta
 if left<=0.:queue_free();return
 queue_redraw()
func _label_at(text:String,pos:Vector2,color:Color)->void:
 var font:Font=VietnamTheme.FONT_BOLD
 var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1.,10).x
 var base:=pos-Vector2(width*.5,0.)
 draw_style_box(_label_style(),Rect2(base-Vector2(3,10),Vector2(width+6,13)))
 draw_string(font,base,text,HORIZONTAL_ALIGNMENT_LEFT,-1,10,color)
static func _label_style()->StyleBoxFlat:
 if _cached_label:return _cached_label
 var s:=StyleBoxFlat.new();s.bg_color=Color("#25291f",.88);s.border_color=Color("#7e7657",.72);s.set_border_width_all(1);_cached_label=s;return s
func _glyph(pos:Vector2,color:Color)->void:
 var background:=PackedVector2Array([pos+Vector2(-7,-6),pos+Vector2(7,-6),pos+Vector2(9,0),pos+Vector2(7,6),pos+Vector2(-7,6),pos+Vector2(-9,0)])
 draw_colored_polygon(background,Color("#282b21",.92));draw_polyline(PackedVector2Array([background[0],background[1],background[2],background[3],background[4],background[5],background[0]]),color,1.1,true)
 match kind:
  "tree":
   draw_colored_polygon(PackedVector2Array([pos+Vector2(-5,2),pos+Vector2(-1,-4),pos+Vector2(5,-3),pos+Vector2(2,2)]),color)
   draw_line(pos+Vector2(-4,4),pos+Vector2(4,-3),Color("#443c2e"),1.1,true)
  "trap":
   for x in [-3,1]:
    for y in [-3,1]:
     if x==y:draw_rect(Rect2(pos+Vector2(x,y),Vector2(3,3)),color)
   draw_rect(Rect2(pos-Vector2(4,4),Vector2(8,8)),color,false,1.)
  "gong":
   draw_polyline(PackedVector2Array([pos+Vector2(-4,1),pos+Vector2(-1,-4),pos+Vector2(4,-2),pos+Vector2(4,2),pos+Vector2(-2,4),pos+Vector2(-4,1)]),color,1.5,true)
   draw_circle(pos,1.5,color)
  "support":
   draw_line(pos+Vector2(-4,0),pos+Vector2(4,0),color,2.,true);draw_line(pos+Vector2(0,-4),pos+Vector2(0,4),color,2.,true)
  "command":
   draw_polyline(PackedVector2Array([pos+Vector2(-4,2),pos+Vector2(0,-2),pos+Vector2(4,2)]),color,1.6,true)
   draw_polyline(PackedVector2Array([pos+Vector2(-4,-2),pos+Vector2(0,-6),pos+Vector2(4,-2)]),color,1.3,true)
  _:
   draw_colored_polygon(PackedVector2Array([pos+Vector2(0,-4),pos+Vector2(4,0),pos+Vector2(0,4),pos+Vector2(-4,0)]),color)
func _draw()->void:
 if not KINDS.has(kind):return
 var radius:float=RADIUS[kind];var color:Color=TINT[kind];var progress:=clampf(1.-left/duration,0.,1.)
 var fade:=clampf(left/.18,0.,1.) if cancelled else 1.
 if radius>0.:
  for i in 12:
   var angle:=float(i)*TAU/12.-PI*.5
   var tint:=Color(color,(.82 if float(i)/12.<progress else .38)*fade)
   if kind=="trap" and i%3==0:
    var edge:=Vector2.from_angle(angle)*radius
    var tang:=Vector2.from_angle(angle).orthogonal()*4.
    draw_line(edge-tang,edge+tang,tint,1.5,true)
    draw_line(edge,edge-Vector2.from_angle(angle)*4.,tint,1.5,true)
   else:draw_arc(Vector2.ZERO,radius,angle,angle+(.28 if kind=="gong" else .18),5,tint,1.35,true)
  _glyph(Vector2.ZERO,Color(color,.9*fade))
  var label:String=TITLE[kind]
  if kind=="tree":
   label="ПОДЪЁМ" if progress<.30 else ("ВЕТВИ" if progress<.68 else "СПУСК")
  elif kind=="gong":
   var beat:=clampi(floori(progress*3.),0,2)
   label="ГОНГ %d/3"%(beat+1)
   for i in 3:
    draw_rect(Rect2(Vector2(-9.+float(i)*7.,9.),Vector2(5.,2.8)),Color(color,(.95 if i<=beat else .25)*fade))
  _label_at(label,Vector2(0,radius+15.),Color(color,.92*fade))
 else:
  var y:=-52.
  _glyph(Vector2(0,y),Color(color,.9*fade))
  draw_line(Vector2(-9,y+8),Vector2(9,y+8),Color("#39392d",.9),2.)
  draw_line(Vector2(-9,y+8),Vector2(-9+18.*progress,y+8),Color(color,.95*fade),2.)
  _label_at(TITLE[kind],Vector2(0,y-10.),Color(color,.92*fade))
