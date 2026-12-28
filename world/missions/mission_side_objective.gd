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
const STOCK_CAPACITY:=2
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
var state:Dictionary={}
var site_index:=-1
# Bits 3 and 4 of the existing flags byte identify the actual surviving
# supplies. A client gets the count and route from the same authoritative
# record as completion, without waiting for the separate pickup replica.
var _replica_stock_mask:=0
var stock_left:int:
	get:
		var mask:=_stock_mask()
		return int(bool(mask&1))+int(bool(mask&2))

func _stock_mask()->int:
	if not done or not is_instance_valid(world):return 0
	if world._is_lan_client():return _replica_stock_mask
	var mask:=0
	var prefix:="side_cache:%d:"%site_index
	for crate in world._field_stashes:
		if not is_instance_valid(crate) or crate.is_queued_for_deletion() or not crate.is_available or not crate.visible:continue
		var key:=str(crate.get_meta("field_cache_site",""))
		if key==prefix+"0":mask|=1
		elif key==prefix+"1":mask|=2
	return mask

func stock_available()->bool:return stock_left>0

# Physical chest and two independent parcels: no generic sorting screen.
func field_terminal_offer()->Dictionary:return {}

func physical_offer(index:int)->Dictionary:
	if done or not world.field_terminal_enabled():return {}
	if index==0 and not flags&1 and not bool(state.get("cache_terminal_started",false)):
		return {"pos":zone,"radius":OPEN_RADIUS,"caption":"ОТКРЫТЬ СХРОН"}
	if index>=1 and index<=2 and flags&1 and not flags&(2<<(index-1)):
		return {"pos":points[index-1],"radius":PICK_RADIUS,"caption":"ЗАБРАТЬ ПАКЕТ %d/2"%(index)}
	return {}

func perform_physical(index:int,actor:PlayerEntity)->bool:
	if world._is_lan_client() or not is_instance_valid(actor):return false
	var offer:=physical_offer(index)
	if offer.is_empty() or actor.global_position.distance_to(Vector2(offer.pos))>float(offer.radius):return false
	if index==0:
		state["cache_terminal_started"]=true
		world._notify("СХРОН · ОТКРЫВАЕТСЯ")
	else:
		if not _recover_parcel(index-1):return false
		_finish_if_collected()
	_update_art()
	return true

# Finding a package completes the existing record. The real finite
# contents remain on that exact accessible point until a player needs them.
func _recover_parcel(index:int)->bool:
	if index<0 or index>=points.size() or flags&(2<<index):return false
	if not world._unlock_side_cache_supply(site_index,index,points[index]):return false
	flags|=2<<index
	world._notify("ПАКЕТ %d/2 · ПОЛЕВЫЕ ПРИПАСЫ НА МЕСТЕ"%(index+1))
	return true

func _finish_if_collected()->void:
	if done or flags&6!=6:return
	done=true
	world._notify("ПОБОЧНАЯ ЦЕЛЬ: снабжение найдено · +%d XP при эвакуации"%bonus_xp)

static func supports(kind:String)->bool:
	return kind=="side_cache"

func setup(owner:Node,entry:Dictionary)->void:
	world=owner
	id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp)
	zone=Vector2(entry.pos);site_index=int(entry.index)
	points=[zone+Vector2(-53.,32.),zone+Vector2(53.,32.)]
	var site:Dictionary=world.plan.get("mission_side_sites",{}).get(int(entry.index),{})
	var authored:Array=site.get("parcel_points",[])
	if authored.size()==2 and authored.all(func(point):return world.is_spawn_pos_walkable(Vector2(point))):points.assign(authored)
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
		var terminal:bool=world.field_terminal_enabled()
		if terminal and not bool(state.get("cache_terminal_started",false)):return
		if terminal or world._any_player_near_pos(zone,OPEN_RADIUS):
			elapsed=minf(OPEN_TIME,elapsed+delta)
			if elapsed>=OPEN_TIME:
				flags|=1
				world._notify("ПОБОЧНАЯ ЦЕЛЬ: найдены два пакета снабжения")
	elif not world.field_terminal_enabled():
		for i in points.size():
			var bit:=2<<i
			if not flags&bit and world._any_player_near_pos(points[i],PICK_RADIUS):
				flags|=bit
		_finish_if_collected()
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

func benefit_description()->String:return "Две одноразовые порции припасов"

func status()->String:
	if done:
		var remaining:=stock_left
		return "ПРИПАСЫ %d/%d"%[remaining,STOCK_CAPACITY] if remaining>0 else "ГОТОВО"
	if flags&1:return "ПАКЕТЫ %d/2"%count()
	if world.field_terminal_enabled():return "ОТКРЫТИЕ %d%%"%roundi(elapsed/OPEN_TIME*100.) if bool(state.get("cache_terminal_started",false)) else "E · ОТКРЫТЬ СХРОН"
	return "ОСМОТР %d%%"%roundi(elapsed/OPEN_TIME*100.)

func pin()->Vector2:
	if flags&1 and not done:
		for i in points.size():
			if not flags&(2<<i):return points[i]
	return zone

func background_processing()->bool:
	return world.field_terminal_enabled() and bool(state.get("cache_terminal_started",false)) and not flags&1 and not done

func map_guidance(observer:Vector2)->Dictionary:
	var target:=pin()
	var caption:="СХРОН"
	if done:
		var mask:=_stock_mask()
		var best:=INF
		for i in points.size():
			if not mask&(1<<i):continue
			var distance:=observer.distance_squared_to(points[i])
			if distance<best:
				best=distance;target=points[i]
		if mask!=0:caption="ПРИПАСЫ %d/%d"%[int(bool(mask&1))+int(bool(mask&2)),STOCK_CAPACITY]
	elif flags&1:
		var best:=INF
		for i in points.size():
			if flags&(2<<i):continue
			var distance:=observer.distance_squared_to(points[i])
			if distance<best:
				best=distance;target=points[i];caption="ПАКЕТ %d/2"%(i+1)
	return {"pos":target,"codename":caption}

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
	return PackedByteArray([flags|(_stock_mask()<<3)|(128 if bool(state.get("cache_terminal_started",false)) else 0),roundi(clampf(elapsed/OPEN_TIME,0.,1.)*255.)])

func unpack(record:PackedByteArray)->void:
	if record.size()!=2:return
	flags=record[0]&7;elapsed=float(record[1])*OPEN_TIME/255.
	state["cache_terminal_started"]=bool(record[0]&128) or elapsed>0. or bool(flags&1)
	done=flags&6==6
	_replica_stock_mask=(record[0]>>3)&3 if done else 0
	_update_art()
