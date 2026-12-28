extends RefCounted
## Civilian evacuation route record: read the map, visit the radio bench,
## then leave the recording running while exploring. No mandatory dependency.
const SHELTER:=preload("res://assets/missions/waypost/nipa_shelter.svg")
const BOARD:=preload("res://assets/missions/waypost/notice_board.svg")
const BUNDLES:=preload("res://assets/missions/waypost/reed_bundles.svg")
const LECTERN:=preload("res://assets/missions/waypost/chart_lectern.svg")
const BENCH:=preload("res://assets/missions/waypost/recording_bench.svg")
const LUGGAGE:=preload("res://assets/missions/waypost/evac_luggage.svg")
const EARTH:=preload("res://assets/missions/side_camp_earth.svg")
const LAMP_IDLE:=preload("res://assets/missions/waypost/signal_lantern_idle.svg")
const LAMP_DONE:=preload("res://assets/missions/waypost/signal_lantern_done.svg")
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
# Stored in the spare upper bits of the existing stage byte.
var reserve_report:=0
var state:Dictionary={}

func setup(owner:Node,entry:Dictionary)->void:
	world=owner;id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos)
	var site:Dictionary=world.plan.get("mission_side_sites",{}).get(int(entry.index),{})
	var authored:Array=site.get("parcel_points",[])
	var has_site:bool=authored.size()==4 and authored.all(func(point):return world.is_spawn_pos_walkable(Vector2(point)))
	if not has_site:
		var dirt:=Sprite2D.new();dirt.texture=EARTH;dirt.position=zone+Vector2(0,5);dirt.scale=Vector2.ONE*(278./EARTH.get_width());dirt.modulate.a=.43;dirt.z_index=-1;world.add_child(dirt)
		# Independent civilian evacuation artwork, native earth palette and perspective.
		_prop(SHELTER,zone+Vector2(-87,-14),90.,"shelter",Vector2(48,26))
		_prop(BOARD,zone+Vector2(14,-31),64.,"board",Vector2(42,16))
		_prop(BUNDLES,zone+Vector2(77,-41),74.,"reed_bundles",Vector2(78,14))
		_prop(LECTERN,zone+Vector2(-16,46),79.,"map_table",Vector2(60,22))
		_prop(BENCH,zone+Vector2(91,29),58.,"radio",Vector2(42,21))
		_prop(LUGGAGE,zone+Vector2(-108,56),49.,"luggage",Vector2(34,20))
		lamp=_prop(LAMP_IDLE,zone+Vector2(135,44),30.,"samples")
		map_pos=zone+Vector2(-16,83);radio_pos=zone+Vector2(91,66)
	else:
		map_pos=Vector2(authored[0]);radio_pos=Vector2(authored[1])
		var lamp_pos:=radio_pos
		for offset in [Vector2(30,18),Vector2(-30,18),Vector2(0,35)]:
			if world.is_spawn_pos_walkable(radio_pos+offset,8.):lamp_pos=radio_pos+offset;break
		lamp=_prop(LAMP_IDLE,lamp_pos,30.,"samples")
	_update_art()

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
	stage=1;world._notify("ПУТЕВОЙ ПОСТ: карта готова. Подойдите к радиостолу, чтобы начать запись.");_update_art();return true

func tick(delta:float)->void:
	if world._is_lan_client():return
	if done:
		if reserve_report==0:_survey_return_route()
		return
	if stage==0:
		if not world.field_terminal_enabled() and world._any_player_near_pos(map_pos,RADIUS):confirm_field_terminal("waypost_route")
		return
	if elapsed<=0.:
		if not world._any_player_near_pos(radio_pos,RADIUS) or delta<=0.:return
		world._notify("ЗАПИСЬ НАЧАЛАСЬ · МОЖНО ПРОДОЛЖАТЬ МАРШРУТ")
	elapsed=minf(WAIT,elapsed+delta)
	if elapsed>=WAIT:
		stage=2;done=true
		var found:int=world.count_waypost_findings(zone)
		world._notify("ПУТЕВОЙ ПОСТ: находок на карте — %d · +%d XP"%[found,bonus_xp] if found>0 else "ПУТЕВОЙ ПОСТ: маршрут записан · +%d XP при эвакуации"%bonus_xp)
		_survey_return_route()
	_update_art()

func _survey_return_route()->void:
	if not done or reserve_report!=0:return
	reserve_report=world.reserve_route_report()
	if reserve_report==1:
		world._notify("МАРШРУТ ПРОВЕРЕН: РЕЗЕРВ У МЕСТА ВЫСАДКИ ПОСЛЕ ОСНОВНЫХ ЦЕЛЕЙ")
	elif reserve_report==2:
		world._notify("МАРШРУТ ПРОВЕРЕН: ДОСТУПНА ТОЛЬКО ОСНОВНАЯ ЭВАКУАЦИЯ")

func _update_art()->void:
	if not is_instance_valid(lamp):return
	lamp.texture=LAMP_DONE if done else LAMP_IDLE
	# Soft, bounded pulse only during the actual recording; completed lamp
	# stays lit with the authored native checked sprite.
	lamp.modulate=Color.WHITE if not background_processing() else Color.WHITE.lerp(Color(1.0,1.14,.91),.5+.5*sin(elapsed*TAU*.8))

func progress()->float:
	return 0. if stage==0 else .30+.70*elapsed/WAIT
func status()->String:
	if done:
		if reserve_report==2:return "ТОЛЬКО ОСНОВНАЯ"
		if reserve_report==1:
			if world.phase=="extraction":
				if world._reserve_extract_selected:return "РЕЗЕРВ ВЫБРАН"
				if world.reserve_extraction_available():return "РЕЗЕРВ ОТКРЫТ"
				if world.extraction_state!="idle" or bool(world.mission_state.get("force_call_extraction",false)):return "МАРШРУТ ЗАПИСАН"
			return "РЕЗЕРВ ПОСЛЕ ЦЕЛЕЙ"
		return "МАРШРУТ ЗАПИСАН"
	if stage==0:return "E · СВЕРИТЬ КАРТУ" if world.field_terminal_enabled() else "СВЕРИТЬ КАРТУ"
	return "ЗАПИСЬ %d%% · МОЖНО УЙТИ"%roundi(elapsed/WAIT*100.) if background_processing() else "ПОДОЙТИ К РАДИО"
func background_processing()->bool:return stage==1 and elapsed>0. and not done
func pin()->Vector2:return map_pos if stage==0 else radio_pos
func map_label()->String:return "ЗАПИСЬ ПОСТА" if background_processing() else ("РАДИОСТОЛ" if stage==1 else "ПУТЕВОЙ ПОСТ")
func ring_label(_point:Vector2)->String:return "КАРТА" if stage==0 else "РАДИОСТОЛ"
func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if not done and not background_processing():
		var p:=pin();result.append(Vector4(p.x,p.y,RADIUS,0.))
	return result
func wire_size()->int:return 2
func pack()->PackedByteArray:
	# Once started, even the first sub-frame must decode as active.
	return PackedByteArray([stage|(reserve_report<<2) if done else stage,maxi(1,roundi(elapsed/WAIT*255.)) if elapsed>0. else 0])
func unpack(b:PackedByteArray)->void:
	if b.size()!=2:return
	stage=clampi(b[0]&3,0,2);done=stage==2
	reserve_report=clampi((b[0]>>2)&3,0,2) if done else 0
	elapsed=WAIT if done else float(b[1])*WAIT/255.;_update_art()
