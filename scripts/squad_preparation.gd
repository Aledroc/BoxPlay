extends RefCounted
## Mission-only team choices. No equipment replacement or rank purchase.
const IDS:Array[String]=["march","medic","survey","logistics","link_route","buddy_med","crew_logistics","recovery_team","crew_vehicle","shared_focus"]
const RANKS:Dictionary={"march":1,"medic":1,"survey":2,"logistics":3,"link_route":4,"buddy_med":5,"crew_logistics":6,"recovery_team":8,"crew_vehicle":10,"shared_focus":12}
static func required_rank(id:String)->int:
 return 1 if id.is_empty() else int(RANKS.get(id,99))
static func unlocked_at_rank(id:String,rank:int)->bool:
 return id.is_empty() or (IDS.has(id) and required_rank(id)<=rank)
static func sanitize_at_rank(raw:Variant,rank:int)->String:
 var id:=sanitize(raw)
 return id if unlocked_at_rank(id,rank) else ""

const DEFINITIONS:Dictionary={
 "march":{"name":"МАРШЕВЫЙ РИТМ","short":"МАРШ","detail":"Выносливость каждого участника +15%.","icon":"res://assets/lobby/squad_preparation/march.svg"},
 "medic":{"name":"ПОЛЕВАЯ ПЕРЕВЯЗКА","short":"САНИТАР","detail":"Лечение себя и помощь союзнику на 20% быстрее.","icon":"res://assets/lobby/squad_preparation/medic.svg"},
 "survey":{"name":"КАРТА МАРШРУТОВ","short":"РАЗВЕДКА","detail":"Подтверждённое обнаружение находок и полевых припасов: 420 вместо 300 игровых единиц.","icon":"res://assets/lobby/squad_preparation/survey.svg"},
 "logistics":{"name":"ЗАПАС КЛЁПКИ","short":"ПРИПАСЫ","detail":"Один дополнительный конечный подсумок в доступной точке карты.","icon":"res://assets/missions/field_supply_satchel.svg"},
 "link_route":{"name":"СВЯЗНОЙ","short":"СВЯЗЬ","detail":"При двух живых бойцах общая отметка маршрута остаётся 14 вместо 8 секунд. Не раскрывает врагов или цели.","icon":"res://assets/lobby/squad_preparation/link_route.svg"},
 "buddy_med":{"name":"МЕДИЦИНСКАЯ ПАРА","short":"ПАРА","detail":"Полевая помощь напарнику на 15% быстрее. С перевязкой бонус ограничен 35%. Личное лечение без бонуса.","icon":"res://assets/lobby/squad_preparation/buddy_med.svg"},
 "crew_logistics":{"name":"ТЫЛОВАЯ СВЯЗКА","short":"ТЫЛ","detail":"Один общий конечный подсумок снабжения рядом с высадкой. Не добавляет личные ресурсы каждому бойцу.","icon":"res://assets/lobby/squad_preparation/crew_logistics.svg"},
 "recovery_team":{"name":"ЭВАКУАЦИОННАЯ ПАРА","short":"НОСИЛКИ","detail":"Совместное сопровождение на полевых носилках на 10% быстрее. Одиночный темп и награда не меняются.","icon":"res://assets/lobby/squad_preparation/recovery_team.svg"},
 "crew_vehicle":{"name":"ТЕХОТДЕЛ","short":"ЭКИПАЖ","detail":"Подтверждённое совместное обслуживание транспорта на 15% быстрее. Одиночный темп и боезапас без изменений.","icon":"res://assets/lobby/squad_preparation/crew_vehicle.svg"},
 "shared_focus":{"name":"ВЗАИМНАЯ ОРИЕНТИРОВКА","short":"СВЕРКА","detail":"Подтверждённая взаимопомощь даёт один 15% бонус времени следующего совместного действия на 20 с; восстановление 32 с. Личные действия без бонуса.","icon":"res://assets/lobby/squad_preparation/shared_focus.svg"}
}
static func sanitize(raw:Variant)->String:
 return str(raw) if raw is String and IDS.has(raw) else ""
static func definition(id:String)->Dictionary:
 return DEFINITIONS.get(id,{"name":"БЕЗ УСИЛЕНИЯ","short":"—","detail":"Обычные правила операции. Можно не выбирать.","icon":""})
static func icon(id:String)->Texture2D:
 var path:=str(definition(id).icon)
 return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
static func active_from_profiles(profiles:Dictionary)->Array[String]:
 # Frozen host manifest, not mutable per-peer selections/late-join profile.
 var result:Array[String]=[]
 var host:Variant=profiles.get(1,profiles.get("1",{}))
 if not host is Dictionary:return result
 var raw:Variant=host.get("active_supports",[])
 if raw is Array:
  for id in raw:
   var accepted:=sanitize(id)
   if not accepted.is_empty() and not result.has(accepted):result.append(accepted)
 return result
static func freeze(profiles:Dictionary,slots:Array)->Array[String]:
 var result:Array[String]=[]
 for slot in slots:
  var profile:Variant=profiles.get(int(slot),{})
  if not profile is Dictionary:continue
  var id:=sanitize_at_rank(profile.get("support",""),int(profile.get("rank",1)))
  if not id.is_empty() and not result.has(id):result.append(id)
 return result
