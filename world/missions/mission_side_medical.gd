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
const HOLD:=2.5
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
	for p in points:cots.append(_sprite(COT,p,71.))

	desk_pos=zone+Vector2(0,74.);desk=_sprite(DESK,desk_pos,52.)
	_update_art()

func _atlas(region:Rect2)->AtlasTexture:
	var tex:=AtlasTexture.new();tex.atlas=CAMP_ATLAS;tex.region=region;tex.filter_clip=true;return tex

func _sprite(tex:Texture2D,p:Vector2,width:float,kind:="samples",layer:=2)->Sprite2D:
	var sprite:=Sprite2D.new();sprite.texture=tex;sprite.position=p;sprite.scale=Vector2.ONE*(width/tex.get_width());sprite.z_index=layer
	world.add_child(sprite)
	if layer>0:GameGroundShadow.attach(sprite,sprite,kind,-2)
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
	if stage==0:
		for i in points.size():
			if elapsed[i]>=HOLD or not world._any_player_near_pos(points[i],RADIUS):continue
			elapsed[i]=minf(HOLD,elapsed[i]+delta)
			if elapsed[i]>=HOLD:world._notify("НАЙДЕНА ЗАПИСЬ ЛАЗАРЕТА · %d/2"%count())
		if count()==2:
			stage=1;world._notify("ЛАЗАРЕТ: восстановить порядок записей за архивным столом")
	elif stage==1:
		var terminal:bool=world.field_terminal_enabled()
		if terminal and not bool(state.get("record_sorted",false)):return
		if terminal or world._any_player_near_pos(desk_pos,RADIUS):
			final_elapsed=minf(FINAL_HOLD,final_elapsed+delta)
			if final_elapsed>=FINAL_HOLD:
				stage=2;done=true;world._notify("ЛАЗАРЕТ: список спасённых восстановлен · +%d XP при эвакуации"%bonus_xp)
	_update_art()
func _update_art()->void:
	if cots.size()!=2:return
	for i in cots.size():cots[i].texture=CHECKED if elapsed[i]>=HOLD else COT
	desk.texture=OPEN_DESK if done else DESK

func progress()->float:
	return .7*(elapsed[0]+elapsed[1])/(2.*HOLD)+.3*final_elapsed/FINAL_HOLD
func status()->String:
	if done:return "ГОТОВО"
	if stage==0:return "%d/2 ЗАПИСЕЙ"%count()
	return "E · РЕВИЗИЯ СПИСКА" if world.field_terminal_enabled() and not bool(state.get("record_sorted",false)) else "СВЕРКА %d%%"%roundi(final_elapsed/FINAL_HOLD*100.)
func pin()->Vector2:
	if stage==0:
		for i in points.size():
			if elapsed[i]<HOLD:return points[i]
	return desk_pos
func map_label()->String:return "ЛАЗАРЕТ"
func ring_label(_point:Vector2)->String:return "ЗАПИСЬ" if stage==0 else "АРХИВ"
func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if done:return result
	if stage==0:
		for i in points.size():
			if elapsed[i]<HOLD:result.append(Vector4(points[i].x,points[i].y,RADIUS,elapsed[i]/HOLD))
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
