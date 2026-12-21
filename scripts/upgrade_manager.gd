class_name UpgradeManager
extends RefCounted

## Static upgrade definitions (weapons & stratagems) and purchase helpers.
## All prices live here (DESIGN_HD1_VIETNAM.md §12.2, §12.3, §17.6).

const COST_WEAPON_L1: Dictionary = {"dogtag": 3}
const COST_WEAPON_L2: Dictionary = {"dogtag": 6, "intel": 1}
const COST_WEAPON_L3: Dictionary = {"dogtag": 10, "intel": 3}
const COST_WEAPON_L4: Dictionary = {"intel": 4, "blackbox": 1}

const COST_STRAT_L1: Dictionary = {"dogtag": 4}
const COST_STRAT_L2: Dictionary = {"dogtag": 8, "intel": 2}
const COST_STRAT_L3: Dictionary = {"intel": 4, "blackbox": 1}

const WEAPON_UPGRADES: Dictionary = {
	"pistol": {
		"id": "pistol",
		"name": "Пистолет M1911",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Увеличенный магазин", "desc": "+20% скорострельности", "cost": COST_WEAPON_L1, "effects": {"fire_rate_mult": 0.85}},
			{"level": 2, "title": "Усиленный заряд", "desc": "+25% урона", "cost": COST_WEAPON_L2, "effects": {"damage_mult": 1.25}},
			{"level": 3, "title": "Длинная дальность", "desc": "+25% дальности", "cost": COST_WEAPON_L3, "effects": {"range_mult": 1.25}},
			{"level": 4, "title": "Двойной спуск", "desc": "+35% урона, быстрее огонь", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.35, "fire_rate_mult": 0.8}}
		]
	},
	"shotgun": {
		"id": "shotgun",
		"name": "Дробовик Ithaca 37",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Чок", "desc": "−25% разброса", "cost": COST_WEAPON_L1, "effects": {"spread_mult": 0.75}},
			{"level": 2, "title": "Увеличенный патронташ", "desc": "+30% боезапаса", "cost": COST_WEAPON_L2, "effects": {"ammo_mult": 1.3}},
			{"level": 3, "title": "Магнум-патрон", "desc": "+30% урона", "cost": COST_WEAPON_L3, "effects": {"damage_mult": 1.3}},
			{"level": 4, "title": "Флешетты", "desc": "+25% дальности и урона", "cost": COST_WEAPON_L4, "effects": {"range_mult": 1.25, "damage_mult": 1.25}}
		]
	},
	"uzi": {
		"id": "uzi",
		"name": "ПП Uzi / M16",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Магазин +20%", "desc": "+20% боезапаса", "cost": COST_WEAPON_L1, "effects": {"ammo_mult": 1.2}},
			{"level": 2, "title": "Быстрая перезарядка", "desc": "+15% скорострельности", "cost": COST_WEAPON_L2, "effects": {"fire_rate_mult": 0.85}},
			{"level": 3, "title": "Пробитие", "desc": "+25% урона", "cost": COST_WEAPON_L3, "effects": {"damage_mult": 1.25}},
			{"level": 4, "title": "Зажигательные", "desc": "+30% урона и дальности", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.3, "range_mult": 1.15}}
		]
	},
	"grenade": {
		"id": "grenade",
		"name": "Гранаты M26",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Подсумок", "desc": "+30% запаса", "cost": COST_WEAPON_L1, "effects": {"ammo_mult": 1.3}},
			{"level": 2, "title": "Усиленный радиус", "desc": "Увеличенный взрыв", "cost": COST_WEAPON_L2, "effects": {"bigger_bang_bonus": 1}},
			{"level": 3, "title": "Кластер", "desc": "Осколочное разделение", "cost": COST_WEAPON_L3, "effects": {"cluster_explode": 1}},
			{"level": 4, "title": "Белый фосфор", "desc": "+40% урона взрыва", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.4}}
		]
	},
	"barrel": {
		"id": "barrel",
		"name": "Бочки / Взрывчатка",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Тонкая стенка", "desc": "Увеличенный радиус", "cost": COST_WEAPON_L1, "effects": {"bigger_bang_bonus": 1}},
			{"level": 2, "title": "Усиленная смесь", "desc": "+30% урона", "cost": COST_WEAPON_L2, "effects": {"damage_mult": 1.3}},
			{"level": 3, "title": "Запас бочек", "desc": "+35% запаса", "cost": COST_WEAPON_L3, "effects": {"ammo_mult": 1.35}},
			{"level": 4, "title": "Напалм-бочка", "desc": "+40% урона и кластер", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.4, "cluster_explode": 1}}
		]
	},
	"mine": {
		"id": "mine",
		"name": "Мины M18 Claymore",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Доп. комплект", "desc": "+30% запаса", "cost": COST_WEAPON_L1, "effects": {"ammo_mult": 1.3}},
			{"level": 2, "title": "Широкая дуга", "desc": "Увеличенный взрыв", "cost": COST_WEAPON_L2, "effects": {"bigger_bang_bonus": 1}},
			{"level": 3, "title": "Усиленный заряд", "desc": "+30% урона", "cost": COST_WEAPON_L3, "effects": {"damage_mult": 1.3}},
			{"level": 4, "title": "Кассетный подрыв", "desc": "Вторичная детонация", "cost": COST_WEAPON_L4, "effects": {"cluster_explode": 1}}
		]
	},
	"rocket": {
		"id": "rocket",
		"name": "Ракетница M72 LAW",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Ускоритель", "desc": "+20% дальности", "cost": COST_WEAPON_L1, "effects": {"range_mult": 1.2}},
			{"level": 2, "title": "Доп. тубусы", "desc": "+30% боезапаса", "cost": COST_WEAPON_L2, "effects": {"ammo_mult": 1.3}},
			{"level": 3, "title": "Кумулятивная БЧ", "desc": "+35% урона", "cost": COST_WEAPON_L3, "effects": {"damage_mult": 1.35}},
			{"level": 4, "title": "Тяжёлый фугас", "desc": "Увеличенный взрыв", "cost": COST_WEAPON_L4, "effects": {"bigger_bang_bonus": 1, "damage_mult": 1.2}}
		]
	},
	"railgun": {
		"id": "railgun",
		"name": "Винтовка M14 / Рельса",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Конденсаторы", "desc": "+15% скорострельности", "cost": COST_WEAPON_L1, "effects": {"fire_rate_mult": 0.85}},
			{"level": 2, "title": "Энергоблок", "desc": "+25% боезапаса", "cost": COST_WEAPON_L2, "effects": {"ammo_mult": 1.25}},
			{"level": 3, "title": "Сверхзаряд", "desc": "+35% урона", "cost": COST_WEAPON_L3, "effects": {"damage_mult": 1.35}},
			{"level": 4, "title": "Резонанс", "desc": "+30% дальности и урона", "cost": COST_WEAPON_L4, "effects": {"range_mult": 1.3, "damage_mult": 1.3}}
		]
	},
	"m60": {
		"id": "m60",
		"name": "Пулемёт M60",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Сошки", "desc": "−30% разброса", "cost": COST_WEAPON_L1, "effects": {"spread_mult": 0.7}},
			{"level": 2, "title": "Лента 200", "desc": "+40% боезапаса", "cost": COST_WEAPON_L2, "effects": {"ammo_mult": 1.4}},
			{"level": 3, "title": "Быстрая смена ствола", "desc": "+15% скорострельности", "cost": COST_WEAPON_L3, "effects": {"fire_rate_mult": 0.85}},
			{"level": 4, "title": "Трассеры", "desc": "+35% урона", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.35}}
		]
	},
	"flamethrower": {
		"id": "flamethrower",
		"name": "Огнемёт M2A1",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Сопло высокого давления", "desc": "+25% дальности", "cost": COST_WEAPON_L1, "effects": {"range_mult": 1.25}},
			{"level": 2, "title": "Доп. баллон", "desc": "+35% топлива", "cost": COST_WEAPON_L2, "effects": {"ammo_mult": 1.35}},
			{"level": 3, "title": "Липкая смесь", "desc": "+25% урона", "cost": COST_WEAPON_L3, "effects": {"damage_mult": 1.25}},
			{"level": 4, "title": "Синее пламя", "desc": "+50% урона", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.5}}
		]
	},
	"m79": {
		"id": "m79",
		"name": "Гранатомёт M79 «Тампер»",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Бандольера", "desc": "+30% запаса", "cost": COST_WEAPON_L1, "effects": {"ammo_mult": 1.3}},
			{"level": 2, "title": "Дальномер", "desc": "+20% дальности", "cost": COST_WEAPON_L2, "effects": {"range_mult": 1.2}},
			{"level": 3, "title": "Осколочная БЧ", "desc": "Увеличенный взрыв", "cost": COST_WEAPON_L3, "effects": {"bigger_bang_bonus": 1}},
			{"level": 4, "title": "Термобарика", "desc": "+40% урона", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.4}}
		]
	},
	"m67": {
		"id": "m67",
		"name": "Безоткатка M67",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Доп. выстрелы", "desc": "+30% боезапаса", "cost": COST_WEAPON_L1, "effects": {"ammo_mult": 1.3}},
			{"level": 2, "title": "Бронебойный снаряд", "desc": "+30% урона", "cost": COST_WEAPON_L2, "effects": {"damage_mult": 1.3}},
			{"level": 3, "title": "Быстрая перезарядка", "desc": "+20% скорострельности", "cost": COST_WEAPON_L3, "effects": {"fire_rate_mult": 0.8}},
			{"level": 4, "title": "Тандемная БЧ", "desc": "+40% урона и взрыв", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.4, "bigger_bang_bonus": 1}}
		]
	}
}

const STRATAGEM_UPGRADES: Dictionary = {
	"reinforce": {
		"id": "reinforce",
		"name": "Подкрепление (Huey)",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Быстрый вылет", "desc": "−20% времени ожидания", "cost": COST_STRAT_L1, "effects": {"delay_mult": 0.8}},
			{"level": 2, "title": "Резервный борт", "desc": "−20% перезарядки", "cost": COST_STRAT_L2, "effects": {"cooldown_mult": 0.8}},
			{"level": 3, "title": "Приоритет эвакуации", "desc": "−15% КД и задержки", "cost": COST_STRAT_L3, "effects": {"cooldown_mult": 0.85, "delay_mult": 0.85}}
		]
	},
	"resupply": {
		"id": "resupply",
		"name": "Ящик снабжения",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Сброс с ходу", "desc": "−20% задержки сброса", "cost": COST_STRAT_L1, "effects": {"delay_mult": 0.8}},
			{"level": 2, "title": "Частая логистика", "desc": "−25% перезарядки", "cost": COST_STRAT_L2, "effects": {"cooldown_mult": 0.75}}
		]
	},
	"turret_m60": {
		"id": "turret_m60",
		"name": "Пулемётная турель M60",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Облегчённая станина", "desc": "−15% перезарядки", "cost": COST_STRAT_L1, "effects": {"cooldown_mult": 0.85}},
			{"level": 2, "title": "Усиленный сброс", "desc": "−20% задержки и КД", "cost": COST_STRAT_L2, "effects": {"delay_mult": 0.8, "cooldown_mult": 0.8}},
			{"level": 3, "title": "Резерв командования", "desc": "−20% перезарядки", "cost": COST_STRAT_L3, "effects": {"cooldown_mult": 0.8}}
		]
	},
	"turret_m2": {
		"id": "turret_m2",
		"name": "Тяжёлая турель M2",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Быстрая установка", "desc": "−20% задержки сброса", "cost": COST_STRAT_L1, "effects": {"delay_mult": 0.8}},
			{"level": 2, "title": "Приоритет сброса", "desc": "−20% перезарядки", "cost": COST_STRAT_L2, "effects": {"cooldown_mult": 0.8}}
		]
	},
	"turret_flamer": {
		"id": "turret_flamer",
		"name": "Огнемётная турель",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Сброс на парашюте", "desc": "−20% задержки", "cost": COST_STRAT_L1, "effects": {"delay_mult": 0.8}},
			{"level": 2, "title": "Укороченный КД", "desc": "−20% перезарядки", "cost": COST_STRAT_L2, "effects": {"cooldown_mult": 0.8}}
		]
	},
	"turret_mortar": {
		"id": "turret_mortar",
		"name": "Миномёт M29",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Сыгранный расчёт", "desc": "−15% перезарядки", "cost": COST_STRAT_L1, "effects": {"cooldown_mult": 0.85}},
			{"level": 2, "title": "Быстрый сброс", "desc": "−25% задержки", "cost": COST_STRAT_L2, "effects": {"delay_mult": 0.75}}
		]
	},
	"turret_rocket": {
		"id": "turret_rocket",
		"name": "Ракетная турель LAW",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Резервная батарея", "desc": "−15% перезарядки", "cost": COST_STRAT_L1, "effects": {"cooldown_mult": 0.85}},
			{"level": 2, "title": "Ускоренное наведение", "desc": "−20% задержки и КД", "cost": COST_STRAT_L2, "effects": {"delay_mult": 0.8, "cooldown_mult": 0.8}}
		]
	},
	"barricade_sandbags": {
		"id": "barricade_sandbags",
		"name": "Мешки с песком",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Быстрая укладка", "desc": "−25% задержки", "cost": COST_STRAT_L1, "effects": {"delay_mult": 0.75}},
			{"level": 2, "title": "Постоянный подвоз", "desc": "−25% перезарядки", "cost": COST_STRAT_L2, "effects": {"cooldown_mult": 0.75}}
		]
	},
	"napalm": {
		"id": "napalm",
		"name": "Напалм F-4 Phantom",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Дежурное звено", "desc": "−20% задержки удара", "cost": COST_STRAT_L1, "effects": {"delay_mult": 0.8}},
			{"level": 2, "title": "Дозаправка в воздухе", "desc": "−20% перезарядки", "cost": COST_STRAT_L2, "effects": {"cooldown_mult": 0.8}},
			{"level": 3, "title": "Полный вылет", "desc": "+1 доп. заряд", "cost": COST_STRAT_L3, "effects": {"extra_uses": 1}}
		]
	},
	"ac47_spooky": {
		"id": "ac47_spooky",
		"name": "Ганшип AC-47 «Спуки»",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Барражирование", "desc": "−20% перезарядки", "cost": COST_STRAT_L1, "effects": {"cooldown_mult": 0.8}},
			{"level": 2, "title": "Экстренный заход", "desc": "−25% задержки", "cost": COST_STRAT_L2, "effects": {"delay_mult": 0.75}}
		]
	},
	"artillery_105": {
		"id": "artillery_105",
		"name": "Артобстрел 105 мм",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Пристрелка", "desc": "−20% задержки залпа", "cost": COST_STRAT_L1, "effects": {"delay_mult": 0.8}},
			{"level": 2, "title": "Быстрая зарядка", "desc": "−20% перезарядки", "cost": COST_STRAT_L2, "effects": {"cooldown_mult": 0.8}}
		]
	},
	"b52_carpet": {
		"id": "b52_carpet",
		"name": "Ковровая бомбардировка B-52",
		"category": "stratagem",
		"tiers": [
			{"level": 1, "title": "Опережение курса", "desc": "−20% задержки удара", "cost": COST_STRAT_L1, "effects": {"delay_mult": 0.8}},
			{"level": 2, "title": "Вторая эскадрилья", "desc": "+1 вылет за операцию", "cost": COST_STRAT_L2, "effects": {"extra_uses": 1}}
		]
	}
}


static func get_weapon_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in WEAPON_UPGRADES.keys():
		ids.append(String(k))
	return ids


static func get_stratagem_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in STRATAGEM_UPGRADES.keys():
		ids.append(String(k))
	return ids


static func get_item_def(item_id: String) -> Dictionary:
	if WEAPON_UPGRADES.has(item_id):
		return WEAPON_UPGRADES[item_id]
	if STRATAGEM_UPGRADES.has(item_id):
		return STRATAGEM_UPGRADES[item_id]
	return {}


static func get_max_level(item_id: String) -> int:
	var def := get_item_def(item_id)
	if def.is_empty():
		return 0
	return (def.get("tiers", []) as Array).size()


static func _get_save_data() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node("SaveData"):
		return tree.root.get_node("SaveData")
	return null


static func get_level(item_id: String) -> int:
	var sd := _get_save_data()
	if sd and sd.has_method("get_upgrade_level"):
		return int(sd.get_upgrade_level(item_id))
	return 0


static func get_next_tier(item_id: String) -> Dictionary:
	var def := get_item_def(item_id)
	if def.is_empty():
		return {}
	var tiers: Array = def.get("tiers", [])
	var cur_lvl := get_level(item_id)
	if cur_lvl >= tiers.size():
		return {}
	return tiers[cur_lvl]


static func can_purchase(item_id: String) -> Dictionary:
	var def := get_item_def(item_id)
	if def.is_empty():
		return {"ok": false, "reason": "НЕИЗВЕСТНО", "cost": {}, "next_level": 0}
	var next_tier := get_next_tier(item_id)
	if next_tier.is_empty():
		return {"ok": false, "reason": "МАКС. УРОВЕНЬ", "cost": {}, "next_level": get_level(item_id)}
	var cost: Dictionary = next_tier.get("cost", {})
	var next_lvl := int(next_tier.get("level", get_level(item_id) + 1))
	var sd := _get_save_data()
	if not sd or not sd.has_method("has_trophies") or not bool(sd.has_trophies(cost)):
		return {"ok": false, "reason": "МАЛО ТРОФЕЕВ", "cost": cost, "next_level": next_lvl}
	return {"ok": true, "reason": "", "cost": cost, "next_level": next_lvl}


static func purchase_upgrade(item_id: String, persist: bool = true) -> Dictionary:
	var check := can_purchase(item_id)
	if not bool(check.get("ok", false)):
		return check
	var sd := _get_save_data()
	var cost: Dictionary = check.get("cost", {})
	var next_lvl := int(check.get("next_level", 1))
	if not bool(sd.spend_trophies(cost, false)):
		return {"ok": false, "reason": "МАЛО ТРОФЕЕВ", "cost": cost, "next_level": next_lvl}
	sd.set_upgrade_level(item_id, next_lvl, persist)
	return {"ok": true, "item_id": item_id, "level": next_lvl, "cost": cost}


static func get_weapon_modifiers(weapon_id: String) -> Dictionary:
	var mods := {
		"damage_mult": 1.0,
		"ammo_mult": 1.0,
		"fire_rate_mult": 1.0,
		"range_mult": 1.0,
		"spread_mult": 1.0,
		"bigger_bang_bonus": 0,
		"cluster_explode": 0
	}
	if not WEAPON_UPGRADES.has(weapon_id):
		return mods
	var lvl := get_level(weapon_id)
	if lvl <= 0:
		return mods
	var tiers: Array = WEAPON_UPGRADES[weapon_id].get("tiers", [])
	for i in range(mini(lvl, tiers.size())):
		var effects: Dictionary = tiers[i].get("effects", {})
		for k in ["damage_mult", "ammo_mult", "fire_rate_mult", "range_mult", "spread_mult"]:
			if effects.has(k):
				mods[k] = float(mods[k]) * float(effects[k])
		if effects.has("bigger_bang_bonus"):
			mods["bigger_bang_bonus"] = int(mods["bigger_bang_bonus"]) + int(effects["bigger_bang_bonus"])
		if effects.has("cluster_explode"):
			mods["cluster_explode"] = maxi(int(mods["cluster_explode"]), int(effects["cluster_explode"]))
	return mods


static func get_stratagem_modifiers(stratagem_id: String) -> Dictionary:
	var mods := {
		"cooldown_mult": 1.0,
		"delay_mult": 1.0,
		"extra_uses": 0
	}
	if not STRATAGEM_UPGRADES.has(stratagem_id):
		return mods
	var lvl := get_level(stratagem_id)
	if lvl <= 0:
		return mods
	var tiers: Array = STRATAGEM_UPGRADES[stratagem_id].get("tiers", [])
	for i in range(mini(lvl, tiers.size())):
		var effects: Dictionary = tiers[i].get("effects", {})
		if effects.has("cooldown_mult"):
			mods["cooldown_mult"] = float(mods["cooldown_mult"]) * float(effects["cooldown_mult"])
		if effects.has("delay_mult"):
			mods["delay_mult"] = float(mods["delay_mult"]) * float(effects["delay_mult"])
		if effects.has("extra_uses"):
			mods["extra_uses"] = int(mods["extra_uses"]) + int(effects["extra_uses"])
	return mods


static func apply_to_weapon(weapon: WeaponBase) -> void:
	if weapon == null:
		return
	if not WEAPON_UPGRADES.has(weapon.weapon_id):
		return
	weapon.apply_armory_upgrades(get_weapon_modifiers(weapon.weapon_id))


static func format_cost(cost: Dictionary) -> String:
	var parts: Array[String] = []
	var labels := {
		"dogtag": "Жетоны",
		"intel": "Разведпакеты",
		"blackbox": "Чёрный ящик"
	}
	for k in ["dogtag", "intel", "blackbox"]:
		var amt := int(cost.get(k, 0))
		if amt > 0:
			parts.append("%s: %d" % [labels[k], amt])
	return " | ".join(parts)
