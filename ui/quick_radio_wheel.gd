extends Control
## Compact, original six-sector field radio selector. Presentation only.
const FONT:=VietnamTheme.FONT_BOLD
const DISPLAY:=VietnamTheme.FONT_DISPLAY
const RADIO_ICON:=preload("res://assets/stratagems/prc25.png")
const COMMANDS: Array[String]=["Сюда","Подожди","Нужна помощь","Нужны припасы","Спасибо","Принято"]
const LABELS: Array[String]=["СЮДА","ЖДИ","ПОМОЩЬ","ПРИПАСЫ","СПАСИБО","ПРИНЯТО"]
const MINT:=Color("a7c39d")
const CREAM:=Color("eee3bd")
const GOLD:=Color("dcbd79")
const DARK:=Color("182019")
const OUTER:=126.
const INNER:=27.
var center:=Vector2.ZERO
var selected:=-1
var _pointer_start:=Vector2.ZERO
var _moved:=false

func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 hide()

func open_at(pointer:Vector2)->void:
 var extent:=get_viewport_rect().size
 center=Vector2(clampf(pointer.x,OUTER+14.,maxf(OUTER+14.,extent.x-OUTER-14.)),clampf(pointer.y,OUTER+14.,maxf(OUTER+14.,extent.y-OUTER-14.)))
 _pointer_start=pointer
 selected=-1;_moved=false
 show();queue_redraw()

func select_pointer(pointer:Vector2)->void:
 if not visible:return
 if pointer.distance_to(_pointer_start)>8.:_moved=true
 var rel:=pointer-center
 var next:=-1
 if _moved and rel.length()>=INNER:
  next=posmod(roundi((rel.angle()+PI*.5)/(TAU/6.)),6)
 if next!=selected:selected=next;queue_redraw()

func close()->void:
 selected=-1;_moved=false;hide()

func _center_text(point:Vector2,caption:String,font_size:int,color:Color,font:Font=FONT)->void:
 var width:=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
 var pos:=point+Vector2(-width*.5,4.)
 draw_string_outline(font,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,2,Color("#101710"))
 draw_string(font,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _plate(point:Vector2,dimensions:Vector2,lit:bool)->void:
 var a:=point-dimensions*.5
 var b:=point+dimensions*.5
 var poly:=PackedVector2Array([a,Vector2(b.x-6,a.y),Vector2(b.x,a.y+6),b,Vector2(a.x+6,b.y),Vector2(a.x,b.y-6)])
 draw_colored_polygon(poly,Color("#475336") if lit else Color("#273221"))
 var contour:=poly.duplicate();contour.append(poly[0])
 draw_polyline(contour,Color("#101710"),3.2,true)
 draw_line(a+Vector2(2,2),a+Vector2(dimensions.x*.44,2),GOLD if lit else Color("#83825a"),1.7,true)
 draw_line(a+Vector2(2,3),a+Vector2(2,13),GOLD if lit else Color("#83825a"),1.7,true)
 if lit:
  draw_line(b-Vector2(2,2),b-Vector2(24,2),GOLD,1.8,true)

func _symbol(i:int,p:Vector2,c:Color)->void:
 var ink:=Color("#13190f")
 match i:
  0:
   var poly:=PackedVector2Array([p+Vector2(0,-7),p+Vector2(7,0),p+Vector2(0,7),p+Vector2(-7,0)])
   draw_colored_polygon(poly,ink);poly.append(poly[0]);draw_polyline(poly,c,1.6,true);draw_circle(p,2.,c)
  1:
   draw_rect(Rect2(p-Vector2(5,6),Vector2(3,12)),c);draw_rect(Rect2(p+Vector2(2,-6),Vector2(3,12)),c)
  2:
   draw_rect(Rect2(p-Vector2(6,2),Vector2(12,4)),c);draw_rect(Rect2(p-Vector2(2,6),Vector2(4,12)),c)
  3:
   var top:=PackedVector2Array([p+Vector2(-7,-3),p+Vector2(0,-7),p+Vector2(7,-3),p+Vector2(0,1)])
   draw_colored_polygon(top,c);draw_colored_polygon(PackedVector2Array([p+Vector2(-7,-3),p+Vector2(0,1),p+Vector2(0,7),p+Vector2(-7,3)]),Color("#8d8054"));draw_colored_polygon(PackedVector2Array([p+Vector2(0,1),p+Vector2(7,-3),p+Vector2(7,3),p+Vector2(0,7)]),Color("#51593b"))
  4:
   draw_colored_polygon(PackedVector2Array([p+Vector2(0,-2),p+Vector2(-4,-6),p+Vector2(-7,-3),p+Vector2(-7,1),p+Vector2(0,7),p+Vector2(7,1),p+Vector2(7,-3),p+Vector2(4,-6)]),c)
  5:draw_polyline(PackedVector2Array([p+Vector2(-6,0),p+Vector2(-2,5),p+Vector2(7,-5)]),c,2.4,true)

func _draw()->void:
 if not visible:return
 # The command surface uses the same dark ink, chamfered cards, warm highlights,
 # inventory radio artwork and type as the regular HUD. No opaque wheel.
 for i in COMMANDS.size():
  var direction:=Vector2.from_angle(-PI*.5+float(i)*TAU/6.)
  var point:=center+direction*79.
  var lit:=i==selected
  draw_line(center+direction*25.,center+direction*51.,GOLD if lit else Color("#525e46"),2. if lit else 1.,true)
  _plate(point,Vector2(88,36),lit)
  var c:=CREAM if lit else Color("#d3c59a")
  _symbol(i,point+Vector2(0,-7),c)
  _center_text(point+Vector2(0,9),LABELS[i],10,c)
 draw_texture_rect(RADIO_ICON,Rect2(center-Vector2(22,22),Vector2(44,44)),false)
 _center_text(center+Vector2(0,27),"РАДИО",10,CREAM,DISPLAY)
 var hint:=center+Vector2(0,108.)
 _plate(hint,Vector2(126,19),false)
 _center_text(hint,"ОТПУСТИТЕ СКМ",10,CREAM)
