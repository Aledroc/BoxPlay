extends RefCounted
## Optional story site: piece together the abandoned infirmary's two records.
const COT:=preload("res://assets/missions/side_medical_cot.svg")
const CHECKED:=preload("res://assets/missions/side_medical_cot_checked.svg")
# Directly reuse the approved firebase artwork, not a second approximation.
const CAMP_ATLAS:=preload("res://assets/lobby/vn12_reference_props.png")
const SIGN:=preload("res://assets/missions/side_medical_sign.svg")
const EARTH:=preload("res://assets/missions/side_camp_earth.svg")
const DESK:=preload("res://assets/missions/depot_archive_closed.svg")
const OPEN_DESK:=preload("res://assets/missions/depot_archive_open.svg")
# The existing two progress bytes now encode hidden / exposed / collected.
# Keep the old 0..HOLD scale and packet length, but never award a record
# simply for walking through the search area.
const HOLD:=2.5
const CARD:=preload("res://assets/missions/depot_archive_folio.svg")
const REGISTER:=preload("res://assets/missions/side_field_diary.svg")
const RECORD_NAMES:=["КАРТОЧКУ ПАЦИЕНТА","ЛИСТ ЭВАКУАЦИИ"]
const SEARCH_TITLES:=["ОСМОТРЕТЬ ПЕРВУЮ КОЙКУ","ОСМОТРЕТЬ ВТОРУЮ КОЙКУ"]
const FINAL_HOLD:=3.0
const RADIUS:=36.
var world:Node
var id:=""
var title:=""
var bonus_xp:=0
var zone:=Vector2.ZERO
var desk_pos:=Vector2.ZERO
var points:Array[Vector2]=[]
var elapsed:Array[float]=[0.,0.]
var final_elapsed:=0.
var cots:Array[Sprite2D]=[]
var desk:Sprite2D
var found_papers:Array[Sprite2D]=[]
var filed_papers:Array[Sprite2D]=[]
var _route_index:=-1
var done:=false
var stage:=0
var state:Dictionary={}

func setup(owner:Node,entry:Dictionary)->void:
	world=owner;id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos)
	var dirt:=Sprite2D.new();dirt.texture=EARTH;dirt.position=zone+Vector2(0,12);dirt.scale=Vector2.ONE*(285./EARTH.get_width());dirt.modulate.a=.36;world.add_child(dirt)
	_sprite(_atlas(Rect2(718,89,349,296)),zone+Vector2(-13,-57),159.,"tent_hq")
	_sprite(_atlas(Rect2(386,797,316,218)),zone+Vector2(-13,-1),89.,"platform",0)
	_sprite(_atlas(Rect2(55,775,276,256)),zone+Vector2(98,-50),67.,"crates")
	_sprite(_atlas(Rect2(1108,763,286,279)),zone+Vector2(-104,-33),49.,"ammo")
	_sprite(SIGN,zone+Vector2(45,-1),31.,"samples")
	points.assign([zone+Vector2(-78.,23.),zone+Vector2(78.,23.)])
	for i in points.size():
		var p:=points[i]
		cots.append(_sprite(CHECKED,p,71.))
		# The actual document takes the same iso axes as the bed. The
		# original checked mattress has no paper baked into it.
		found_papers.append(_sprite(CARD if i==0 else REGISTER,p+Vector2(4.,-7.),24. if i==0 else 31.,"samples",3))
	desk_pos=zone+Vector2(0,74.);desk=_sprite(DESK,desk_pos,52.)
	for i in points.size():
		filed_papers.append(_sprite(CARD if i==0 else REGISTER,desk_pos+Vector2(-9.+i*17.,-7.),21. if i==0 else 27.,"samples",3))
	_update_art()

func _atlas(region:Rect2)->AtlasTexture:
	var tex:=AtlasTexture.new();tex.atlas=CAMP_ATLAS;tex.region=region;tex.filter_clip=true;return tex

func _sprite(tex:Texture2D,p:Vector2,width:float,kind:="samples",layer:=2)->Sprite2D:
	var sprite:=Sprite2D.new();sprite.texture=tex;sprite.position=p;sprite.scale=Vector2.ONE*(width/tex.get_width());sprite.z_index=layer
	world.add_child(sprite)
	if layer==2:GameGroundShadow.attach(sprite,sprite,kind,-2)
	return sprite

func count()->int:
	var n:=0
	for v in elapsed:
		if v>=HOLD:n+=1
	return n

func field_terminal_offer()->Dictionary:
	if done or stage!=1 or bool(state.get("record_sorted",false)):return {}
	return {"key":"medical_records","kind":"audit","pos":desk_pos,"title":"ЛАЗАРЕТ / РЕВИЗИЯ СПИСКА","stage":1}
func confirm_field_terminal(key:String)->bool:
	if key!="medical_records" or field_terminal_offer().is_empty():return false
	state["record_sorted"]=true;world._notify("ПОРЯДОК ЗАПИСЕЙ ВОССТАНОВЛЕН · ОБРАБОТКА");return true

func tick(delta:float)->void:
	if done or world._is_lan_client():return
	if stage==0:return
	if stage==1:
		var terminal:bool=world.field_terminal_enabled()
		if terminal and not bool(state.get("record_sorted",false)):return
		if terminal or world._any_player_near_pos(desk_pos,RADIUS):
			final_elapsed=minf(FINAL_HOLD,final_elapsed+delta)
			if final_elapsed>=FINAL_HOLD:
				stage=2;done=true;world._notify("ЛАЗАРЕТ: список спасённых восстановлен · +%d XP при эвакуации"%bonus_xp)
	_update_art()
func search_step(index:int)->int:
	if index<0 or index>=elapsed.size():return -1
	return 2 if elapsed[index]>=HOLD else (1 if elapsed[index]>0. else 0)

func search_position(index:int)->Vector2:
	return points[index]+Vector2(0,26.)

func search_offer(index:int)->Dictionary:
	if done or stage!=0 or index<0 or index>=points.size():return {}
	var step:=search_step(index)
	if step>=2:return {}
	return {"index":index,"step":step,"pos":search_position(index),"caption":SEARCH_TITLES[index] if step==0 else "ВЗЯТЬ "+RECORD_NAMES[index]}

# The host checks both the exact cot and the expected step. An old press
# or duplicate packet cannot take a record that was only just exposed.
func perform_search(index:int,expected_step:int,actor:PlayerEntity)->bool:
	if world._is_lan_client() or not is_instance_valid(actor):return false
	var offer:=search_offer(index)
	if offer.is_empty() or expected_step!=int(offer.step) or actor.global_position.distance_to(Vector2(offer.pos))>RADIUS:return false
	if expected_step==0:
		elapsed[index]=HOLD*.5
		world._notify("ЛАЗАРЕТ: НАЙДЕНА ЗАПИСЬ · "+ "ВОЗЬМИТЕ "+RECORD_NAMES[index])
	else:
		elapsed[index]=HOLD
		world._notify("ЗАПИСЬ ВЗЯТА · %d/2"%count())
		if count()==2:
			stage=1;world._notify("ЛАЗАРЕТ: восстановить порядок записей за архивным столом")
	_update_art()
	return true

func _update_art()->void:
	if cots.size()!=2:return
	for i in cots.size():
		cots[i].texture=CHECKED
		found_papers[i].visible=search_step(i)==1
		filed_papers[i].visible=search_step(i)==2 and not done
	desk.texture=OPEN_DESK if done else DESK

func progress()->float:
	return .7*(elapsed[0]+elapsed[1])/(2.*HOLD)+.3*final_elapsed/FINAL_HOLD
func status()->String:
	if done:return "ГОТОВО"
	if stage==0:return "%d/2 ЗАПИСЕЙ · %s"%[count(),"ПОДБОР" if elapsed.any(func(v):return v>0. and v<HOLD) else "ОСМОТР"]
	return "E · РЕВИЗИЯ СПИСКА" if world.field_terminal_enabled() and not bool(state.get("record_sorted",false)) else "СВЕРКА %d%%"%roundi(final_elapsed/FINAL_HOLD*100.)
func pin()->Vector2:
	if stage==0:
		for i in points.size():
			if elapsed[i]<HOLD:return search_position(i)
	return desk_pos
func map_label()->String:return "ЛАЗАРЕТ"
func ring_label(point:Vector2)->String:
	if stage!=0:return "АРХИВ"
	for i in points.size():
		if search_position(i).distance_to(point)<1.:return "КОЙКА %d"%(i+1) if search_step(i)==0 else ("КАРТОЧКА" if i==0 else "ЛИСТ")
	return "ЗАПИСЬ"

func map_guidance(observer:Vector2)->Dictionary:
	if done or stage!=0:return {"pos":desk_pos,"codename":map_label()}
	var nearest:=-1;var distance:=INF
	for i in points.size():
		if search_step(i)==2:continue
		var d:=observer.distance_to(search_position(i))
		if d<distance:nearest=i;distance=d
	if nearest<0:return {"pos":desk_pos,"codename":map_label()}
	if _route_index>=0 and search_step(_route_index)<2 and observer.distance_to(search_position(_route_index))<=distance+12.:nearest=_route_index
	_route_index=nearest
	return {"pos":search_position(nearest),"codename":ring_label(search_position(nearest)) if observer.distance_to(zone)<270. else map_label()}
func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if done:return result
	if stage==0:
		for i in points.size():
			if elapsed[i]<HOLD:result.append(Vector4(search_position(i).x,search_position(i).y,RADIUS,elapsed[i]/HOLD))
	else:result.append(Vector4(desk_pos.x,desk_pos.y,RADIUS,final_elapsed/FINAL_HOLD))
	return result
func wire_size()->int:return 4
func pack()->PackedByteArray:
	return PackedByteArray([stage,roundi(elapsed[0]/HOLD*255.),roundi(elapsed[1]/HOLD*255.),roundi(final_elapsed/FINAL_HOLD*255.)])
func unpack(b:PackedByteArray)->void:
	if b.size()!=4:return
	stage=clampi(b[0],0,2);done=stage==2
	for i in 2:elapsed[i]=float(b[i+1])*HOLD/255.
	final_elapsed=float(b[3])*FINAL_HOLD/255.;_update_art()
