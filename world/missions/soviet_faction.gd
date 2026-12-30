class_name SovietFaction
extends RefCounted
## Experimental alternate-history game faction. All values are fictional game balance.
const FLAG:=0x40000000
const INFECTED:="infected"
const SOVIET:="soviet"
# Region-specific gameplay modifiers must be eligible before a weighted draw;
# removing them afterwards would silently reduce harder operation rewards.
const EXCLUDED_MODIFIERS:Array[String]=["agent_purple","rotten_mire","vc_sniper","lair","horde","infected_nest"]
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
  "boss":["sov_command","ШТАБ С-7","Осмотрите донесение, принесите журнал и сверяйте три записи штаба. Завершите задачу после появления командира."],
  "upload":["sov_radio_node","УЗЕЛ СВЯЗИ","Доставьте аккумулятор, подтвердите контрольную запись и дождитесь передачи трёх пакетов. Поставьте печати приёмки."],
  "destroy":["sov_warehouse","ПОЛЕВОЙ СКЛАД","Принесите ведомость, проверьте три партии снабжения в любом порядке и подтвердите итоговый учёт."],
  "escort":["sov_road","РЕЗЕРВНЫЙ МАРШРУТ","Доставьте груз к джипу, проверьте путевой лист, сопроводите колонну и подтвердите приёмку груза."],
  "rescue":["sov_prison","КОНТРОЛЬНЫЙ ПОСТ","Подготовьте пост, найдите ключи, освободите пленных и сопроводите их к эвакуационной площадке."],
  "search":["sov_documents","УТЕРЯННЫЕ ДОНЕСЕНИЯ","Настройте маяк, расшифруйте поисковые записи, принесите донесения и подпишите реестр находок."],
  "breach":["sov_border","ПРОПУСКНОЙ ПУНКТ","Сверьте путевой лист, подтвердите две отметки, принесите схему к пункту учёта и завершите проверку."],
  "blackbox_hack":["sov_wreck","ПОТЕРЯННЫЙ БОРТ","Найдите модуль памяти и две записи. Дождитесь чтения журнала и доставьте восстановленный архив к маяку."],
  "flag":["sov_outpost","ЗАБРОШЕННЫЙ ПОСТ","Подготовьте площадку и доставьте свёрнутый флаг, зарегистрируйте пост у мачты и дождитесь закрепления зоны."]
 }
 var out:Array[Dictionary]=[]
 for item in MissionTypes.OBJECTIVES:
  var mode:=str(item.mode)
  if not names.has(mode):continue
  var clone:=item.duplicate(true);var row:Array=names[mode]
  clone.id=row[0];clone.title=row[1];clone.desc=row[2];out.append(clone)
 # Exclusive C-7 operation, not an alias of an infected objective mode.
 out.append({"id":"sov_power","title":"ПОДСТАНЦИЯ С-7","desc":"Запустите две отдельные игровые проверки, заберите оба отчёта после обработки и подтвердите общий акт.","icon":"radio","mode":"sov_power","color":Color("#c1b67c"),"time":110.,"count":2,"radius":0.,"zone_radius":75.})
 return out

# Regional terminology is presentation only. The original task key, minigame
# type, target, progress and host authority are preserved verbatim.
const TERMINAL_LABELS:Dictionary={
 "plane_start":"ПОТЕРЯННЫЙ БОРТ","plane_record":"ПОТЕРЯННЫЙ БОРТ",
 "route_waybill":"ПРОПУСКНОЙ ПУНКТ","route_receipt":"ПРОПУСКНОЙ ПУНКТ",
 "upload_note":"УЗЕЛ СВЯЗИ","upload_stamp":"УЗЕЛ СВЯЗИ",
 "warehouse_stock":"ПОЛЕВОЙ СКЛАД","warehouse_register":"ПОЛЕВОЙ СКЛАД",
 "commander_message":"ШТАБ","commander_chronicle":"ШТАБ",
 "rescue_manifest":"КОНТРОЛЬНЫЙ ПОСТ",
 "escort_route_chart":"РЕЗЕРВНЫЙ МАРШРУТ","escort_intake":"РЕЗЕРВНЫЙ МАРШРУТ",
 "capture_register":"ЗАБРОШЕННЫЙ ПОСТ",
 "search_0":"УТЕРЯННЫЕ ДОНЕСЕНИЯ","search_bearings":"УТЕРЯННЫЕ ДОНЕСЕНИЯ","search_receipt":"УТЕРЯННЫЕ ДОНЕСЕНИЯ"
}
static func regional_terminal_offer(offer:Dictionary)->Dictionary:
 if offer.is_empty():return offer
 var key:=str(offer.get("key",""))
 if not TERMINAL_LABELS.has(key):return offer
 var result:=offer.duplicate(true)
 var heading:=str(result.get("title",""))
 var parts:=heading.split("/",false,1)
 result["title"]="С-7 · "+str(TERMINAL_LABELS[key])+" / "+(parts[1].strip_edges() if parts.size()>1 else heading)
 if result.has("record"):
  var records:Array=result["record"]
  for i in records.size():
   records[i]=str(records[i]).replace("ДЕЛЬТА-9","С-7").replace("РАНЧ ХЭНД","С-7")
 return result

# Regional patrols introduce each foot role when unlocked. All groups
# use the same modest population; large event actors stay independent.
static func patrol_members(level:int,group_index:int,seed_value:int)->Array[String]:
 var cycle:Array[String]=["sov_rifle","sov_dog","sov_rifle","sov_dog"]
 for id in ["sov_scout","sov_radio","sov_guard","sov_officer"]:
  if allowed(id,level):cycle.append(id)
 var offset:=posmod(seed_value,cycle.size())
 var member:=cycle[posmod(group_index+offset,cycle.size())]
 var result:Array[String]=["sov_rifle",member]
 if level>=3 and group_index%2==1:result.append("sov_rifle")
 return result

# Scripted objective waves retain their existing count and budget but use
# the regional foot roster directly rather than aliases of infected variants.
static func objective_member(level:int,ordinal:int,seed_value:int)->String:
 var cycle:Array[String]=["sov_rifle","sov_rifle","sov_dog","sov_rifle","sov_dog"]
 for id in ["sov_scout","sov_radio","sov_guard","sov_officer"]:
  if allowed(id,level):cycle.append(id)
 return cycle[posmod(ordinal+posmod(seed_value,cycle.size()),cycle.size())]
