class_name StratagemData
extends RefCounted

## Static definitions for general stratagems (DESIGN_HD1_VIETNAM.md §10.2).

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
		"cooldown": 90.0,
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
		"cooldown": 180.0,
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
		"cooldown": 240.0,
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
		"cooldown": 200.0,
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
		"cooldown": 240.0,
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
		"cooldown": 300.0,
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
		"cooldown": 150.0,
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
		"cooldown": 300.0,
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
		"cooldown": 240.0,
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
		"name": "Осколочные гранаты M67",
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
		"cooldown": 300.0,
		"delay": 5.0,
		"max_uses": 1,
		"category": "equipment",
		"is_air_support": true,
		"requires_extraction": false,
		"smoke_color": Color(0.7, 0.65, 0.4)
	},
	"furry_mech": {
		"id": "furry_mech",
		"name": "Фурри-мех «Рысь»",
		"combo": ["U", "L", "U", "R", "D"],
		"cooldown": 300.0,
		"delay": 5.0,
		"max_uses": 1,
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


static func get_icon_path(id: String) -> String:
	return ICON_DIR + id + (".svg" if id=="artillery_105" else ".png")


static func load_icon(id: String) -> Texture2D:
	var path := get_icon_path(id)
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func get_lore(stratagem_id: String) -> String:
	return String(_LORE_SCRIPT.get_stratagem_lore(stratagem_id))
