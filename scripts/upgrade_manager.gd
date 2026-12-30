class_name UpgradeManager
extends RefCounted

## Static upgrade definitions (weapons & stratagems) and purchase helpers.
## All prices live here (DESIGN_HD1_VIETNAM.md §12.2, §12.3, §17.6).

const COST_WEAPON_L1: Dictionary = {"dogtag": 4}
const COST_WEAPON_L2: Dictionary = {"dogtag": 8, "intel": 2}
const COST_WEAPON_L3: Dictionary = {"dogtag": 12, "intel": 4}
const COST_WEAPON_L4: Dictionary = {"intel": 6, "blackbox": 2}

const COST_STRAT_L1: Dictionary = {"dogtag": 5}
const COST_STRAT_L2: Dictionary = {"dogtag": 10, "intel": 3}
const COST_STRAT_L3: Dictionary = {"intel": 6, "blackbox": 2}

const WEAPON_UPGRADES: Dictionary = {
	"pistol": {
		"id": "pistol",
		"name": "Пистолет M1911",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Быстрая серия", "desc": "−10% времени игрового цикла", "cost": COST_WEAPON_L1, "effects": {"fire_rate_mult": 0.9}},
			{"level": 2, "title": "Усиленный заряд", "desc": "+15% урона", "cost": COST_WEAPON_L2, "effects": {"damage_mult": 1.15}},
			{"level": 3, "title": "Длинная дальность", "desc": "+20% дальности", "cost": COST_WEAPON_L3, "effects": {"range_mult": 1.2}},
			{"level": 4, "title": "Ветеран", "desc": "+15% урона, −10% времени игрового цикла", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.15, "fire_rate_mult": 0.9}}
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
			{"level": 2, "title": "Короткая пауза", "desc": "−15% времени игрового цикла", "cost": COST_WEAPON_L2, "effects": {"fire_rate_mult": 0.85}},
			{"level": 3, "title": "Сильный контакт", "desc": "+20% игрового урона", "cost": COST_WEAPON_L3, "effects": {"damage_mult": 1.2}},
			{"level": 4, "title": "Ветеран рейда", "desc": "+20% урона, +15% игровой дальности", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.2, "range_mult": 1.15}}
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
			{"level": 3, "title": "Сверхзаряд", "desc": "+20% урона", "cost": COST_WEAPON_L3, "effects": {"damage_mult": 1.2}},
			{"level": 4, "title": "Резонанс", "desc": "+30% дальности и +20% урона", "cost": COST_WEAPON_L4, "effects": {"range_mult": 1.3, "damage_mult": 1.2}}
		]
	},
	"m60": {
		"id": "m60",
		"name": "Пулемёт M60",
		"category": "weapon",
		"tiers": [
			{"level": 1, "title": "Сошки", "desc": "−30% разброса", "cost": COST_WEAPON_L1, "effects": {"spread_mult": 0.7}},
			{"level": 2, "title": "Лента 200", "desc": "+40% боезапаса", "cost": COST_WEAPON_L2, "effects": {"ammo_mult": 1.4}},
			{"level": 3, "title": "Темп поддержки", "desc": "−15% времени игрового цикла", "cost": COST_WEAPON_L3, "effects": {"fire_rate_mult": 0.85}},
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
			{"level": 4, "title": "Синее пламя", "desc": "+35% урона", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.35}}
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
			{"level": 2, "title": "Бронебойный снаряд", "desc": "+15% урона", "cost": COST_WEAPON_L2, "effects": {"damage_mult": 1.15}},
			{"level": 3, "title": "Короткая пауза", "desc": "−15% времени игрового цикла", "cost": COST_WEAPON_L3, "effects": {"fire_rate_mult": 0.85}},
			{"level": 4, "title": "Тандемная БЧ", "desc": "+25% урона и взрыв", "cost": COST_WEAPON_L4, "effects": {"damage_mult": 1.25, "bigger_bang_bonus": 1}}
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


const WEAPON_FAMILIES:Dictionary={
	"m1911":"pistol","ithaca_37":"shotgun","m26":"grenade","claymore":"mine",
	"m72_law":"rocket","flamethrower_m2a1":"flamethrower","m79_thumper":"m79","m67_recoilless":"m67",
}
const STRATAGEM_FAMILIES:Dictionary={"napalm_f4":"napalm","b52":"b52_carpet"}
const STRATAGEM_RUNTIME_IDS:Dictionary={"napalm":"napalm_f4","b52_carpet":"b52"}
# Percentages below are gameplay balancing only; names describe game perks,
# not the construction or modification of real equipment.
const EXTRA_WEAPON_TREES:Dictionary={
	"m16a1":[["Дисциплина","−12% разброса в игре",{"spread_mult":.88}],["Запас отделения","+20% запаса",{"ammo_mult":1.20}],["Быстрый цикл","−18% времени перезарядки",{"reload_mult":.82}],["Опыт рейда","+20% игрового урона",{"damage_mult":1.20}]],
	"m1_carbine":[["Лёгкий рейд","+8% скорости движения",{"movement_mult":1.08}],["Сумка снабжения","+25% запаса",{"ammo_mult":1.25}],["Дальний контакт","+15% игровой дальности",{"range_mult":1.15}],["Полевой опыт","−15% времени цикла",{"fire_rate_mult":.85}]],
	"m14":[["Точный контакт","−20% разброса",{"spread_mult":.80}],["Сильный эффект","+1 класс игрового пробития",{"penetration_bonus":1}],["Резерв","+25% запаса",{"ammo_mult":1.25}],["Ветеран","+20% игрового урона",{"damage_mult":1.20}]],
	"ak47":[["Выносливость","+15% игрового урона",{"damage_mult":1.15}],["Полевой запас","+35% запаса",{"ammo_mult":1.35}],["Уверенность","−18% разброса",{"spread_mult":.82}],["Быстрый возврат","−20% времени перезарядки",{"reload_mult":.80}]],
	"m3_grease_gun":[["Темп рейда","−14% времени цикла",{"fire_rate_mult":.86}],["Мобильный отряд","+9% скорости движения",{"movement_mult":1.09}],["Длинная смена","+30% запаса",{"ammo_mult":1.30}],["Результативность","+18% игрового урона",{"damage_mult":1.18}]],
	"tunnel_rat":[["Полевой темп","−22% времени перезарядки",{"reload_mult":.78}],["Сосредоточение","−18% игрового разброса",{"spread_mult":.82}],["Лёгкая выкладка","+12% скорости движения",{"movement_mult":1.12}],["Сильный контакт","+24% игрового урона",{"damage_mult":1.24}]],
	"xm177":[["Манёвр","+10% скорости движения",{"movement_mult":1.10}],["Короткая пауза","−12% времени цикла",{"fire_rate_mult":.88}],["Полевой контроль","+18% игровой дальности",{"range_mult":1.18}],["Спокойный темп","−24% разброса",{"spread_mult":.76}]],
	"m21":[["Дальний обзор","+18% игровой дальности",{"range_mult":1.18}],["Сосредоточение","−28% разброса",{"spread_mult":.72}],["Сильный контакт","+1 класс игрового пробития",{"penetration_bonus":1}],["Опыт наблюдателя","+22% игрового урона",{"damage_mult":1.22}]],
	"crossbow":[["Без лишних пауз","−25% времени перезарядки",{"reload_mult":.75}],["Резерв разведчика","+30% запаса",{"ammo_mult":1.30}],["Тихий контакт","+22% игрового урона",{"damage_mult":1.22}],["Дальний подход","+22% игровой дальности",{"range_mult":1.22}]],
	"sw_model_10":[["Натиск","+18% игрового урона",{"damage_mult":1.18}],["Короткая пауза","−24% времени перезарядки",{"reload_mult":.76}],["Полевой запас","+30% запаса",{"ammo_mult":1.30}],["Второе дыхание","+10% скорости движения",{"movement_mult":1.10}]],
	"blooper_m79":[["Доп. запас","+25% запаса",{"ammo_mult":1.25}],["Широкий эффект","+12% радиуса игровой зоны",{"blast_mult":1.12}],["Смена ритма","−18% времени перезарядки",{"reload_mult":.82}],["Сильный контакт","+18% игрового урона",{"damage_mult":1.18}]],
	"flare_gun":[["Долгая вахта","+30% запаса",{"ammo_mult":1.30}],["Сигнальная связь","+25% игровой дальности",{"range_mult":1.25}],["Повтор сигнала","−28% времени перезарядки",{"reload_mult":.72}]],
	"signal_decoy":[["Запас «Эхо»","Четыре вместо трёх на высадку",{"ammo_mult":1.34}],["Долгий сигнал","+25% длительности игрового отвлечения",{"effect_time_mult":1.25}],["Сигнал отряда","+20% длительности игрового отвлечения",{"effect_time_mult":1.20}]],
	"m18_smoke":[["Дольше туман","+25% длительности дезориентации заражённых",{"effect_time_mult":1.25}],["Плотный туман","+18% области дезориентации заражённых",{"blast_mult":1.18}],["Резерв отряда","+30% запаса",{"ammo_mult":1.30}]],
	"m34_wp":[["Остаточный эффект","+25% длительности игровой зоны",{"effect_time_mult":1.25}],["Размах","+15% радиуса игрового эффекта",{"blast_mult":1.15}],["Резерв","+20% запаса",{"ammo_mult":1.20}]],
	"dynamite":[["Запас расчистки","+30% запаса",{"ammo_mult":1.30}],["Обширный эффект","+18% радиуса игровой зоны",{"blast_mult":1.18}],["Сильный контакт","+18% игрового урона",{"damage_mult":1.18}]],
}
const EXTRA_STRATAGEM_TREES:Dictionary={
	"field_stretcher":[["Перенос","Темп",{"pack_level":1}],["Подготовка","Время",{"pack_level":1}],["Передача","Отряд",{"pack_level":1}]],
	"transport_evacuator":[["Помощь","Запас",{"pack_level":1}],["Место","Пассажир",{"pack_level":1}],["Экипаж","Посадка",{"pack_level":1}]],
	"support_smoke":[["Срок","Туман",{"pack_level":1}],["Кромка","Видимость",{"pack_level":1}],["Сигнал","Связь",{"pack_level":1}]],
	"field_crossing":[["Время","Срок",{"pack_level":1}],["Запас","Проходы",{"pack_level":1}],["Перенос","Повтор",{"pack_level":1}]],
	"field_relay":[["Сеанс","Запас",{"pack_level":1}],["Сверка","Время",{"pack_level":1}],["Курс","Отряд",{"pack_level":1}]],
	"field_lotus":[["Жетон","Запас",{"pack_level":1}],["Срок","Время",{"pack_level":1}],["Учёт","Отряд",{"pack_level":1}]],
	"field_stasis":[["Поле","Запас",{"pack_level":1}],["Смена","Время",{"pack_level":1}],["Сигнал","Отряд",{"pack_level":1}]],
	"field_lantern":[["Свет","Запас",{"pack_level":1}],["Опора","Время",{"pack_level":1}],["Учёт","Отряд",{"pack_level":1}]],
	"field_lure":[["Цикл","Запас",{"pack_level":1}],["Запуск","Время",{"pack_level":1}],["Маяк","Отряд",{"pack_level":1}]],
	"pack_screen":[["Запас","Прочность",{"pack_level":1}],["Поддержка","Расход",{"pack_level":1}],["Сигнал","Отряд",{"pack_level":1}]],
	"pack_courier":[["Груз","Вес",{"pack_level":1}],["Передача","Время",{"pack_level":1}],["Приёмка","Отряд",{"pack_level":1}]],
	"pack_survey":[["Сеанс","Запас",{"pack_level":1}],["Сверка","Время",{"pack_level":1}],["Маршрут","Отряд",{"pack_level":1}]],
	"pack_repair":[["Порция","Запас",{"pack_level":1}],["Обслуживание","Время",{"pack_level":1}],["Учёт","Отряд",{"pack_level":1}]],
	"pack_supply":[["Порция","Запас",{"pack_level":1}],["Передача","Время",{"pack_level":1}],["Учёт","Отряд",{"pack_level":1}]],
	"pack_medical":[["Порция","Запас",{"pack_level":1}],["Применение","Время",{"pack_level":1}],["Помощь","Отряд",{"pack_level":1}]],
	"extraction":[["Сигнал эвакуации","−20% задержки вызова",{"delay_mult":.80}],["Готовый борт","−10% времени удержания игровой площадки",{"extract_hold_mult":.90}]],
	"flare":[["Долгая вахта","+25% длительности игрового света",{"duration_mult":1.25}],["Светлый участок","+15% радиуса света",{"light_radius_mult":1.15}],["Резерв сигнала","−16% КД",{"cooldown_mult":.84}]],
	"bird_dog":[["Широкий обзор","+20% радиуса раскрытия игровых отметок",{"reveal_mult":1.20}],["Свежие сведения","−25% задержки",{"delay_mult":.75}],["Повторный обзор","−16% КД",{"cooldown_mult":.84}]],
	"agent_orange":[["Затяжная зона","+20% длительности игрового эффекта",{"duration_mult":1.20}],["Полевой вызов","−20% задержки",{"delay_mult":.80}],["Резерв вылета","−15% КД",{"cooldown_mult":.85}]],
	"m60":[["Надёжная доставка","−15% задержки",{"delay_mult":.85}],["Ожидание отряда","+50% времени хранения игрового ящика",{"drop_lifetime_mult":1.50}],["Снабжение сектора","−18% КД",{"cooldown_mult":.82}]],
	"flamethrower_m2a1":[["Быстрый груз","−22% задержки",{"delay_mult":.78}],["Полевое хранение","+35% времени хранения игрового ящика",{"drop_lifetime_mult":1.35}],["Готовый резерв","−15% КД",{"cooldown_mult":.85}]],
	"m79":[["Приоритет связи","−18% задержки",{"delay_mult":.82}],["Дальняя доставка","+45% времени хранения игрового ящика",{"drop_lifetime_mult":1.45}],["Очередь снабжения","−22% КД",{"cooldown_mult":.78}]],
	"m67":[["Тяжёлый груз","−25% задержки",{"delay_mult":.75}],["Терпеливый резерв","+60% времени хранения игрового ящика",{"drop_lifetime_mult":1.60}],["Поддержка отряда","−12% КД",{"cooldown_mult":.88}]],
	"prc25":[["Частота отряда","−20% задержки",{"delay_mult":.80}],["Устойчивая связь","Дополнительные −10% игрового КД владельца",{"radio_mult":.90}],["Резервный канал","−20% КД вызова",{"cooldown_mult":.80}]],
	"flak_m69":[["Полевой груз","−18% задержки",{"delay_mult":.82}],["Защита оперативника","−10% игрового множителя получаемого урона",{"armor_mult":.90}],["Новый комплект","−15% КД",{"cooldown_mult":.85}]],
	"jeep_m151":[["Мобильный резерв","−22% задержки",{"delay_mult":.78}],["Второй экипаж","+1 игровая доставка за операцию",{"extra_uses":1}],["Полевой маршрут","−18% КД",{"cooldown_mult":.82}]],
	"furry_mech":[["Подъёмный груз","−15% задержки",{"delay_mult":.85}],["Готовая техника","−25% КД",{"cooldown_mult":.75}],["Резервный корпус","+1 игровая доставка за операцию",{"extra_uses":1}]],
}
# Distinct effects for previously purchased trees are added to the existing
# final tier without losing any already bought level.
const STRATAGEM_SPECIALS:Dictionary={
	"reinforce":{"desc":"Контрольный вызов; восстановление одного медкомплекта","effects":{"revive_medkit_bonus":1}},
	"resupply":{"desc":"Дополнительно две игровые коробки","effects":{"resupply_bonus":2}},
	"turret_m60":{"desc":"+30% игрового запаса","effects":{"object_ammo_mult":1.30}},
	"turret_m2":{"desc":"+35% игровых HP","effects":{"object_hp_mult":1.35}},
	"turret_flamer":{"desc":"+20% игрового запаса и +15% HP","effects":{"object_ammo_mult":1.20,"object_hp_mult":1.15}},
	"turret_mortar":{"desc":"+25% игрового запаса","effects":{"object_ammo_mult":1.25}},
	"turret_rocket":{"desc":"+15% игрового запаса и +20% HP","effects":{"object_ammo_mult":1.15,"object_hp_mult":1.20}},
	"barricade_sandbags":{"desc":"+50% игровых HP заграждения","effects":{"object_hp_mult":1.50}},
	"napalm_f4":{"desc":"+25% длительности игровой зоны","effects":{"duration_mult":1.25}},
	"ac47_spooky":{"desc":"+18% длительности игрового эффекта","effects":{"duration_mult":1.18}},
	"artillery_105":{"desc":"+1 дополнительный игровой эффект","effects":{"event_bonus":1}},
}

static func _made_tree(id:String,name:String,kind:String,spec:Array)->Dictionary:
	var tiers:Array=[]
	var prices:Array=[COST_WEAPON_L1,COST_WEAPON_L2,COST_WEAPON_L3,COST_WEAPON_L4] if kind=="weapon" else [COST_STRAT_L1,COST_STRAT_L2,COST_STRAT_L3]
	for i in spec.size():
		var entry:Array=spec[i]
		tiers.append({"level":i+1,"title":entry[0],"desc":entry[1],"cost":prices[i],"effects":entry[2]})
	return {"id":id,"name":name,"category":kind,"tiers":tiers}

static func _weapon_def(id:String)->Dictionary:
	var key:=str(WEAPON_FAMILIES.get(id,id))
	if WEAPON_UPGRADES.has(key):return WEAPON_UPGRADES[key]
	if EXTRA_WEAPON_TREES.has(key):
		return _made_tree(key,str(WeaponData.get_weapon(key).get("name",key)),"weapon",EXTRA_WEAPON_TREES[key])
	return {}

static func _stratagem_def(id:String)->Dictionary:
	var runtime_id:=str(STRATAGEM_RUNTIME_IDS.get(id,id))
	var key:=str(STRATAGEM_FAMILIES.get(runtime_id,runtime_id))
	var result:Dictionary={}
	if STRATAGEM_UPGRADES.has(key):result=STRATAGEM_UPGRADES[key].duplicate(true)
	elif EXTRA_STRATAGEM_TREES.has(runtime_id):
		result=_made_tree(runtime_id,str(StratagemData.get_stratagem(runtime_id).get("name",runtime_id)),"stratagem",EXTRA_STRATAGEM_TREES[runtime_id])
	if result.is_empty():return result
	result["id"]=runtime_id
	if STRATAGEM_SPECIALS.has(runtime_id) and not result.tiers.is_empty():
		var special:Dictionary=STRATAGEM_SPECIALS[runtime_id]
		var tier:Dictionary=result.tiers.back()
		# Old "extra use" for an unlimited move had no gameplay effect.
		if runtime_id=="napalm_f4":tier.effects.erase("extra_uses");tier.desc=str(special.desc)
		else:tier.desc=str(tier.desc)+"; "+str(special.desc)
		tier.effects.merge(special.effects,true)
	return result

static func _kind(id:String,kind:String)->String:
	if id.begins_with("stratagem:"):return "stratagem"
	if id.begins_with("weapon:"):return "weapon"
	if kind in ["weapon","stratagem"]:return kind
	return "weapon" if not _weapon_def(id).is_empty() else "stratagem"

static func _bare_id(id:String)->String:
	return id.get_slice(":",1) if id.contains(":") else id

static func storage_key(id:String,kind:String="")->String:
	var group:=_kind(id,kind)
	var raw:=_bare_id(id)
	if group=="weapon":return str(WEAPON_FAMILIES.get(raw,raw))
	var actual:=str(STRATAGEM_RUNTIME_IDS.get(raw,raw))
	var key:=str(STRATAGEM_FAMILIES.get(actual,actual))
	# Existing unqualified levels belong to the weapon family. A delivered
	# support item and the separate call must never purchase each other's perks.
	return "stratagem:"+actual if not _weapon_def(actual).is_empty() else key

static func level_from_profile(profile:Dictionary,id:String,kind:String="")->int:
	var group:=_kind(id,kind)
	var key:=storage_key(id,group)
	var result:=maxi(0,int(profile.get(key,0)))
	if not key.begins_with("stratagem:"):
		result=maxi(result,int(profile.get(_bare_id(id),0)))
	return result

static func get_weapon_ids()->Array[String]:
	var ids:Array[String]=[]
	for key in WEAPON_UPGRADES:ids.append(str(key))
	for key in EXTRA_WEAPON_TREES:ids.append(str(key))
	return ids

static func get_stratagem_ids()->Array[String]:
	var ids:Array[String]=[]
	for key in StratagemData.STRATAGEMS:
		if str(key) not in StratagemData.RETIRED_FIELD_IDS:ids.append(str(key))
	return ids

static func get_branches(item_id: String, kind: String = "") -> Array:
	var group := _kind(item_id, kind)
	var raw := _bare_id(item_id)
	if group == "weapon":
		var canonical := str(WeaponData.ALIASES.get(raw, raw)) if WeaponData.ALIASES.has(raw) else raw
		var br := UpgradeBranchesData.get_weapon_branches(canonical)
		if not br.is_empty():
			return br
		var fam := str(WEAPON_FAMILIES.get(raw, raw))
		return UpgradeBranchesData.get_weapon_branches(fam)
	var actual := str(STRATAGEM_RUNTIME_IDS.get(raw, raw))
	var sbr := UpgradeBranchesData.get_stratagem_branches(actual)
	if not sbr.is_empty():
		return sbr
	var sfam := str(STRATAGEM_FAMILIES.get(actual, actual))
	return UpgradeBranchesData.get_stratagem_branches(sfam)


static func _find_branch(branches: Array, branch_id: String) -> Dictionary:
	for b in branches:
		if b is Dictionary and str(b.get("id", "")) == branch_id:
			return b
	return {}


static func get_selected_branch(item_id: String, kind: String = "") -> String:
	var branches := get_branches(item_id, kind)
	if branches.is_empty():
		return ""
	var sd := _get_save_data()
	var key := storage_key(item_id, kind)
	var stored := ""
	if sd and sd.has_method("get_upgrade_branch"):
		stored = str(sd.get_upgrade_branch(key))
	if not stored.is_empty() and not _find_branch(branches, stored).is_empty():
		return stored
	# Backward compatibility: old saves with level > 0 default to branch "a".
	if get_level(item_id, kind) > 0:
		return str(branches[0].get("id", "a"))
	return ""


static func select_branch(item_id: String, branch_id: String, kind: String = "", persist: bool = true) -> bool:
	var branches := get_branches(item_id, kind)
	if branches.is_empty() or _find_branch(branches, branch_id).is_empty():
		return false
	# Enforce exclusivity: cannot switch branch once any tier is purchased.
	if get_level(item_id, kind) > 0:
		var current := get_selected_branch(item_id, kind)
		return current == branch_id
	var sd := _get_save_data()
	if sd and sd.has_method("set_upgrade_branch"):
		sd.set_upgrade_branch(storage_key(item_id, kind), branch_id, persist)
		return true
	return false


static func reset_branch(item_id: String, kind: String = "", persist: bool = true) -> void:
	var sd := _get_save_data()
	var key := storage_key(item_id, kind)
	if sd and sd.has_method("set_upgrade_branch"):
		sd.set_upgrade_branch(key, "", false)
	if sd and sd.has_method("set_upgrade_level"):
		sd.set_upgrade_level(key, 0, persist)


static func get_item_def(item_id:String,kind:String="",branch_override:String="")->Dictionary:
	var base := _weapon_def(_bare_id(item_id)) if _kind(item_id,kind)=="weapon" else _stratagem_def(_bare_id(item_id))
	var branches := get_branches(item_id, kind)
	if not branches.is_empty():
		var sel := branch_override if not branch_override.is_empty() else get_selected_branch(item_id, kind)
		var branch := _find_branch(branches, sel) if not sel.is_empty() else (branches[0] as Dictionary)
		if not branch.is_empty():
			var out := base.duplicate(true)
			out["id"] = str(out.get("id", _bare_id(item_id)))
			out["category"] = _kind(item_id, kind)
			out["branch_id"] = str(branch.get("id", "a"))
			out["branch_title"] = str(branch.get("title", ""))
			out["visual_style"] = str(branch.get("visual_style", ""))
			out["accent_color"] = branch.get("accent_color", Color.WHITE)
			out["tiers"] = branch.get("tiers", [])
			return out
	return base


static func get_max_level(item_id: String,kind:String="") -> int:
	var def := get_item_def(item_id,kind)
	if def.is_empty():
		return 0
	return (def.get("tiers", []) as Array).size()


static func _get_save_data() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node("SaveData"):
		return tree.root.get_node("SaveData")
	return null


static func get_level(item_id: String,kind:String="") -> int:
	var sd := _get_save_data()
	if sd and sd.has_method("get_upgrade_level"):
		return level_from_profile(sd.progress.get("upgrades",{}),item_id,kind)
	return 0


static func get_next_tier(item_id: String,kind:String="") -> Dictionary:
	var def := get_item_def(item_id,kind)
	if def.is_empty():
		return {}
	var tiers: Array = def.get("tiers", [])
	var cur_lvl := get_level(item_id,kind)
	if cur_lvl >= tiers.size():
		return {}
	return tiers[cur_lvl]


static func can_purchase(item_id: String,kind:String="") -> Dictionary:
	var def := get_item_def(item_id,kind)
	if def.is_empty():
		return {"ok": false, "reason": "НЕИЗВЕСТНО", "cost": {}, "next_level": 0}
	if (kind=="stratagem" or str(def.get("category",""))=="stratagem") and StratagemData.STRATAGEMS.has(item_id):
		var profile:=_get_save_data()
		var rank:=int(profile.get_rank()) if profile else 1
		if not StratagemData.unlocked_at_rank(item_id,rank,profile.get_unlocked_ids() if profile else []):
			return {"ok":false,"reason":"РАНГ %d"%StratagemData.required_rank(item_id),"cost":{},"next_level":0}
	if _kind(item_id,kind)=="weapon" and WeaponData.has_weapon(item_id):
		var profile:=_get_save_data()
		if profile and not profile.is_unlocked(item_id):return {"ok":false,"reason":"РАНГ %d"%int(WeaponData.get_weapon(item_id).get("rank",1)),"cost":{},"next_level":0}
	var next_tier := get_next_tier(item_id,kind)
	if next_tier.is_empty():
		return {"ok": false, "reason": "МАКС. УРОВЕНЬ", "cost": {}, "next_level": get_level(item_id,kind)}
	var cost: Dictionary = next_tier.get("cost", {})
	var next_lvl := int(next_tier.get("level", get_level(item_id,kind) + 1))
	var sd := _get_save_data()
	if not sd or not sd.has_method("has_trophies") or not bool(sd.has_trophies(cost)):
		return {"ok": false, "reason": "МАЛО ТРОФЕЕВ", "cost": cost, "next_level": next_lvl}
	return {"ok": true, "reason": "", "cost": cost, "next_level": next_lvl}


static func purchase_upgrade(item_id: String, persist: bool = true,kind:String="") -> Dictionary:
	var check := can_purchase(item_id,kind)
	if not bool(check.get("ok", false)):
		return check
	var sd := _get_save_data()
	var cost: Dictionary = check.get("cost", {})
	var next_lvl := int(check.get("next_level", 1))
	if not bool(sd.spend_trophies(cost, false)):
		return {"ok": false, "reason": "МАЛО ТРОФЕЕВ", "cost": cost, "next_level": next_lvl}
	var key := storage_key(item_id, kind)
	var branches := get_branches(item_id, kind)
	if not branches.is_empty() and sd.has_method("get_upgrade_branch") and str(sd.get_upgrade_branch(key)).is_empty():
		sd.set_upgrade_branch(key, str(branches[0].get("id", "a")), false)
	sd.set_upgrade_level(key, next_lvl, persist)
	var definition:=get_item_def(item_id,kind)
	var tier:Dictionary=definition.get("tiers",[])[next_lvl-1]
	sd.modification_acquired.emit(str(definition.get("name",item_id)),str(tier.get("title","Модификация")),next_lvl)
	return {"ok": true, "item_id": item_id, "level": next_lvl, "cost": cost}


static func get_weapon_modifiers(weapon_id:String,level_override:int=-1,branch_override:String="")->Dictionary:
	var mods={"damage_mult":1.,"ammo_mult":1.,"fire_rate_mult":1.,"range_mult":1.,"spread_mult":1.,"reload_mult":1.,"movement_mult":1.,"blast_mult":1.,"blast_radius_mult":1.,"knockback_mult":1.,"effect_time_mult":1.,"penetration_bonus":0,"bigger_bang_bonus":0,"cluster_explode":0,"move_speed_bonus":0.,"burn_on_hit":0,"poison_on_hit":0,"mag_size_override":0,"ammo_total_override":0,"auto_fire":false,"pellet_override":0,"slug_mode":false,"pierce_targets_override":0,"silent_mode":false,"noise_radius_override":0.,"branch_perk_ids":[],"branch_id":"","accent_color":Color.TRANSPARENT,"visual_style":""}
	var def:=get_item_def(weapon_id,"weapon",branch_override)
	var tiers:Array=def.get("tiers",[])
	var lvl:=clampi(level_override,0,tiers.size()) if level_override>=0 else clampi(get_level(weapon_id,"weapon"),0,tiers.size())
	mods["branch_id"]=str(def.get("branch_id","")) if lvl>0 else ""
	mods["accent_color"]=def.get("accent_color",Color.WHITE) if lvl>0 else Color.TRANSPARENT
	mods["visual_style"]=str(def.get("visual_style","")) if lvl>0 else ""
	for i in lvl:
		var effects:Dictionary=tiers[i].get("effects",{})
		for key in ["damage_mult","ammo_mult","fire_rate_mult","range_mult","spread_mult","reload_mult","movement_mult","blast_mult","blast_radius_mult","knockback_mult","effect_time_mult"]:
			if effects.has(key):mods[key]=float(mods[key])*float(effects[key])
		for key in ["move_speed_bonus"]:
			if effects.has(key):mods[key]=float(mods[key])+float(effects[key])
		for key in ["penetration_bonus","bigger_bang_bonus","burn_on_hit","poison_on_hit"]:
			if effects.has(key):mods[key]=int(mods[key])+int(effects[key])
		if effects.has("cluster_explode"):mods.cluster_explode=maxi(int(mods.cluster_explode),int(effects.cluster_explode))
		if effects.has("mag_size_override"):mods.mag_size_override=maxi(0,int(effects.mag_size_override))
		if effects.has("ammo_total_override"):mods.ammo_total_override=maxi(0,int(effects.ammo_total_override))
		if effects.has("auto_fire"):mods.auto_fire=bool(effects.auto_fire)
		for key in ["pellet_override","pierce_targets_override","noise_radius_override","slug_mode","silent_mode"]:
			if effects.has(key):mods[key]=effects[key]
		if effects.has("branch_perk_id") and str(effects.branch_perk_id) not in mods.branch_perk_ids:mods.branch_perk_ids.append(str(effects.branch_perk_id))
		for key in ["tracer_color","smoke_color","branch_perk_id"]:
			if effects.has(key):mods[key]=effects[key]
	return mods

static func get_stratagem_modifiers(stratagem_id:String,level_override:int=-1,branch_override:String="")->Dictionary:
	var mods={"pack_level":0,"cooldown_mult":1.,"delay_mult":1.,"extra_uses":0,"extract_hold_mult":1.,"duration_mult":1.,"light_radius_mult":1.,"reveal_mult":1.,"drop_lifetime_mult":1.,"radio_mult":1.,"armor_mult":1.,"object_hp_mult":1.,"object_ammo_mult":1.,"damage_mult":1.,"blast_radius_mult":1.,"knockback_mult":1.,"spread_mult":1.,"reload_mult":1.,"fire_rate_mult":1.,"range_mult":1.,"move_speed_bonus":0.,"revive_medkit_bonus":0,"resupply_bonus":0,"event_bonus":0,"penetration_bonus":0,"cluster_explode":0,"burn_on_hit":0,"poison_on_hit":0,"branch_id":"","accent_color":Color.WHITE,"visual_style":""}
	var def:=get_item_def(stratagem_id,"stratagem",branch_override)
	var tiers:Array=def.get("tiers",[])
	var lvl:=clampi(level_override,0,tiers.size()) if level_override>=0 else clampi(get_level(stratagem_id,"stratagem"),0,tiers.size())
	mods["branch_id"]=str(def.get("branch_id",""))
	mods["accent_color"]=def.get("accent_color",Color.WHITE)
	mods["visual_style"]=str(def.get("visual_style",""))
	for i in lvl:
		var effects:Dictionary=tiers[i].get("effects",{})
		for key in effects:
			if key in ["tracer_color","smoke_color","branch_perk_id"]:
				mods[key]=effects[key]
			elif mods.has(key):
				if mods[key] is int:mods[key]=int(mods[key])+int(effects[key])
				elif key=="move_speed_bonus":mods[key]=float(mods[key])+float(effects[key])
				else:mods[key]=float(mods[key])*float(effects[key])
	# Base reinforce L1 delay reduction should still apply when a branch overrides tier effects.
	if _bare_id(stratagem_id)=="reinforce" and lvl>=1 and float(mods["delay_mult"])>=1.0:
		mods["delay_mult"]=float(mods["delay_mult"])*0.8
	return mods

static func apply_to_weapon(weapon:WeaponBase,level_override:int=-1,branch_override:String="")->void:
	if weapon==null or _weapon_def(weapon.weapon_id).is_empty():return
	weapon.apply_armory_upgrades(get_weapon_modifiers(weapon.weapon_id,level_override,branch_override))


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
