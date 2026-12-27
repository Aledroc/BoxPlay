extends RefCounted
## Pure fictional archive puzzle: ordered geometric marks, not a radio/jamming system.
const DESK:=preload("res://assets/missions/side_transcript_desk.svg")
const SYMBOLS:Array[Texture2D]=[
	preload("res://assets/missions/side_transcript_symbol_0.svg"),
	preload("res://assets/missions/side_transcript_symbol_1.svg"),
	preload("res://assets/missions/side_transcript_symbol_2.svg")]
const MARKS:Array[String]=["КРУГ","РОМБ","КВАДРАТ"]
const ICONS:Array[String]=["○","◇","□"]
const PERMS:Array[Array]=[[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]
const PACK_SIZE:=19
const HOLD:=2.0
const CLOSE_HOLD:=3.0
var id:=""
var title:=""
var bonus_xp:=0
var zone:=Vector2.ZERO
var points:Array[Vector2]=[]
var order:Array=[]
var world:Node
var desk:Sprite2D
var markers:Array[Sprite2D]=[]
var note:Label
var ready:=false
var done:=false
var stage:=0
var cursor:=0
var elapsed:=0.0
var wrong:=-1
var layout_retry:=0.0
var state:Dictionary={}

func field_terminal_offer()->Dictionary:
	if not ready or done:return {}
	if stage==0 and not bool(state.get("transcript_terminal_started",false)):
		var glyph_map:=[2,1,3]
		return {"key":"transcript_order","kind":"match","pos":zone,"title":"АРХИВ  /  ПОРЯДОК ОТМЕТОК","stage":0,"target":[glyph_map[int(order[0])],glyph_map[int(order[1])],glyph_map[int(order[2])]]}
	if stage==2 and not bool(state.get("transcript_terminal_received",false)):
		return {"key":"transcript_receipt","kind":"arcade","pos":zone,"title":"АРХИВ  /  СВЕРКА КАРТОЧКИ","stage":2}
	return {}

func confirm_field_terminal(key:String)->bool:
	var offer:=field_terminal_offer()
	if offer.is_empty() or key!=str(offer.key):return false
	if key=="transcript_order":
		state["transcript_terminal_started"]=true
		world._notify("ПОРЯДОК ОТМЕТОК · ОБРАБОТКА")
	else:
		state["transcript_terminal_received"]=true
		world._notify("КАРТОЧКА СВЕРЕНА · ОБРАБОТКА")
	return true

func setup(owner:Node,entry:Dictionary)->void:
	world=owner
	id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos)
	order=PERMS[posmod(int(world.mission_seed),PERMS.size())].duplicate()
	points=[zone+Vector2(-73.,-41.),zone+Vector2(73.,-41.),zone+Vector2(0.,85.)]
	desk=_sprite(DESK,zone,.31)
	for i in points.size():markers.append(_sprite(SYMBOLS[i],points[i],.22))
	note=Label.new();note.z_index=18;note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;note.size=Vector2(180,18)
	note.add_theme_font_size_override("font_size",12);note.add_theme_color_override("font_color",Color("#e4d09a"));note.add_theme_color_override("font_outline_color",Color("#14180f"));note.add_theme_constant_override("outline_size",3)
	world.add_child(note)
	_update_art()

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

func tick(delta:float)->void:
	if done or world._is_lan_client():return
	if not ready:
		layout_retry=maxf(0.,layout_retry-delta)
		if layout_retry>0.:return
		if not _ensure_layout():layout_retry=.4;return
	match stage:
		0:
			var terminal:bool=world.field_terminal_enabled()
			if terminal and not bool(state.get("transcript_terminal_started",false)):return
			if terminal or world._any_player_near_pos(zone,40.):
				elapsed=minf(HOLD,elapsed+delta)
				if elapsed>=HOLD:
					stage=1;elapsed=0.
					world._notify("РАДИОАРХИВ: порядок условных знаков — "+_sequence_text())
		1:
			var idx:int=order[cursor]
			if world._any_player_near_pos(points[idx],27.):
				elapsed=minf(HOLD,elapsed+delta);wrong=-1
				if elapsed>=HOLD:
					cursor+=1;elapsed=0.
					if cursor>=3:
						stage=2;world._notify("РАДИОАРХИВ: все записи сверены, вернитесь к журналу")
					else:world._notify("РАДИОАРХИВ: следующий знак — "+MARKS[int(order[cursor])])
			else:
				var found:=-1
				for i in points.size():
					if i!=idx and world._any_player_near_pos(points[i],27.):found=i;break
				if found>=0 and found!=wrong:world._notify("РАДИОАРХИВ: сначала "+MARKS[idx])
				wrong=found
		2:
			var terminal:bool=world.field_terminal_enabled()
			if terminal and not bool(state.get("transcript_terminal_received",false)):return
			if terminal or world._any_player_near_pos(zone,40.):
				elapsed=minf(CLOSE_HOLD,elapsed+delta)
				if elapsed>=CLOSE_HOLD:
					stage=3;done=true
					world._notify("ПОБОЧНАЯ ЦЕЛЬ: журнал связи принят · +%d XP при эвакуации"%bonus_xp)
	_update_art()

func _sequence_text()->String:
	return "%s → %s → %s"%[MARKS[int(order[0])],MARKS[int(order[1])],MARKS[int(order[2])]]

func _update_art()->void:
	if not is_instance_valid(desk):return
	desk.visible=ready;desk.global_position=zone
	note.visible=ready and stage>0;note.global_position=zone+Vector2(-90.,-53.)
	var symbols:=""
	for i in 3:
		symbols+=("✓ " if i<cursor else ICONS[int(order[i])]+" ")
	note.text="СВЕРЕНО" if done else symbols
	for i in markers.size():
		var marker:=markers[i];marker.visible=ready and stage>0;marker.global_position=points[i]
		marker.modulate=Color("#b2c68b") if order.find(i)<cursor else Color.WHITE

func progress()->float:
	match stage:
		0:return .15*elapsed/HOLD
		1:return .15+.20*(float(cursor)+elapsed/HOLD)
		2:return .75+.25*elapsed/CLOSE_HOLD
	return 1.

func status()->String:
	match stage:
		0:return "E · ЖУРНАЛ" if world.field_terminal_enabled() and not bool(state.get("transcript_terminal_started",false)) else "ЖУРНАЛ %d%%"%roundi(elapsed/HOLD*100.)
		1:return "%s %d/3"%[ICONS[int(order[cursor])],cursor]
		2:return "E · СВЕРКА" if world.field_terminal_enabled() and not bool(state.get("transcript_terminal_received",false)) else "СВЕРКА %d%%"%roundi(elapsed/CLOSE_HOLD*100.)
	return "ГОТОВО"

func pin()->Vector2:
	return points[int(order[cursor])] if stage==1 else zone
func map_label()->String:return "РАДИОАРХИВ"
func ring_label(_point:Vector2)->String:return MARKS[int(order[cursor])] if stage==1 else "ЖУРНАЛ"
func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if not ready or done:return result
	var p:=pin()
	result.append(Vector4(p.x,p.y,27. if stage==1 else 40.,elapsed/(CLOSE_HOLD if stage==2 else HOLD)))
	return result

func wire_size()->int:return PACK_SIZE
func pack()->PackedByteArray:
	var b:=PackedByteArray();b.resize(PACK_SIZE)
	b[0]=stage|(128 if ready else 0);b[1]=cursor
	b[2]=roundi(clampf(elapsed/(CLOSE_HOLD if stage>=2 else HOLD),0.,1.)*255.)
	for i in 4:
		var p:Vector2=([zone]+points)[i]
		b.encode_u16(3+i*4,roundi(p.x*4.));b.encode_u16(5+i*4,roundi(p.y*4.))
	return b
func unpack(b:PackedByteArray)->void:
	if b.size()!=PACK_SIZE:return
	stage=b[0]&127;ready=bool(b[0]&128);cursor=int(b[1]);done=stage==3
	elapsed=float(b[2])*(CLOSE_HOLD if stage>=2 else HOLD)/255.
	var locations:Array[Vector2]=[]
	for i in 4:locations.append(Vector2(b.decode_u16(3+i*4),b.decode_u16(5+i*4))*.25)
	zone=locations[0];points.assign(locations.slice(1));_update_art()
