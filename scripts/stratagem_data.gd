class_name StratagemData
extends RefCounted

## Static definitions for general stratagems (DESIGN_HD1_VIETNAM.md §10.2).

# Canonical progression for selectable in-game calls, independent of
# similarly named inventory items. The three general calls are always issued.
const REQUIRED_RANKS:Dictionary={
	"reinforce":1,"resupply":1,"extraction":1,
	"turret_m60":1,"barricade_sandbags":1,"flare":1,"artillery_105":1,
	"prc25":6,"flak_m69":4,"pack_supply":2,"pack_medical":3,"pack_repair":4,"pack_survey":7,"pack_courier":6,"pack_screen":9,"field_lantern":3,"field_lure":4,"field_lotus":6,"field_stasis":7,"field_stretcher":11,"field_relay":8,"field_crossing":6,"support_smoke":8,"transport_evacuator":14,"bird_dog":5,"jeep_m151":4,
	"turret_m2":8,"napalm_f4":9,"m79":10,"m60":8,"turret_mortar":12,
	"flamethrower_m2a1":11,"ac47_spooky":16,"furry_mech":20,
	"agent_orange":15,"turret_flamer":17,"turret_rocket":21,"b52":23,"m67":25
}
# Rank table from 1.4.15, only for one-time save migration and legacy ownership.
const LEGACY_REQUIRED_RANKS:Dictionary={
	"reinforce":1,"resupply":1,"extraction":1,
	"turret_m60":1,"barricade_sandbags":1,"flare":1,"artillery_105":1,
	"prc25":2,"flak_m69":2,"pack_supply":2,"pack_medical":3,"pack_repair":4,"pack_survey":5,"pack_courier":6,"pack_screen":9,"field_lantern":3,"field_lure":4,"field_lotus":5,"field_stasis":7,"field_stretcher":7,"field_relay":8,"field_crossing":6,"support_smoke":8,"transport_evacuator":11,"bird_dog":3,"jeep_m151":4,
	"turret_m2":5,"napalm_f4":5,"m79":6,"m60":8,"turret_mortar":10,
	"flamethrower_m2a1":11,"ac47_spooky":12,"furry_mech":13,
	"agent_orange":15,"turret_flamer":17,"turret_rocket":19,"b52":20,"m67":23
}
const RETIRED_FIELD_IDS:Array[String]=["pack_courier","field_lantern","field_lure","field_relay","field_crossing","support_smoke"]
const STARTER_STRATAGEMS:Array[String]=["turret_m60","barricade_sandbags","flare","artillery_105"]

static func required_rank(id:String)->int:
	return int(REQUIRED_RANKS.get(id,99))

static func unlocked_at_rank(id:String,rank:int,owned:Array=[])->bool:
	return STRATAGEMS.has(id) and id not in RETIRED_FIELD_IDS and (required_rank(id)<=rank or (id in owned and int(LEGACY_REQUIRED_RANKS.get(id,99))<=rank))

static func selectable_ids()->Array[String]:
	var out:Array[String]=[]
	out.append_array(get_turret_ids());out.append_array(get_strike_ids());out.append_array(get_equipment_ids())
	return out

static func unlocked_selectable(rank:int,owned:Array=[])->Array[String]:
	var out:Array[String]=[]
	for id in selectable_ids():
		if unlocked_at_rank(id,rank,owned):out.append(id)
	out.sort_custom(func(a:String,b:String)->bool:return required_rank(a)<required_rank(b))
	return out

static func normalize_selection(ids:Array,rank:int,owned:Array=[])->Array[String]:
	var pool:=unlocked_selectable(rank,owned)
	var result:Array[String]=["","","",""]
	for i in mini(4,ids.size()):
		var id:=str(ids[i])
		if id in pool and not id in result:result[i]=id
	for i in 4:
		if not result[i].is_empty():continue
		for candidate in pool:
			if not candidate in result:result[i]=candidate;break
	return result

const DIR_UP := "U"
const DIR_DOWN := "D"
const DIR_LEFT := "L"
const DIR_RIGHT := "R"

const DIR_ARROWS: Dictionary = {
	"U": "↑",
	"D": "↓",
	"L": "←",
	"R": "→"
}

const STRATAGEMS: Dictionary = {
	"reinforce": {
		"id": "reinforce",
		"name": "Призвать подкрепление",
		"combo": ["U", "D", "R", "L", "U"],
		"cooldown": 0.0,
		"delay": 4.0,
		"max_uses": -1,
		"category": "general",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.25, 0.72, 1.0)
	},
	"resupply": {
		"id": "resupply",
		"name": "Ящик снабжения",
		"combo": ["D", "D", "U", "R"],
		"cooldown": 150.0,
		"delay": 3.5,
		"max_uses": -1,
		"category": "general",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.25, 0.92, 0.45)
	},
	"extraction": {
		"id": "extraction",
		"name": "Эвакуация",
		"combo": ["U", "D", "R", "L", "U", "U"],
		"cooldown": 0.0,
		"delay": 2.0,
		"max_uses": -1,
		"category": "general",
		"is_air_support": false,
		"requires_extraction": true,
		"smoke_color": Color(1.0, 0.85, 0.25)
	},
	"turret_m60": {
		"id": "turret_m60",
		"name": "Пулемётная турель M60",
		"combo": ["D", "U", "R", "R", "U"],
		"cooldown": 120.0,
		"delay": 3.5,
		"max_uses": -1,
		"category": "turret",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.35, 0.85, 0.45)
	},
	"turret_m2": {
		"id": "turret_m2",
		"name": "Тяжёлая турель M2 «Ма Дьюс»",
		"combo": ["D", "U", "R", "L", "D"],
		"cooldown": 150.0,
		"delay": 3.5,
		"max_uses": -1,
		"category": "turret",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.28, 0.78, 0.55)
	},
	"turret_flamer": {
		"id": "turret_flamer",
		"name": "Огнемётная турель",
		"combo": ["D", "U", "R", "D", "R"],
		"cooldown": 140.0,
		"delay": 3.5,
		"max_uses": -1,
		"category": "turret",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.95, 0.52, 0.2)
	},
	"turret_mortar": {
		"id": "turret_mortar",
		"name": "Миномётная позиция M29",
		"combo": ["D", "U", "R", "R", "D"],
		"cooldown": 160.0,
		"delay": 3.5,
		"max_uses": -1,
		"category": "turret",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.85, 0.72, 0.25)
	},
	"turret_rocket": {
		"id": "turret_rocket",
		"name": "Ракетная турель M72 LAW",
		"combo": ["D", "U", "R", "R", "L"],
		"cooldown": 180.0,
		"delay": 3.5,
		"max_uses": -1,
		"category": "turret",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.9, 0.35, 0.3)
	},
	"barricade_sandbags": {
		"id": "barricade_sandbags",
		"name": "Сторожевой мешок-заграждение",
		"combo": ["D", "D", "L", "R"],
		"cooldown": 60.0,
		"delay": 2.5,
		"max_uses": -1,
		"category": "turret",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.76, 0.66, 0.46)
	},
	"napalm_f4": {
		"id": "napalm_f4",
		"name": "Напалм F-4",
		"combo": ["R", "R", "D", "L", "R", "D"],
		"cooldown": 120.0,
		"delay": 3.0,
		"max_uses": -1,
		"category": "strike",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(1.0, 0.45, 0.12)
	},
	"b52": {
		"id": "b52",
		"name": "Ковровая бомбардировка B-52",
		"combo": ["R", "D", "L", "U", "R", "D"],
		"cooldown": 0.0,
		"delay": 8.0,
		"max_uses": 1,
		"category": "strike",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.95, 0.2, 0.15)
	},
	"ac47_spooky": {
		"id": "ac47_spooky",
		"name": "AC-47 «Спуки»",
		"combo": ["R", "R", "U", "D"],
		"cooldown": 180.0,
		"delay": 3.0,
		"max_uses": -1,
		"category": "strike",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(1.0, 0.85, 0.25)
	},
	"artillery_105": {
		"id": "artillery_105",
		"name": "Артобстрел 105мм",
		"combo": ["R", "D", "R", "D", "R", "D"],
		"cooldown": 180.0,
		"delay": 4.0,
		"max_uses": -1,
		"category": "strike",
		"is_air_support": false,
		"requires_extraction": false,
		"smoke_color": Color(0.9, 0.55, 0.2)
	},
	"flare": {
		"id": "flare",
		"name": "Осветительная ракета",
		"combo": ["U", "U", "R"],
		"cooldown": 45.0,
		"delay": 1.0,
		"max_uses": -1,
		"category": "strike",
		"is_air_support": false,
		"requires_extraction": false,
		"smoke_color": Color(1.0, 0.96, 0.65)
	},
	"bird_dog": {
		"id": "bird_dog",
		"name": "Разведчик Bird Dog",
		"combo": ["U", "R", "D", "R"],
		"cooldown": 120.0,
		"delay": 2.0,
		"max_uses": -1,
		"category": "strike",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.4, 0.85, 1.0)
	},
	"agent_orange": {
		"id": "agent_orange",
		"name": "Агент Оранжевый",
		"combo": ["R", "U", "U", "D"],
		"cooldown": 160.0,
		"delay": 3.0,
		"max_uses": -1,
		"category": "strike",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.95, 0.6, 0.1)
	},
	"m60": {
		"id": "m60",
		"name": "Пулемёт M60",
		"combo": ["D", "L", "D", "U", "R"],
		"cooldown": 180.0,
		"delay": 3.0,
		"max_uses": -1,
		"category": "equipment",
		"weapon": "m60",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.35, 0.78, 0.95)
	},
	"flamethrower_m2a1": {
		"id": "flamethrower_m2a1",
		"name": "Огнемёт M2A1",
		"combo": ["D", "L", "U", "D", "U"],
		"cooldown": 180.0,
		"delay": 3.0,
		"max_uses": -1,
		"category": "equipment",
		"weapon": "flamethrower_m2a1",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.95, 0.55, 0.2)
	},
	"m79": {
		"id": "m79",
		"name": "Гранатомёт M79",
		"combo": ["D", "L", "U", "L", "D"],
		"cooldown": 150.0,
		"delay": 3.0,
		"max_uses": -1,
		"category": "equipment",
		"weapon": "m79",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.85, 0.75, 0.3)
	},
	"m67": {
		"id": "m67",
		"name": "Безоткатка M67",
		"combo": ["D", "L", "R", "R", "L"],
		"cooldown": 120.0,
		"delay": 3.0,
		"max_uses": -1,
		"category": "equipment",
		"weapon": "m67",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.9, 0.45, 0.35)
	},
	"pack_supply": {"id":"pack_supply","name":"Ранец «Тыловик»","combo":["D","R","U","L"],"cooldown":150.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.64,.79,.43)},
	"pack_medical": {"id":"pack_medical","name":"Ранец «Шов»","combo":["D","R","U","R"],"cooldown":180.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.77,.85,.58)},
	"pack_repair": {"id":"pack_repair","name":"Ранец «Клёпка»","combo":["D","R","U","D"],"cooldown":200.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.82,.71,.44)},
	"pack_survey": {"id":"pack_survey","name":"Ранец «Фара»","combo":["D","R","L","U"],"cooldown":160.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.48,.75,.66)},
	"field_lantern": {"id":"field_lantern","name":"Полевой прожектор","combo":["D","R","L","D"],"cooldown":120.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.77,.75,.49)},
	"field_lure": {"id":"field_lure","name":"Шумовой маяк","combo":["D","R","L","R"],"cooldown":110.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.77,.75,.49)},
	"field_lotus": {"id":"field_lotus","name":"Колючий лотос","combo":["D","R","L","L"],"cooldown":160.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.65,.73,.60)},
	"field_stasis": {"id":"field_stasis","name":"Заграждение «Порог»","combo":["D","R","U","U"],"cooldown":160.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.65,.73,.60)},
	"field_stretcher": {"id":"field_stretcher","name":"Носилки","combo":["D","R","D","L"],"cooldown":150.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.77,.82,.59)},
	"field_relay": {"id":"field_relay","name":"Ретранслятор","combo":["D","R","D","U"],"cooldown":180.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.65,.80,.58)},
	"field_crossing": {"id":"field_crossing","name":"Переправа","combo":["D","R","R","D"],"cooldown":200.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.77,.74,.57)},
	"support_smoke": {"id":"support_smoke","name":"Туман связи","combo":["D","R","R","L"],"cooldown":150.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.65,.73,.60)},
	"transport_evacuator": {"id":"transport_evacuator","name":"Санитарный транспорт","combo":["D","R","R","R"],"cooldown":240.,"delay":5.,"max_uses":2,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.77,.82,.59)},
	"pack_courier": {"id":"pack_courier","name":"Ранец «Связка»","combo":["D","R","D","D"],"cooldown":160.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.77,.74,.57)},
	"pack_screen": {"id":"pack_screen","name":"Ранец «Заслон»","combo":["D","R","R","U"],"cooldown":220.,"delay":2.5,"max_uses":-1,"category":"equipment","is_air_support":true,"requires_extraction":false,"smoke_color":Color(.65,.73,.60)},
	"prc25": {
		"id": "prc25",
		"name": "Рация PRC-25 (−30% КД)",
		"combo": ["D", "D", "U", "U"],
		"cooldown": 240.0,
		"delay": 2.0,
		"max_uses": -1,
		"category": "equipment",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.3, 0.9, 0.8)
	},
	"flak_m69": {
		"id": "flak_m69",
		"name": "Бронежилет M69",
		"combo": ["D", "R", "D", "R"],
		"cooldown": 180.0,
		"delay": 2.0,
		"max_uses": -1,
		"category": "equipment",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.55, 0.75, 0.5)
	},
	"jeep_m151": {
		"id": "jeep_m151",
		"name": "Джип M151",
		"combo": ["L", "D", "R", "D", "R", "D", "U"],
		"cooldown": 240.0,
		"delay": 5.0,
		"max_uses": 2,
		"category": "equipment",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.7, 0.65, 0.4)
	},
	"furry_mech": {
		"id": "furry_mech",
		"name": "Фурри-мех «Рысь»",
		"combo": ["U", "L", "U", "R", "D"],
		"cooldown": 240.0,
		"delay": 5.0,
		"max_uses": 2,
		"category": "equipment",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.45, 0.88, 0.95)
	}
}


static func get_stratagem(id: String) -> Dictionary:
	return STRATAGEMS.get(id, {})


static func get_general_ids() -> Array[String]:
	return ["reinforce", "resupply", "extraction"]


static func get_turret_ids() -> Array[String]:
	return [
		"turret_m60",
		"turret_m2",
		"turret_flamer",
		"turret_mortar",
		"turret_rocket",
		"barricade_sandbags"
	]


static func get_strike_ids() -> Array[String]:
	return [
		"napalm_f4",
		"b52",
		"ac47_spooky",
		"artillery_105",
		"flare",
		"bird_dog",
		"agent_orange"
	]


static func get_equipment_ids() -> Array[String]:
	return [
		"m60",
		"flamethrower_m2a1",
		"m79",
		"m67",
		"prc25",
		"flak_m69",
		"pack_supply",
		"pack_medical",
		"pack_repair",
		"pack_survey",
		"pack_screen",
		"field_lotus",
		"field_stasis",
		"field_stretcher",
		"transport_evacuator",
		"jeep_m151",
		"furry_mech"
	]


static func format_combo(combo: Array) -> String:
	var parts: Array[String] = []
	for d in combo:
		var key := str(d)
		parts.append(str(DIR_ARROWS.get(key, key)))
	return "".join(parts)


const ICON_DIR := "res://assets/stratagems/"
const _LORE_SCRIPT = preload("res://scripts/lore_data.gd")

const TROPHY_IDS: Array[String] = [
	"trophy_dog_tag",
	"trophy_secret_map",
	"trophy_radio_part"
]


## UI recognition palette; the physical smoke effect keeps its own color.
static func category_color(id: String) -> Color:
	match str(get_stratagem(id).get("category", "general")):
		"equipment": return Color("80bbd6")
		"strike": return Color("e58770")
		"turret": return Color("a0c779")
		_: return Color("dfc37f")


# Catalogue symbols and physical sprites deliberately have separate paths.
const FIELD_EQUIPMENT_IDS:Array[String]=["pack_supply","pack_medical","pack_repair","pack_survey","pack_courier","pack_screen","field_lantern","field_lure","field_lotus","field_stasis","field_stretcher","field_relay","field_crossing","support_smoke","transport_evacuator"]

static func get_icon_path(id: String) -> String:
	if id in FIELD_EQUIPMENT_IDS or id=="resupply":
		return ICON_DIR + "catalog/" + id + ".svg"
	return ICON_DIR + id + (".svg" if id == "artillery_105" else ".png")


static func load_icon(id: String) -> Texture2D:
	var path := get_icon_path(id)
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func load_field_art(id:String)->Texture2D:
	if id not in FIELD_EQUIPMENT_IDS:return null
	var path:=ICON_DIR+id+".svg"
	if ResourceLoader.exists(path):return load(path) as Texture2D
	return null


static func get_lore(stratagem_id: String) -> String:
	return String(_LORE_SCRIPT.get_stratagem_lore(stratagem_id))
