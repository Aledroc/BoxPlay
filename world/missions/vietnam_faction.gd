class_name VietnamFaction
extends RefCounted
## Fictional Black Lotus NPC roster and game manifest, not real equipment data.
const ID:="vietnam"
const TITLE:="ВЬЕТНАМСКИЕ ОТРЯДЫ"
const REGION:="ТРОПЫ ДЕЛЬТЫ · СЕКТОР Р-3"
const IDS:Array[String]=["vn_bamboo","vn_shadow","vn_weaver","vn_magpie","vn_thunder","vn_gong","vn_elder"]
const ROSTER:Dictionary={
 "vn_bamboo":{"title":"Бамбук","role":"field","hp":66.,"speed":68.,"cost":2,"level":1,"size":12.},
 "vn_shadow":{"title":"Тень","role":"canopy","hp":46.,"speed":92.,"cost":2,"level":2,"size":11.},
 "vn_weaver":{"title":"Плетень","role":"game_trap","hp":58.,"speed":54.,"cost":3,"level":3,"size":12.},
 "vn_magpie":{"title":"Сорока","role":"support","hp":62.,"speed":60.,"cost":3,"level":4,"size":12.},
 "vn_thunder":{"title":"Гром","role":"heavy","hp":125.,"speed":42.,"cost":4,"level":5,"size":14.},
 "vn_gong":{"title":"Гонг","role":"warning_event","hp":42.,"speed":100.,"cost":4,"level":4,"size":11.},
 "vn_elder":{"title":"Старший","role":"commander","hp":108.,"speed":54.,"cost":5,"level":6,"size":13.}
}
const EXCLUDED_MODIFIERS:Array[String]=["agent_purple","rotten_mire","lair","horde","infected_nest","vc_sniper"]
static func is_unit(id:String)->bool:return ROSTER.has(id)
static func allowed(id:String,level:int)->bool:return is_unit(id) and int(ROSTER[id].level)<=level
static func eligible(level:int)->Array[String]:
 var out:Array[String]=[]
 for id in IDS:
  if allowed(id,level):out.append(id)
 return out
static func operation_pool()->Array[Dictionary]:
 var names:Dictionary={
  "boss":["vn_return_log","СТАРЫЙ ШТАБ","Восстановите учётную запись маяка и найдите командира отряда."],
  "upload":["vn_archive","АРХИВ У РЕКИ","Настройте терминал, доставьте запись и дождитесь её чтения."],
  "destroy":["vn_depot","ЗАБРОШЕННЫЙ СКЛАД","Найдите ведомости и подтвердите итоговый учёт груза."],
  "escort":["vn_crossing","ПЕРЕПРАВА Р-3","Проверьте маршрут, доставьте груз и сопроводите транспорт."],
  "rescue":["vn_missing","ПРОПАВШИЙ СВЯЗНОЙ","Найдите потерявшегося NPC и сопроводите его к площадке."],
  "search":["vn_lost_cargo","ПОТЕРЯННЫЙ ГРУЗ","Восстановите положение маяка, соберите находки и выдайте отчёт."],
  "breach":["vn_station","ПОКИНУТАЯ СТАНЦИЯ","Проверьте документы и доставьте схему к пункту учёта."],
  "blackbox_hack":["vn_memory","МОДУЛЬ СВЯЗИ","Найдите модуль и восстановите записи на терминале."],
  "flag":["vn_marker","МЕТКА ДЕЛЬТЫ","Подготовьте площадку, зарегистрируйте маяк и дождитесь подтверждения."]
 }
 var out:Array[Dictionary]=[]
 for item in MissionTypes.OBJECTIVES:
  var mode:=str(item.mode)
  if not names.has(mode):continue
  var clone:=item.duplicate(true);var row:Array=names[mode]
  clone.id=row[0];clone.title=row[1];clone.desc=row[2];out.append(clone)
 out.append({"id":"vn_trail","title":"ТРИ МЕТКИ ДЕЛЬТЫ","desc":"Прочитайте три полевые метки, заберите записи после обработки и подтвердите маршрут на полевом столе.","icon":"radio","mode":"vn_trail","color":Color("#bdaa70"),"time":125.,"count":3,"radius":0.,"zone_radius":75.})
 return out
static func convert(id:String,level:int)->String:
 if is_unit(id):return id if allowed(id,level) else "vn_bamboo"
 var mapping:Dictionary={"zombie":"vn_bamboo","normal":"vn_bamboo","runner":"vn_shadow","runner_special":"vn_shadow","screamer":"vn_magpie","spitter":"vn_weaver","swamper":"vn_shadow","bomber":"vn_gong","brute":"vn_thunder","tank":"vn_thunder","queen":"vn_elder","devil":"vn_elder"}
 var result:=str(mapping.get(id,"vn_bamboo"))
 return result if allowed(result,level) else "vn_bamboo"
static func squad(level:int,budget:int,rng:RandomNumberGenerator,_biome:String)->Array[String]:
 var out:Array[String]=[]
 var pool:=eligible(level);var remaining:=budget
 if remaining>=2:out.append("vn_bamboo");remaining-=2
 while remaining>0 and out.size()<4:
  var choices:Array[String]=[]
  for id in pool:
   if int(ROSTER[id].cost)>remaining:continue
   if id!="vn_bamboo" and out.has(id):continue
   choices.append(id)
  if choices.is_empty():break
  var pick:String=choices[rng.randi_range(0,choices.size()-1)]
  out.append(pick);remaining-=int(ROSTER[pick].cost)
 return out
static func patrol_members(level:int,group_index:int,seed_value:int)->Array[String]:
 var pool:=eligible(level)
 var member:String=pool[posmod(group_index+posmod(seed_value,pool.size()),pool.size())]
 return ["vn_bamboo",member]
static func objective_member(level:int,ordinal:int,value:int)->String:
 var pool:=eligible(level)
 return pool[posmod(ordinal+posmod(value,pool.size()),pool.size())]
static func regional_terminal_offer(offer:Dictionary)->Dictionary:
 if offer.is_empty():return offer
 var result:=offer.duplicate(true)
 var heading:=str(result.get("title",""))
 result["title"]="Р-3 · "+heading.replace("С-7","Р-3").replace("РАНЧ ХЭНД","ДЕЛЬТА").replace("РАНЧ-ХЭНД","ДЕЛЬТА")
 if result.has("record"):
  var records:Array=result["record"]
  for i in records.size():records[i]=str(records[i]).replace("ДЕЛЬТА-9","Р-3").replace("РАНЧ ХЭНД","Р-3")
 return result
