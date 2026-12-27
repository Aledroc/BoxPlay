extends RefCounted
## Civilian evacuation route record: read the fictional map, then stay by the
## abandoned post while the archive records it. No mandatory task dependency.
const ATLAS:=preload("res://assets/lobby/vn12_reference_props.png")
const EARTH:=preload("res://assets/missions/side_camp_earth.svg")
const LAMP_IDLE:=preload("res://assets/missions/support_lantern_idle.svg")
const LAMP_DONE:=preload("res://assets/missions/support_lantern_checked.svg")
const WAIT:=10.0
const RADIUS:=42.0
var world:Node
var id:=""
var title:=""
var bonus_xp:=0
var zone:=Vector2.ZERO
var map_pos:=Vector2.ZERO
var radio_pos:=Vector2.ZERO
var lamp:Sprite2D
var elapsed:=0.0
var stage:=0
var done:=false
var state:Dictionary={}

func setup(owner:Node,entry:Dictionary)->void:
	world=owner;id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos)
	var dirt:=Sprite2D.new();dirt.texture=EARTH;dirt.position=zone+Vector2(0,5);dirt.scale=Vector2.ONE*(278./EARTH.get_width());dirt.modulate.a=.43;dirt.z_index=-1;world.add_child(dirt)
	# Reuse the exact silhouettes, proportions and art from the firebase.
	_prop(_atlas(Rect2(91,22,200,375)),zone+Vector2(-87,-14),76.,"tower",Vector2(48,26))
	_prop(_atlas(Rect2(419,436,258,284)),zone+Vector2(14,-31),64.,"board",Vector2(42,16))
	_prop(_atlas(Rect2(732,867,336,96)),zone+Vector2(77,-41),100.,"sandbags",Vector2(78,14))
	_prop(_atlas(Rect2(747,457,293,263)),zone+Vector2(-16,46),79.,"map_table",Vector2(60,22))
	_prop(_atlas(Rect2(82,445,226,267)),zone+Vector2(91,29),58.,"radio",Vector2(42,21))
	_prop(_atlas(Rect2(55,775,276,256)),zone+Vector2(-108,56),49.,"crates",Vector2(34,20))
	lamp=_prop(LAMP_IDLE,zone+Vector2(135,44),30.,"samples")
	map_pos=zone+Vector2(-16,83);radio_pos=zone+Vector2(91,66)
	_update_art()

func _atlas(region:Rect2)->AtlasTexture:
	var art:=AtlasTexture.new();art.atlas=ATLAS;art.region=region;art.filter_clip=true;return art

func _prop(tex:Texture2D,foot:Vector2,width:float,kind:String,footprint:=Vector2.ZERO)->Sprite2D:
	# Root is the ground point, so the existing world Y-sort works as the
	# player walks past furniture instead of sorting by the roof centre.
	var root:=StaticBody2D.new();root.name="Waypost_"+kind;root.position=foot;root.collision_layer=1 if footprint!=Vector2.ZERO else 0;root.collision_mask=0;world.add_child(root)
	if footprint!=Vector2.ZERO:
		var shape:=RectangleShape2D.new();shape.size=footprint
		var collider:=CollisionShape2D.new();collider.shape=shape;collider.position=Vector2(0,-footprint.y*.5);root.add_child(collider)
	var sprite:=Sprite2D.new();sprite.texture=tex;sprite.scale=Vector2.ONE*(width/tex.get_width());sprite.offset.y=-tex.get_height()*.5;sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(sprite);GameGroundShadow.attach(root,sprite,kind,-2)
	return sprite

func field_terminal_offer()->Dictionary:
	if done or stage!=0:return {}
	return {"key":"waypost_route","kind":"map","pos":map_pos,"title":"ПУТЕВОЙ ПОСТ / ЗАПИСЬ ГРАЖДАНСКОГО МАРШРУТА","stage":0}

func confirm_field_terminal(key:String)->bool:
	if key!="waypost_route" or field_terminal_offer().is_empty():return false
	stage=1;world._notify("ПУТЕВОЙ ПОСТ: сверка завершена. Дождитесь записи у радиостола.");_update_art();return true

func tick(delta:float)->void:
	if done or world._is_lan_client():return
	if stage==0:
		if not world.field_terminal_enabled() and world._any_player_near_pos(map_pos,RADIUS):confirm_field_terminal("waypost_route")
		return
	if not world._any_player_near_pos(radio_pos,RADIUS):return
	elapsed=minf(WAIT,elapsed+delta)
	if elapsed>=WAIT:
		stage=2;done=true;world._notify("ПУТЕВОЙ ПОСТ: маршрут записан · +%d XP при эвакуации"%bonus_xp)
	_update_art()

func _update_art()->void:
	if not is_instance_valid(lamp):return
	lamp.texture=LAMP_DONE if done else LAMP_IDLE
	# Soft, bounded pulse only during the actual recording; completed lamp
	# stays lit with the authored native checked sprite.
	lamp.modulate=Color.WHITE if stage!=1 else Color.WHITE.lerp(Color(1.0,1.14,.91),.5+.5*sin(elapsed*TAU*.8))

func progress()->float:
	return 0. if stage==0 else .30+.70*elapsed/WAIT
func status()->String:
	if done:return "ГОТОВО"
	if stage==0:return "E · СВЕРИТЬ КАРТУ" if world.field_terminal_enabled() else "СВЕРИТЬ КАРТУ"
	return "ЗАПИСЬ %d%%"%roundi(elapsed/WAIT*100.)
func pin()->Vector2:return map_pos if stage==0 else radio_pos
func map_label()->String:return "ПУТЕВОЙ ПОСТ"
func ring_label(_point:Vector2)->String:return "КАРТА" if stage==0 else "ЗАПИСЬ"
func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if not done:
		var p:=pin();result.append(Vector4(p.x,p.y,RADIUS,0. if stage==0 else elapsed/WAIT))
	return result
func wire_size()->int:return 2
func pack()->PackedByteArray:return PackedByteArray([stage,roundi(elapsed/WAIT*255.)])
func unpack(b:PackedByteArray)->void:
	if b.size()!=2:return
	stage=clampi(b[0],0,2);done=stage==2;elapsed=WAIT if done else float(b[1])*WAIT/255.;_update_art()
