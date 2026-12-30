class_name SovietFaction
extends RefCounted
## Experimental alternate-history game faction. All values are fictional game balance.
const FLAG:=0x40000000
const INFECTED:="infected"
const SOVIET:="soviet"
const IDS:Array[String]=["sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer","sov_dog","sov_tank","sov_air"]
const ROSTER:Dictionary={
 "sov_rifle":{"title":"Рядовой","gear":"Кедр","hp":72.,"speed":66.,"damage":9.,"range":250.,"delay":1.65,"tell":.48,"cost":2,"level":1,"armor":0,"size":12.},
 "sov_scout":{"title":"Разведчик","gear":"Вихрь","hp":50.,"speed":91.,"damage":7.,"range":185.,"delay":1.12,"tell":.36,"cost":2,"level":2,"armor":0,"size":11.},
 "sov_radio":{"title":"Связист","gear":"Рябь","hp":64.,"speed":57.,"damage":5.,"range":180.,"delay":2.1,"tell":.62,"cost":3,"level":3,"armor":0,"size":12.},
 "sov_guard":{"title":"Тяжёлый боец","gear":"Бастион","hp":146.,"speed":40.,"damage":15.,"range":280.,"delay":2.5,"tell":.78,"cost":4,"level":4,"armor":1,"size":15.},
 "sov_officer":{"title":"Командир","gear":"Вымпел","hp":110.,"speed":57.,"damage":12.,"range":215.,"delay":1.9,"tell":.60,"cost":4,"level":5,"armor":1,"size":13.},
 "sov_dog":{"title":"Служебная собака","gear":"—","hp":35.,"speed":125.,"damage":13.,"range":26.,"delay":1.35,"tell":.42,"cost":1,"level":1,"armor":0,"size":10.},
 "sov_tank":{"title":"Бронемашина «Беркут»","gear":"Беркут","hp":420.,"speed":33.,"damage":30.,"range":320.,"delay":4.3,"tell":1.25,"cost":8,"level":6,"armor":2,"size":30.},
 "sov_air":{"title":"Истребитель «Стриж»","gear":"Воздушный проход","hp":1.,"speed":205.,"damage":24.,"range":100.,"delay":8.0,"tell":2.2,"cost":10,"level":9,"armor":0,"size":0.}
}
static func from_seed(seed_value:int)->String:
 return SOVIET if (seed_value&FLAG)!=0 else INFECTED
static func title(id:String)->String:
 return "СОВЕТСКИЕ ВОЙСКА" if id==SOVIET else "ЗАРАЖЁННЫЕ"
static func mark_seed(seed_value:int,is_soviet:bool)->int:
 return (seed_value&~FLAG)|(FLAG if is_soviet else 0)
static func is_unit(id:String)->bool:return ROSTER.has(id)
static func allowed(id:String,level:int)->bool:
 return is_unit(id) and int(ROSTER[id].level)<=level
static func eligible(level:int)->Array[String]:
 var out:Array[String]=[]
 for id in IDS:
  if allowed(id,level):out.append(id)
 return out
static func convert(id:String,level:int)->String:
 if is_unit(id):return id if allowed(id,level) else "sov_rifle"
 var mapping:Dictionary={"normal":"sov_rifle","zombie":"sov_rifle","runner":"sov_dog","runner_special":"sov_dog","brute":"sov_guard","screamer":"sov_radio","spitter":"sov_scout","swamper":"sov_scout","bomber":"sov_guard","tank":"sov_tank","queen":"sov_tank","devil":"sov_officer","sniper":"sov_scout"}
 var candidate:=str(mapping.get(id,"sov_rifle"))
 return candidate if allowed(candidate,level) else "sov_rifle"
static func squad(level:int,budget:int,rng:RandomNumberGenerator,biome:String)->Array[String]:
 var out:Array[String]=[]
 if budget<=0:return out
 var pool:Array[String]=eligible(level)
 # Ground squads are modest: avoid a ranged horde overwhelming readability.
 if biome=="swamp":pool.erase("sov_tank")
 var left:=budget
 if left>=2:out.append("sov_rifle");left-=2
 while left>0 and out.size()<5:
  var options:Array[String]=[]
  for id in pool:
   if id=="sov_air":continue # independently paced support event
   if int(ROSTER[id].cost)>left:continue
   if id in ["sov_tank","sov_officer","sov_radio"] and out.has(id):continue
   options.append(id)
   if id=="sov_rifle":options.append(id)
  if options.is_empty():break
  var picked:String=options[rng.randi_range(0,options.size()-1)]
  out.append(picked);left-=int(ROSTER[picked].cost)
 return out

static func region_name(faction:String)->String:return "СЕВЕРНЫЙ РУБЕЖ · СЕКТОР С-7" if faction==SOVIET else "ДЕЛЬТА-9"
static func operation_pool()->Array[Dictionary]:
 var names:Dictionary={
  "boss":["sov_command","ШТАБ С-7","Восстановите архив полевого штаба, найдите офицера и завершите задачу."],
  "upload":["sov_radio_node","УЗЕЛ СВЯЗИ","Восстановите питание узла связи и передайте полученную запись в штаб."],
  "destroy":["sov_warehouse","ПОЛЕВОЙ СКЛАД","Найдите ведомость снабжения, подтвердите три партии и зачистите склад."],
  "escort":["sov_road","РЕЗЕРВНЫЙ МАРШРУТ","Доставьте груз к джипу и проведите его через пограничный район."],
  "rescue":["sov_prison","КОНТРОЛЬНЫЙ ПОСТ","Освободите пленных из полевого поста и доставьте к эвакуации."],
  "search":["sov_documents","ПОЧТОВЫЕ ЯЩИКИ","Соберите потерянные разведывательные документы и принесите их к маяку."],
  "breach":["sov_border","ПРОПУСКНОЙ ПУНКТ","Восстановите маршрутные отметки и подтвердите схему прохода через район."],
  "blackbox_hack":["sov_wreck","ПОТЕРЯННЫЙ БОРТ","Восстановите запись аварийного борта и доставьте архив к эвакуации."],
  "flag":["sov_outpost","ЗАБРОШЕННЫЙ ПОСТ","Подготовьте площадку, поднимите знак эвакуационной группы и удержите район."]
 }
 var out:Array[Dictionary]=[]
 for item in MissionTypes.OBJECTIVES:
  var mode:=str(item.mode)
  if not names.has(mode):continue
  var clone:=item.duplicate(true);var row:Array=names[mode]
  clone.id=row[0];clone.title=row[1];clone.desc=row[2];out.append(clone)
 return out
