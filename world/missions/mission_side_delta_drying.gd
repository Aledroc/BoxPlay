extends RefCounted
## Fictional sample preparation. Two independently paced trays, no terminal
## or combat system. Solo can finish either first; two players can work in parallel.
const TRAY_ART:Array[Texture2D]=[preload("res://assets/missions/sites/delta_drying_round.svg"),preload("res://assets/missions/sites/delta_drying_long.svg")]
const SHELTER:=preload("res://assets/missions/sites/delta_drying_shelter.svg")
const SAMPLE:=preload("res://assets/missions/sites/delta_drying_sample.svg")
const CLOCKS:Array[float]=[5.,7.]
const NAMES:Array[String]=["КРУГЛЫЙ ПОДДОН","ДЛИННЫЙ ПОДДОН"]
const RADIUS:=40.
const PACK_SIZE:=16
var world:Node
var id:=""
var title:=""
var bonus_xp:=0
var zone:=Vector2.ZERO
var site_index:=-1
var points:Array[Vector2]=[]
var surfaces:Array[Vector2]=[]
var state:Dictionary={}
var phases:Array[int]=[0,0]
var clocks:Array[float]=[0.,0.]
var ready:=false
var done:=false
var authored_site:=false
var retry:=0.
var notes:Array[Label]=[]
var indicators:Array[Sprite2D]=[]
var fallback:Array[Sprite2D]=[]

func setup(owner:Node,entry:Dictionary)->void:
	world=owner;id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos);site_index=int(entry.index)
	points.assign([zone+Vector2(-95,35),zone+Vector2(95,35),zone+Vector2(0,-95)])
	var site:Dictionary=world.plan.get("mission_side_sites",{}).get(site_index,{})
	var authored:Array=site.get("parcel_points",[])
	if authored.size()==3:
		points.assign(authored);authored_site=true
		for i in 2:
			var part:Dictionary=site.parts[i]
			surfaces.append(Vector2(part.pos)+Vector2(0,-float(part.width)*.26))
	for i in 3:
		var note:=Label.new();note.z_index=8;note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;note.size=Vector2(172,18)
		note.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
		note.add_theme_font_size_override("font_size",12);note.add_theme_color_override("font_color",Color("#e7d49e"));note.add_theme_color_override("font_outline_color",Color("#171a10"));note.add_theme_constant_override("outline_size",3)
		world.add_child(note);notes.append(note)
	for i in 2:
		var marker:=_sprite(SAMPLE,points[i],22.,false);marker.z_index=3;indicators.append(marker)
	if not authored_site:
		for i in 3:fallback.append(_sprite(TRAY_ART[i] if i<2 else SHELTER,points[i]+Vector2(0,-42),65. if i<2 else 115.))
	_update_art()

func _sprite(tex:Texture2D,pos:Vector2,width:float,shadow:=true)->Sprite2D:
	var sprite:=Sprite2D.new();sprite.texture=tex;sprite.position=pos;sprite.scale=Vector2.ONE*(width/tex.get_width());sprite.z_index=2
	world.add_child(sprite)
	if shadow:GameGroundShadow.attach(sprite,sprite,"samples",-2)
	return sprite

func _ensure_layout()->bool:
	if ready:return true
	if not is_instance_valid(world.current_room) or not is_instance_valid(world.current_room.nav_region):return false
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav)==0 or NavigationServer2D.map_get_closest_point(nav,world.landing_pos).distance_to(world.landing_pos)>140.:return false
	var resolved:Array[Vector2]=[]
	for desired in points:
		var candidate:=Vector2.INF
		for radius in [0.,20.,40.,70.,100.,140.,180.]:
			for i in 8:
				var p:=NavigationServer2D.map_get_closest_point(nav,desired+Vector2.RIGHT.rotated(TAU*float(i)/8.)*float(radius))
				if not world.rescue_point_walkable(p) or resolved.any(func(v):return p.distance_to(v)<65.):continue
				if not world.archive_relay_reachable(world.landing_pos,p):continue
				candidate=p;break
			if candidate.is_finite():break
		if not candidate.is_finite():return false
		resolved.append(candidate)
	points=resolved;ready=true;_update_art();return true

func field_terminal_offer()->Dictionary:return {}
func _caption(i:int)->String:
	match phases[i]:
		0:return "РАЗЛОЖИТЬ ОБРАЗЦЫ"
		2:return "ПЕРЕВЕРНУТЬ ОБРАЗЦЫ"
		4:return "СОБРАТЬ ОБРАЗЦЫ"
	return ""

func physical_offer(choice:int)->Dictionary:
	if not ready or done:return {}
	if choice in [0,1] and phases[choice] in [0,2,4]:
		return {"pos":points[choice],"radius":RADIUS,"caption":_caption(choice)}
	if choice==2 and phases==[5,5]:
		return {"pos":points[2],"radius":RADIUS,"caption":"СДАТЬ ЖУРНАЛ ОБРАЗЦОВ"}
	return {}

func perform_physical(choice:int,actor:PlayerEntity)->bool:
	if world._is_lan_client() or not is_instance_valid(actor) or actor.is_dead or actor.airlift_active or actor.carrying_cargo:return false
	var offer:=physical_offer(choice)
	if offer.is_empty() or actor.global_position.distance_to(Vector2(offer.pos))>float(offer.radius):return false
	if choice in [0,1]:
		phases[choice]+=1;clocks[choice]=0.
		match phases[choice]:
			1:world._notify(NAMES[choice]+" · ОБРАЗЦЫ РАЗЛОЖЕНЫ · МОЖНО УЙТИ")
			3:world._notify(NAMES[choice]+" · ОБРАЗЦЫ ПЕРЕВЁРНУТЫ · МОЖНО УЙТИ")
			5:world._notify(NAMES[choice]+" · ОБРАЗЦЫ ГОТОВЫ")
	elif choice==2:
		done=true
		var place:Vector2=world.mission_cargo_drop_position(points[2]+Vector2(32.,18.),points[2])
		if not place.is_finite():place=points[2]
		var reward:TrophyPickup=world.spawn_trophy("intel",place,"delta_sample_%d"%site_index)
		if is_instance_valid(reward):reward.map_discovered=true
		world._notify("ДВОР Р-3 · ЖУРНАЛ ГОТОВ · +%d XP ПРИ ЭВАКУАЦИИ"%bonus_xp)
	else:return false
	_update_art();return true

func tick(delta:float)->void:
	if done or world._is_lan_client():return
	if not ready:
		retry=maxf(0.,retry-delta)
		if retry>0.:return
		if not _ensure_layout():retry=.5;return
	for i in 2:
		if phases[i] not in [1,3]:continue
		clocks[i]=minf(CLOCKS[i],clocks[i]+delta)
		if clocks[i]>=CLOCKS[i]:
			phases[i]+=1
			world._notify(NAMES[i]+" · "+_caption(i))
	_update_art()

func _tray_progress(i:int)->float:
	match phases[i]:
		0:return 0.
		1:return .1+.35*clocks[i]/CLOCKS[i]
		2:return .45
		3:return .5+.35*clocks[i]/CLOCKS[i]
		4:return .85
	return 1.

func progress()->float:return 1. if done else .9*(_tray_progress(0)+_tray_progress(1))*.5
func status()->String:
	if done:return "ЖУРНАЛ СДАН"
	if phases==[5,5]:return "E · СДАТЬ ЖУРНАЛ"
	if not ready:return "ПОДГОТОВКА ДВОРА"
	if background_processing():return "СУШКА · МОЖНО УЙТИ"
	return "ОБРАЗЦЫ %d/2 · ПРОВЕРЬТЕ ПОДДОНЫ"%phases.count(5)
func benefit_description()->String:return "Архивная карточка образцов и XP при эвакуации"
func background_processing()->bool:return not done and ready and phases[0] in [1,3,5] and phases[1] in [1,3,5] and phases!=[5,5]
func pin()->Vector2:
	for i in 2:
		if phases[i] in [0,2,4]:return points[i]
	for i in 2:
		if phases[i]!=5:return points[i]
	return points[2]
func map_label()->String:return "ДВОР Р-3"
func map_guidance(observer:Vector2)->Dictionary:
	var target:=pin();var caption:=map_label();var best:=INF
	for i in 2:
		if phases[i] not in [0,2,4]:continue
		var d:=observer.distance_squared_to(points[i])
		if d<best:best=d;target=points[i];caption=NAMES[i]
	if phases==[5,5]:caption="ЖУРНАЛ Р-3"
	return {"pos":target,"codename":caption}
func ring_label(point:Vector2)->String:
	for i in 2:
		if point.distance_to(points[i])<1.:return "ПОДДОН"
	return "ЖУРНАЛ"
func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if not ready or done:return result
	for i in 2:
		if phases[i]!=5:result.append(Vector4(points[i].x,points[i].y,RADIUS,clocks[i]/CLOCKS[i] if phases[i] in [1,3] else 0.))
	if phases==[5,5]:result.append(Vector4(points[2].x,points[2].y,RADIUS,0.))
	return result

func _update_art()->void:
	if notes.size()!=3:return
	for i in 2:
		var phase:=phases[i]
		notes[i].visible=ready and not done
		notes[i].global_position=points[i]+Vector2(-86.,-33.)
		notes[i].text=["РАЗЛОЖИТЬ","СУШКА %d%%"%roundi(clocks[i]/CLOCKS[i]*100.),"ПЕРЕВЕРНУТЬ","СУШКА %d%%"%roundi(clocks[i]/CLOCKS[i]*100.),"СОБРАТЬ","ГОТОВО"][phase]
		var marker:=indicators[i];marker.visible=ready and phase>0 and phase<5
		marker.global_position=surfaces[i] if authored_site else points[i]+Vector2(0,-50)
		marker.rotation=PI if phase>=3 else 0.
		marker.modulate=Color("#b7ad83") if phase in [1,2] else Color("#ead2a1")
	notes[2].visible=ready and (phases==[5,5] or done)
	notes[2].global_position=points[2]+Vector2(-86,-35)
	notes[2].text="ЖУРНАЛ СДАН" if done else "СДАТЬ ЖУРНАЛ"
	for i in fallback.size():
		fallback[i].visible=ready;fallback[i].global_position=points[i]+Vector2(0,-42)

func wire_size()->int:return PACK_SIZE
func pack()->PackedByteArray:
	var b:=PackedByteArray();b.resize(PACK_SIZE)
	b[0]=(1 if ready else 0)|(2 if done else 0);b[1]=phases[0]|(phases[1]<<3)
	for i in 2:b[2+i]=roundi(clampf(clocks[i]/CLOCKS[i],0.,1.)*255.)
	for i in 3:
		b.encode_u16(4+i*4,roundi(points[i].x*4.));b.encode_u16(6+i*4,roundi(points[i].y*4.))
	return b
func unpack(b:PackedByteArray)->void:
	if b.size()!=PACK_SIZE:return
	ready=bool(b[0]&1);done=bool(b[0]&2)
	for i in 2:
		phases[i]=mini(5,(int(b[1])>>(i*3))&7);clocks[i]=float(b[i+2])*CLOCKS[i]/255.
	for i in 3:points[i]=Vector2(b.decode_u16(4+i*4),b.decode_u16(6+i*4))*.25
	_update_art()
