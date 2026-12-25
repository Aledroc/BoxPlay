extends RefCounted
## Purely fictional optional camp supplies. The server owns every mark.
const CHEST_ART:Array[Texture2D]=[
	preload("res://assets/missions/side_cache_closed.svg"),
	preload("res://assets/missions/side_cache_half.svg"),
	preload("res://assets/missions/side_cache_open.svg")]
const PARCEL_ART:=preload("res://assets/missions/side_cache_parcel.svg")
const OPEN_TIME:=4.0
const OPEN_RADIUS:=48.0
const PICK_RADIUS:=26.0
var id:=""
var title:=""
var bonus_xp:=0
var zone:=Vector2.ZERO
var points:Array[Vector2]=[]
var flags:=0
var elapsed:=0.0
var done:=false
var chest:Sprite2D
var parcels:Array[Sprite2D]=[]
var world:Node

static func supports(kind:String)->bool:
	return kind=="side_cache"

func setup(owner:Node,entry:Dictionary)->void:
	world=owner
	id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp)
	zone=Vector2(entry.pos)
	points=[zone+Vector2(-53.,32.),zone+Vector2(53.,32.)]
	chest=_sprite(CHEST_ART[0],zone,0.30)
	for point in points:parcels.append(_sprite(PARCEL_ART,point,0.19))
	_update_art()

func _sprite(tex:Texture2D,point:Vector2,sc:float)->Sprite2D:
	var sprite:=Sprite2D.new()
	sprite.texture=tex;sprite.scale=Vector2(sc,sc);sprite.position=point
	sprite.z_index=2
	world.add_child(sprite)
	GameGroundShadow.attach(sprite,sprite,"samples",-2)
	return sprite

func tick(delta:float)->void:
	if done or world._is_lan_client():return
	if not flags&1:
		if world._any_player_near_pos(zone,OPEN_RADIUS):
			elapsed=minf(OPEN_TIME,elapsed+delta)
			if elapsed>=OPEN_TIME:
				flags|=1
				world._notify("ПОБОЧНАЯ ЦЕЛЬ: найдены два пакета снабжения")
	else:
		for i in points.size():
			var bit:=2<<i
			if not flags&bit and world._any_player_near_pos(points[i],PICK_RADIUS):
				flags|=bit
		if flags&6==6:
			done=true
			world._notify("ПОБОЧНАЯ ЦЕЛЬ: снабжение найдено · +%d XP при эвакуации"%bonus_xp)
	_update_art()

func _update_art()->void:
	if not is_instance_valid(chest):return
	chest.texture=CHEST_ART[2 if flags&1 else (1 if elapsed>=OPEN_TIME*.5 else 0)]
	for i in parcels.size():
		if is_instance_valid(parcels[i]):parcels[i].visible=bool(flags&1) and not bool(flags&(2<<i))

func count()->int:
	return int(bool(flags&2))+int(bool(flags&4))

func progress()->float:
	return .6*clampf(elapsed/OPEN_TIME,0.,1.)+.2*count()

func status()->String:
	if done:return "ГОТОВО"
	if flags&1:return "%d/2"%count()
	return "ОСМОТР %d%%"%roundi(elapsed/OPEN_TIME*100.)

func pin()->Vector2:
	if flags&1 and not done:
		for i in points.size():
			if not flags&(2<<i):return points[i]
	return zone

func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if done:return result
	if not flags&1:result.append(Vector4(zone.x,zone.y,OPEN_RADIUS,elapsed/OPEN_TIME))
	else:
		for i in points.size():
			if not flags&(2<<i):result.append(Vector4(points[i].x,points[i].y,PICK_RADIUS,0.0))
	return result

func map_label()->String:return "СХРОН"
func ring_label(_point:Vector2)->String:return title if not flags&1 else "ПАКЕТ"
func wire_size()->int:return 2

func pack()->PackedByteArray:
	return PackedByteArray([flags,roundi(clampf(elapsed/OPEN_TIME,0.,1.)*255.)])

func unpack(record:PackedByteArray)->void:
	if record.size()!=2:return
	flags=record[0];elapsed=float(record[1])*OPEN_TIME/255.
	done=flags&6==6
	_update_art()
