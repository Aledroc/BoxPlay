extends RefCounted
## Fictional search notebook. Coarse 100-unit offsets of the approved
## search-area centers, not exact concealed-object coordinates.
const DIRECTIONS:=["С","СВ","В","ЮВ","Ю","ЮЗ","З","СЗ","ПОСТ"]
const DIRECTION_NAMES:=["СЕВЕР","СЕВЕРО-ВОСТОК","ВОСТОК","ЮГО-ВОСТОК","ЮГ","ЮГО-ЗАПАД","ЗАПАД","СЕВЕРО-ЗАПАД","У МАЯКА"]
const RANGES:=["0–149","150–299","300–449","450–599","600+"]
const BIAS:=128
static func encode(centers:Array,origin:Vector2)->Array:
	var result:Array=[]
	for center in centers:
		var offset:Vector2=(Vector2(center)-origin)/100.
		result.append(clampi(roundi(offset.x)+BIAS,0,255))
		result.append(clampi(roundi(offset.y)+BIAS,0,255))
	return result

static func offset(bytes:Array,i:int)->Vector2i:
	return Vector2i(int(bytes[i*2])-BIAS,int(bytes[i*2+1])-BIAS)

static func distance(cells:Vector2i)->int:
	return roundi(Vector2(cells).length()*100.)

static func answer(cells:Vector2i)->int:
	var direction:=8 if cells==Vector2i.ZERO else posmod(roundi(atan2(float(cells.x),-float(cells.y))/(PI*.25)),8)
	return direction*5+clampi(floori(float(distance(cells))/150.),0,4)

static func answers(bytes:Array)->Array:
	var result:Array=[]
	if bytes.is_empty() or bytes.size()%2!=0:return result
	for i in (bytes.size()>>1):result.append(answer(offset(bytes,i)))
	return result

static func clue(bytes:Array,i:int)->String:
	var cells:=offset(bytes,i)
	var parts:Array[String]=[]
	if cells.x!=0:parts.append("%s %d"%["ВОСТОК" if cells.x>0 else "ЗАПАД",absi(cells.x)*100])
	if cells.y!=0:parts.append("%s %d"%["ЮГ" if cells.y>0 else "СЕВЕР",absi(cells.y)*100])
	return "У МАЯКА · 0 ЕД." if parts.is_empty() else " / ".join(parts)+"  ·  ≈ %d ЕД."%distance(cells)

# Three tangible finds with distinct native art and stable search-specific
# resource IDs. Their receipt records the actual slot and contents delivered.
const FIND_PATHS:=[
	"res://assets/missions/search_find_diary.svg",
	"res://assets/missions/search_find_folio.svg",
	"res://assets/missions/search_find_satchel.svg",
]
const FIND_NAMES:=["ЖУРНАЛ","ЛИСТЫ","СУМКА"]
const FIND_DESCS:=["Записи пропавшей группы","Полевые архивные листы","Сумка разведчика"]
static func kind_for_slot(slot:int,seed_value:int)->int:
	return posmod(slot+seed_value,FIND_PATHS.size())
static func is_find(path:String)->bool:
	return path in FIND_PATHS
static func find_name(id:int)->String:
	return FIND_NAMES[posmod(id,FIND_PATHS.size())]
static func receipt_id(slot:int,kind:int)->int:
	return slot*FIND_PATHS.size()+kind
static func receipt_valid(records:Array,count:int)->bool:
	if records.size()!=count or count<=0:return false
	var slots:Dictionary={}
	for id in records:
		if not id is int or int(id)<0:return false
		var slot:=floori(float(id)/FIND_PATHS.size())
		if slot>=count or slots.has(slot):return false
		slots[slot]=true
	return true
