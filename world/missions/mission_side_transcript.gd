extends RefCounted
## Fictional civilian archive: locate and carry three ordinary papers.
## There is no required geometric order, and three teammates may carry
## different papers at once. The existing final terminal remains.
const DESK:=preload("res://assets/missions/side_transcript_desk.svg")
const EARTH:=preload("res://assets/missions/side_camp_earth.svg")
const DRESSING:Array[Texture2D]=[
	preload("res://assets/missions/waypost/notice_board.svg"),
	preload("res://assets/missions/depot_archive_closed.svg"),
	preload("res://assets/missions/waypost/evac_luggage.svg")]
const DRESSING_OFFSETS:Array[Vector2]=[Vector2(-29.,-48.),Vector2(39.,-18.),Vector2(-39.,16.)]
const DRESSING_WIDTHS:Array[float]=[53.,33.,36.]
const RECORD_ART:Array[Texture2D]=[
	preload("res://assets/missions/depot_archive_folio.svg"),
	preload("res://assets/missions/side_field_diary.svg"),
	preload("res://assets/missions/warehouse_manifest.svg")]
const RECORD_NAMES:Array[String]=["ПАПКА","ЖУРНАЛ","ВЕДОМОСТЬ"]
const PERMS:Array[Array]=[[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]
const PACK_SIZE:=20
const HOLD:=2.0
const CLOSE_HOLD:=3.0
const PICK_RADIUS:=32.
const DESK_RADIUS:=40.
const DELIVERED:=5
var id:=""
var title:=""
var bonus_xp:=0
var zone:=Vector2.ZERO
var points:Array[Vector2]=[]
var order:Array=[]
var world:Node
var desk:Sprite2D
var ground:Sprite2D
var dressing:Array[Sprite2D]=[]
var markers:Array[Sprite2D]=[]
var note:Label
var ready:=false
var done:=false
var stage:=0
var cursor:=0
var elapsed:=0.0
var layout_retry:=0.0
var state:Dictionary={}
# 0 on the ground, 1..4 actual carrier slots, 5 delivered. The only new
# wire byte is needed for the third independent ownership field.
var ownership:Array[int]=[0,0,0]
var carriers:Array[PlayerEntity]=[null,null,null]
var last_seen:Array[Vector2]=[Vector2.INF,Vector2.INF,Vector2.INF]
var _route_index:=-1
var authored_site:=false

func field_terminal_offer()->Dictionary:
	if not ready or done:return {}
	if stage==2 and not bool(state.get("transcript_terminal_received",false)):
		return {"key":"transcript_receipt","kind":"arcade","pos":zone,"title":"АРХИВ  /  СВЕРКА КАРТОЧКИ","stage":2}
	return {}

func confirm_field_terminal(key:String)->bool:
	if key!="transcript_receipt" or field_terminal_offer().is_empty():return false
	state["transcript_terminal_received"]=true
	world._notify("КАРТОЧКА СВЕРЕНА · ОБРАБОТКА")
	return true

func setup(owner:Node,entry:Dictionary)->void:
	world=owner
	id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos)
	order=PERMS[posmod(int(world.mission_seed),PERMS.size())].duplicate()
	points=[zone+Vector2(-73.,-41.),zone+Vector2(73.,-41.),zone+Vector2(0.,85.)]
	var site:Dictionary=world.plan.get("mission_side_sites",{}).get(int(entry.index),{})
	var authored:Array=site.get("parcel_points",[])
	if authored.size()==3 and authored.all(func(point):return world.is_spawn_pos_walkable(Vector2(point))):
		points.assign(authored);authored_site=true
	ground=Sprite2D.new();ground.texture=EARTH;ground.scale=Vector2.ONE*(225./EARTH.get_width());ground.z_index=-1;ground.modulate.a=.38;world.add_child(ground)
	for i in DRESSING.size():dressing.append(_sprite(DRESSING[i],zone+DRESSING_OFFSETS[i],DRESSING_WIDTHS[i]/DRESSING[i].get_width()))
	desk=_sprite(DESK,zone,.31)
	for i in points.size():
		var tex:=record_art(i)
		markers.append(_sprite(tex,points[i],32./tex.get_width()))
	note=Label.new();note.z_index=8;note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;note.size=Vector2(180,18)
	note.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	note.add_theme_font_size_override("font_size",12);note.add_theme_color_override("font_color",Color("#e4d09a"));note.add_theme_color_override("font_outline_color",Color("#14180f"));note.add_theme_constant_override("outline_size",3)
	world.add_child(note)
	_update_art()

func record_art(index:int)->Texture2D:return RECORD_ART[int(order[index])]
func record_name(index:int)->String:return RECORD_NAMES[int(order[index])]

func _sprite(tex:Texture2D,pos:Vector2,s:float)->Sprite2D:
	var a:=Sprite2D.new();a.texture=tex;a.position=pos;a.scale=Vector2(s,s);a.z_index=2
	world.add_child(a);GameGroundShadow.attach(a,a,"samples",-2);return a

func _accessible(desired:Vector2,nav:RID,previous:Array[Vector2])->Vector2:
	for radius in [0.,20.,40.,70.,100.,140.]:
		for i in 8:
			var p:=NavigationServer2D.map_get_closest_point(nav,desired+Vector2.RIGHT.rotated(TAU*float(i)/8.)*float(radius))
			if not world.rescue_point_walkable(p):continue
			var distinct:=true
			for old in previous:
				if old.distance_to(p)<62.:distinct=false;break
			if not distinct:continue
			var route:=NavigationServer2D.map_get_path(nav,world.landing_pos,p,true)
			if route.size()>1 and route[-1].distance_to(p)<3.:return p
	return Vector2.INF

func _ensure_layout()->bool:
	if ready:return true
	if not is_instance_valid(world.current_room) or not is_instance_valid(world.current_room.nav_region):return false
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav)==0 or NavigationServer2D.map_get_closest_point(nav,world.landing_pos).distance_to(world.landing_pos)>140.:return false
	var positions:Array[Vector2]=[]
	for p in [zone]+points:
		var candidate:=_accessible(p,nav,positions)
		if not candidate.is_finite():return false
		positions.append(candidate)
	zone=positions[0];points.assign(positions.slice(1));ready=true;_update_art()
	return true

func physical_offer(choice:int)->Dictionary:
	if not ready or done:return {}
	if choice==0 and stage==0 and not bool(state.get("transcript_terminal_started",false)):
		return {"choice":0,"pos":zone,"caption":"ПРОЧИТАТЬ ЖУРНАЛ","radius":DESK_RADIUS}
	var index:=choice-1
	if stage!=1 or index<0 or index>=3 or ownership[index]!=0:return {}
	return {"choice":choice,"pos":points[index],"caption":"ПОДОБРАТЬ · "+record_name(index),"radius":PICK_RADIUS}

func perform_physical(choice:int,actor:PlayerEntity)->bool:
	if world._is_lan_client() or not is_instance_valid(actor) or actor.carrying_cargo:return false
	var offer:=physical_offer(choice)
	if offer.is_empty() or actor.global_position.distance_to(Vector2(offer.pos))>float(offer.radius):return false
	if choice==0:
		state["transcript_terminal_started"]=true
		world._notify("РАДИОАРХИВ: ЖУРНАЛ ПРОЧИТАН · ПОИСК ЗАПИСЕЙ")
	else:
		var i:=choice-1;var slot:=actor.player_index
		if slot<1 or slot>4 or ownership.has(slot):return false
		ownership[i]=slot;carriers[i]=actor;last_seen[i]=actor.global_position
		world.set_carrying(actor,true);actor.carrying_shell=false;actor.cargo_texture=record_art(i)
		world._notify("РАДИОАРХИВ: "+record_name(i)+" · ДОСТАВЬТЕ К СТОЛУ")
	_update_art()
	return true

func _observe(index:int)->void:
	var actor:=carriers[index]
	if not is_instance_valid(actor):return
	last_seen[index]=actor.global_position
	if world.mission_cargo_ground_valid(last_seen[index]):points[index]=last_seen[index]

func _restore_ground(index:int,desired:Vector2)->void:
	var point:Vector2=world.mission_cargo_drop_position(desired,points[index])
	if point.is_finite():points[index]=point
	last_seen[index]=Vector2.INF
	ownership[index]=0;carriers[index]=null

func put_down(player:PlayerEntity)->void:
	if not is_instance_valid(player):return
	for i in 3:
		if carriers[i]!=player:continue
		_restore_ground(i,player.global_position)
		world.set_carrying(player,false)
		_update_art()
		return

func cleanup()->void:
	for i in 3:
		if is_instance_valid(carriers[i]):put_down(carriers[i])

func _file_position(index:int)->Vector2:
	return zone+Vector2(-17.+index*15.,-8.+index*2.)

func tick(delta:float)->void:
	if done or world._is_lan_client():return
	if not ready:
		layout_retry=maxf(0.,layout_retry-delta)
		if layout_retry>0.:return
		if not _ensure_layout():layout_retry=.4;return
	match stage:
		0:
			if not bool(state.get("transcript_terminal_started",false)):return
			elapsed=minf(HOLD,elapsed+delta)
			if elapsed>=HOLD:
				stage=1;elapsed=0.
				world._notify("РАДИОАРХИВ: найдите и принесите три записи в любом порядке")
		1:
			var alive:Array=world.get_alive_players()
			for i in 3:
				if ownership[i]<1 or ownership[i]>4:continue
				var actor:=carriers[i]
				if not is_instance_valid(actor) or actor not in alive:
					if is_instance_valid(actor):put_down(actor)
					else:_restore_ground(i,last_seen[i])
					continue
				_observe(i)
				if actor.airlift_active or actor.global_position.distance_to(zone)>DESK_RADIUS:continue
				world.set_carrying(actor,false)
				ownership[i]=DELIVERED;carriers[i]=null;last_seen[i]=Vector2.INF
				points[i]=_file_position(i);cursor=ownership.count(DELIVERED)
				world._notify("РАДИОАРХИВ: ПРИНЯТО · "+record_name(i)+" · %d/3"%cursor)
			if cursor==3:
				stage=2;elapsed=0.
				world._notify("РАДИОАРХИВ: все записи доставлены · подтвердите сверку")
		2:
			var terminal:bool=world.field_terminal_enabled()
			if terminal and not bool(state.get("transcript_terminal_received",false)):return
			if terminal or world._any_player_near_pos(zone,DESK_RADIUS):
				elapsed=minf(CLOSE_HOLD,elapsed+delta)
				if elapsed>=CLOSE_HOLD:
					stage=3;done=true
					world._notify("ПОБОЧНАЯ ЦЕЛЬ: журнал связи принят · +%d XP при эвакуации"%bonus_xp)
	_update_art()

func _update_art()->void:
	if not is_instance_valid(desk):return
	desk.visible=ready;desk.global_position=zone
	ground.visible=ready and not authored_site;ground.global_position=zone+Vector2(0.,8.)
	for i in dressing.size():
		dressing[i].visible=ready and not authored_site;dressing[i].global_position=zone+DRESSING_OFFSETS[i]
	note.visible=ready and stage>0;note.global_position=zone+Vector2(-90.,-46. if authored_site else -76.)
	note.text="СВЕРЕНО" if done else "АРХИВ · %d/3"%cursor
	for i in markers.size():
		var marker:=markers[i];var filed:=ownership[i]==DELIVERED
		marker.visible=ready and stage>0 and (ownership[i]==0 or filed)
		marker.global_position=_file_position(i) if filed else points[i]
		marker.z_index=3 if filed else 2
		marker.scale=Vector2.ONE*((19. if filed else 32.)/marker.texture.get_width())

func carried_count()->int:
	var n:=0
	for v in ownership:
		if v>0 and v<DELIVERED:n+=1
	return n

func progress()->float:
	match stage:
		0:return .15*elapsed/HOLD
		1:return .15+.20*cursor+.10*carried_count()
		2:return .75+.25*elapsed/CLOSE_HOLD
	return 1.

func benefit_description()->String:return "Уточняет неизвестную цель к эвакуации"

func status()->String:
	match stage:
		0:return "ЖУРНАЛ %d%%"%roundi(elapsed/HOLD*100.) if bool(state.get("transcript_terminal_started",false)) else "E · ПРОЧИТАТЬ ЖУРНАЛ"
		1:return "%d/3 · %d В РУКАХ"%[cursor,carried_count()]
		2:return "E · СВЕРКА" if world.field_terminal_enabled() and not bool(state.get("transcript_terminal_received",false)) else "СВЕРКА %d%%"%roundi(elapsed/CLOSE_HOLD*100.)
	return "ГОТОВО"

func pin()->Vector2:
	if stage==1:
		for i in 3:
			if ownership[i]==0:return points[i]
	return zone

func map_label()->String:return "РАДИОАРХИВ"

func map_guidance(observer:Vector2)->Dictionary:
	if stage!=1:return {"pos":zone,"codename":map_label()}
	var local:PlayerEntity=world._get_local_player()
	if is_instance_valid(local) and ownership.has(local.player_index):return {"pos":zone,"codename":"СДАТЬ ЗАПИСЬ","delivery_active":true}
	var best:=-1;var distance:=INF
	for i in 3:
		if ownership[i]!=0:continue
		var d:=observer.distance_to(points[i])
		if d<distance:best=i;distance=d
	if best<0:return {"pos":zone,"codename":"АРХИВНЫЙ СТОЛ"}
	if _route_index>=0 and ownership[_route_index]==0 and observer.distance_to(points[_route_index])<=distance+12.:best=_route_index
	_route_index=best
	return {"pos":points[best],"codename":record_name(best)}

func ring_label(point:Vector2)->String:
	if stage==1:
		for i in 3:
			if ownership[i]==0 and point.distance_to(points[i])<1.:return record_name(i)
		return "СДАТЬ ЗАПИСЬ"
	return "ЖУРНАЛ"

func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if not ready or done:return result
	if stage==1:
		for i in 3:
			if ownership[i]==0:result.append(Vector4(points[i].x,points[i].y,PICK_RADIUS,0.))
		if carried_count()>0:result.append(Vector4(zone.x,zone.y,DESK_RADIUS,float(cursor)/3.))
	else:
		result.append(Vector4(zone.x,zone.y,DESK_RADIUS,elapsed/(CLOSE_HOLD if stage==2 else HOLD)))
	return result

func wire_size()->int:return PACK_SIZE
func pack()->PackedByteArray:
	var b:=PackedByteArray();b.resize(PACK_SIZE)
	b[0]=stage|(128 if ready else 0)
	b[1]=roundi(clampf(elapsed/(CLOSE_HOLD if stage>=2 else HOLD),0.,1.)*255.)
	var mask:=0
	for i in 3:mask|=ownership[i]<<(3*i)
	b.encode_u16(2,mask)
	for i in 4:
		var p:Vector2=([zone]+points)[i]
		b.encode_u16(4+i*4,roundi(p.x*4.));b.encode_u16(6+i*4,roundi(p.y*4.))
	return b
func unpack(b:PackedByteArray)->void:
	if b.size()!=PACK_SIZE:return
	stage=b[0]&127;ready=bool(b[0]&128);done=stage==3
	elapsed=float(b[1])*(CLOSE_HOLD if stage>=2 else HOLD)/255.
	var mask:=b.decode_u16(2)
	for i in 3:ownership[i]=mini(DELIVERED,(mask>>(3*i))&7)
	cursor=ownership.count(DELIVERED)
	var locations:Array[Vector2]=[]
	for i in 4:locations.append(Vector2(b.decode_u16(4+i*4),b.decode_u16(6+i*4))*.25)
	zone=locations[0];points.assign(locations.slice(1));_update_art()
