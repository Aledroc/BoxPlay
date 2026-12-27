extends Control
## Compact, original six-sector field radio selector. Presentation only.
const FONT:=preload("res://assets/fonts/field/IBMPlexSans-Bold.ttf")
const COMMANDS: Array[String]=["Сюда","Подожди","Нужна помощь","Нужны припасы","Спасибо","Принято"]
const LABELS: Array[String]=["СЮДА","ЖДИ","ПОМОЩЬ","ПРИПАСЫ","СПАСИБО","ПРИНЯТО"]
const MINT:=Color("a7c39d")
const CREAM:=Color("eee3bd")
const GOLD:=Color("dcbd79")
const DARK:=Color("182019")
const OUTER:=94.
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

func _sector(i:int)->PackedVector2Array:
 var a:float=-PI*.5+float(i)*TAU/6.
 var half:=TAU/12.-.035
 var out:=PackedVector2Array()
 for j in 9:
  var theta:=a-half+2.*half*float(j)/8.
  out.append(center+Vector2.from_angle(theta)*OUTER)
 for j in range(8,-1,-1):
  var theta:=a-half+2.*half*float(j)/8.
  out.append(center+Vector2.from_angle(theta)*INNER)
 return out

func _center_text(point:Vector2,caption:String,font_size:int,color:Color)->void:
 var width:=FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
 draw_string(FONT,point+Vector2(-width*.5,4.),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _draw()->void:
 if not visible:return
 for i in COMMANDS.size():
  var poly:=_sector(i)
  draw_colored_polygon(poly,Color("3a4931") if i==selected else Color(DARK,.94))
  var contour:=poly.duplicate();contour.append(poly[0])
  draw_polyline(contour,GOLD if i==selected else Color("69775d"),1.8,true)
  var direction:=Vector2.from_angle(-PI*.5+float(i)*TAU/6.)
  _center_text(center+direction*61.,LABELS[i],10,CREAM if i==selected else MINT)
 draw_circle(center,INNER-3.,DARK)
 draw_arc(center,INNER-3.,0.,TAU,32,GOLD if selected>=0 else MINT,1.3,true)
 _center_text(center,"РАДИО",9,CREAM)
 var hint:=center+Vector2(0,OUTER+7.)
 draw_rect(Rect2(hint-Vector2(53,6),Vector2(106,14)),Color(DARK,.86))
 _center_text(hint,"ОТПУСТИТЕ СКМ",9,MINT)
