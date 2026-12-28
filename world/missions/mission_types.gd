class_name MissionTypes
extends RefCounted

## Every task the player can be given, every surprise modifier, every
## difficulty level and every operation name live here as plain data.
##
## Adding a new task = adding one entry to OBJECTIVES. If the task can be
## expressed by one of the modes of MissionObjective (flag, boss, destroy,
## defuse, escort, clear, deliver, upload, breach, search) that is all it
## takes; a task with special behaviour adds its own small script and one
## extra key "script" in the entry.

# ---------------------------------------------------------------- objectives

## id, title, desc, icon, mode, color, and the base numbers the generator
## randomises around.
const OBJECTIVES: Array[Dictionary] = [
	{
		"id": "capture",
		"title": "ЗАХВАТ",
		"desc": "Встать в зону Сектора Дельта-9, поднять флаг «Чёрного Лотоса» и зачистить радиус",
		"icon": "flag",
		"mode": "flag",
		"color": Color(0.95, 0.82, 0.25),
		"time": 50.0,
		"count": 1,
		"radius": 150.0,
		"zone_radius": 70.0
	},
	{
		"id": "commander",
		"title": "КОМАНДИР",
		"desc": "Ликвидировать заражённого командира «Агентом Пурпурный-IX» — он стягивает толпу",
		"icon": "commander",
		"mode": "boss",
		"color": Color(0.90, 0.35, 0.30),
		"time": 70.0,
		"count": 1,
		"radius": 0.0,
		"zone_radius": 0.0
	},
	{
		"id": "destroy",
		"title": "СКЛАД",
		"desc": "Верните ведомость «Ранч Хэнд», проверьте три партии химиката и завершите задачу склада",
		"icon": "barrels",
		"mode": "destroy",
		"color": Color(0.95, 0.55, 0.15),
		"time": 65.0,
		"count": 3,
		"radius": 0.0,
		"zone_radius": 0.0
	},
	{
		"id": "defuse",
		"title": "РАЗМИНКА",
		"desc": "Сопоставить коды «Чёрного Лотоса» на двух панелях и завершить разминирование зоны",
		"icon": "mine",
		"mode": "defuse",
		"color": Color(0.55, 0.85, 0.95),
		"time": 55.0,
		"count": 4,
		"radius": 0.0,
		"zone_radius": 0.0
	},
	{
		"id": "escort",
		"title": "КОЛОННА",
		"desc": "Сопроводить джип с контейнерами «Агента Пурпурный-IX» через Сектор Дельта-9 до точки высадки",
		"icon": "jeep",
		"mode": "escort",
		"color": Color(0.70, 0.85, 0.45),
		"time": 100.0,
		"count": 1,
		"radius": 0.0,
		"zone_radius": 0.0
	},
	{
		"id": "clear",
		"title": "ЗАЧИСТКА",
		"desc": "Подтвердить три очага «Корневища» в любом порядке и завершить проверку сектора",
		"icon": "skulls",
		"mode": "clear",
		"color": Color(0.85, 0.45, 0.75),
		"time": 75.0,
		"count": 1,
		"radius": 220.0,
		"zone_radius": 0.0
	},
	{
		"id": "artillery",
		"title": "СНАБЖЕНИЕ ПОСТА",
		"desc": "Откройте журнал и заберите три квитанции [E] в любом порядке. Подтвердите реестр, затем доставьте груз.",
		"icon": "shell",
		"mode": "deliver",
		"color": Color(0.80, 0.75, 0.40),
		"time": 95.0,
		"count": 3,
		"radius": 0.0,
		"zone_radius": 0.0
	},
	{
		"id": "upload",
		"title": "ПОМЕХИ",
		"desc": "Удерживать радиостанцию «Чёрного Лотоса», пока шифрограмма пробивается сквозь помехи Сектора Дельта-9",
		"icon": "radio",
		"mode": "upload",
		"color": Color(0.60, 0.90, 0.80),
		"time": 30.0,
		"count": 1,
		"radius": 0.0,
		"zone_radius": 60.0
	},
	{
		"id": "breach",
		"title": "ПРОРЫВ",
		"desc": "Подтвердить две путевые отметки периметра, принести схему «Чёрного Лотоса» и открыть проход",
		"icon": "breach",
		"mode": "breach",
		"color": Color(0.95, 0.45, 0.45),
		"time": 50.0,
		"count": 1,
		"radius": 0.0,
		"zone_radius": 0.0
	},
	{
		"id": "search",
		"title": "ТАЙНИКИ",
		"desc": "Собрать схроны разведгрупп «Чёрного Лотоса» и доставить каждый к маяку",
		"icon": "crate",
		"mode": "search",
		"color": Color(0.75, 0.80, 0.95),
		"time": 80.0,
		"count": 3,
		"radius": 0.0,
		"zone_radius": 0.0
	},
	{
		"id": "demolition",
		"title": "ПОДРЫВ",
		"desc": "Сохранить архивную ведомость «Ранч Хэнд», доставить её и ликвидировать объект в Секторе Дельта-9",
		"icon": "breach",
		"mode": "demolition",
		"color": Color(0.95, 0.48, 0.18),
		"time": 110.0,
		"count": 2,
		"radius": 180.0,
		"zone_radius": 75.0
	},
	{
		"id": "rescue",
		"title": "ПЛЕННЫЕ",
		"desc": "Освободить уцелевших бойцов из клетки в зоне заражения и вывести к эвакуации",
		"icon": "flag",
		"mode": "rescue",
		"color": Color(0.45, 0.88, 0.65),
		"time": 160.0,
		"count": 2,
		"radius": 0.0,
		"zone_radius": 85.0
	},
	{
		"id": "nests",
		"title": "ГНЁЗДА",
		"desc": "Отметить следы мутации «Корневища», забрать образец «Агента Пурпурный-IX» и выжечь гнёзда",
		"icon": "skulls",
		"mode": "nests",
		"color": Color(0.82, 0.30, 0.45),
		"time": 120.0,
		"count": 4,
		"radius": 0.0,
		"zone_radius": 0.0
	},
	{
		"id": "blackbox_hack",
		"title": "САМОЛЁТ",
		"desc": "Восстановить чёрный ящик борта «Ранч Хэнд» (45 с) и доставить архив «Чёрного Лотоса» к маяку",
		"icon": "radio",
		"mode": "blackbox_hack",
		"color": Color(0.50, 0.80, 0.95),
		"time": 120.0,
		"count": 1,
		"radius": 0.0,
		"zone_radius": 90.0
	},
	{
		"id": "artillery_battery",
		"title": "ОГНЕВАЯ ПОДДЕРЖКА",
		"desc": "Подтвердите лагерные сигналы, затем соберите разбросанные снаряды для подавления «Корневища» и заряжайте орудие",
		"icon": "shell",
		"mode": "artillery_battery",
		"color": Color(0.88, 0.76, 0.32),
		"time": 160.0,
		"count": 3,
		"radius": 0.0,
		"zone_radius": 90.0
	}
]

# ---------------------------------------------------------------- modifiers

## Surprise modifiers. Each station of the run rolls its own set, so every
## run plays differently.
const MODIFIERS: Array[Dictionary] = [
	{"id": "night", "title": "НОЧЬ", "desc": "Ночной налёт в Секторе Дельта-9: видны лишь фонари и дульные вспышки"},
	{"id": "fog", "title": "ТУМАН", "desc": "Испарения «Агента Пурпурный-IX» стелются над джунглями: дальние враги и цели скрыты"},
	{"id": "swamp", "title": "БОЛОТО", "desc": "Затопленные рисовые поля после «Ранч Хэнд»: вязкая грязь замедляет всех втрое"},
	{"id": "horde", "title": "ТОЛПА", "desc": "«Корневище» подняло тревогу по всему периметру: врагов втрое больше"},
	{"id": "mines", "title": "МИННОЕ ПОЛЕ", "desc": "Старые заграждения «Чёрного Лотоса»: мины разложены по всей полосе"},
	{"id": "slick", "title": "СКОЛЬЗКАЯ ГРЯЗЬ", "desc": "Маслянистый осадок «Агента Пурпурный-IX»: все скользят, разгон и торможение втрое слабее"}
]

# ---------------------------------------------------------------- difficulty

const MONSTER_TITLES: Dictionary = {
	"zombie": "Зомби",
	"devil": "Дьявол",
	"runner": "Бегун",
	"screamer": "Крикун",
	"spitter": "Плевун",
	"swamper": "Болотник",
	"bomber": "Подрывник",
	"tank": "Танк-мутант",
	"queen": "Королева гнезда"
}

## Ten difficulty levels. Everything in the run scales with the chosen one:
## enemy numbers, timers, damage, monster pool and how many modifiers a station rolls.
const DIFFICULTIES: Array[Dictionary] = [
	{"level": 1, "title": "РЯДОВОЙ", "desc": "Ученик. Врагов мало, времени много.", "enemy_mult": 0.70, "time_mult": 1.40, "damage_mult": 0.70, "hp_mult": 1.00, "speed_mult": 1.00, "extra_count": 0.0, "modifier_count": 1, "spawn_interval": 6.0, "max_alive": 40, "group_min": 2, "group_max": 3, "patrol_count": 10, "alarm_wave_size": 10, "objectives_min": 1, "objectives_max": 1, "min_objective_dist": 900.0, "night_chance": 0.0, "xp_mult": 1.00, "enemy_pool": ["zombie", "devil"], "new_monsters": ["zombie", "devil"]},
	{"level": 2, "title": "КАПРАЛ", "desc": "Первый выезд. Один враг — один урок.", "enemy_mult": 0.85, "time_mult": 1.32, "damage_mult": 0.80, "hp_mult": 1.00, "speed_mult": 1.00, "extra_count": 0.0, "modifier_count": 1, "spawn_interval": 5.5, "max_alive": 48, "group_min": 2, "group_max": 3, "patrol_count": 12, "alarm_wave_size": 11, "objectives_min": 1, "objectives_max": 1, "min_objective_dist": 900.0, "night_chance": 0.0, "xp_mult": 1.15, "enemy_pool": ["zombie", "devil"], "new_monsters": []},
	{"level": 3, "title": "СЕРЖАНТ", "desc": "Уверенная рука. Времени в обрез.", "enemy_mult": 1.00, "time_mult": 1.25, "damage_mult": 0.90, "hp_mult": 1.15, "speed_mult": 1.15, "extra_count": 0.5, "modifier_count": 1, "spawn_interval": 5.0, "max_alive": 56, "group_min": 2, "group_max": 4, "patrol_count": 14, "alarm_wave_size": 13, "objectives_min": 1, "objectives_max": 2, "min_objective_dist": 925.0, "night_chance": 0.10, "xp_mult": 1.30, "enemy_pool": ["zombie", "devil", "runner"], "new_monsters": ["runner"]},
	{"level": 4, "title": "ЛЕЙТЕНАНТ", "desc": "Уже не первая вылазка.", "enemy_mult": 1.15, "time_mult": 1.18, "damage_mult": 1.00, "hp_mult": 1.15, "speed_mult": 1.15, "extra_count": 1.0, "modifier_count": 1, "spawn_interval": 4.5, "max_alive": 64, "group_min": 2, "group_max": 4, "patrol_count": 16, "alarm_wave_size": 15, "objectives_min": 1, "objectives_max": 2, "min_objective_dist": 925.0, "night_chance": 0.15, "xp_mult": 1.50, "enemy_pool": ["zombie", "devil", "runner"], "new_monsters": []},
	{"level": 5, "title": "КАПИТАН", "desc": "Держишь темп. Следи за картой.", "enemy_mult": 1.30, "time_mult": 1.12, "damage_mult": 1.10, "hp_mult": 1.30, "speed_mult": 1.30, "extra_count": 1.0, "modifier_count": 2, "spawn_interval": 4.0, "max_alive": 72, "group_min": 3, "group_max": 4, "patrol_count": 18, "alarm_wave_size": 16, "objectives_min": 1, "objectives_max": 2, "min_objective_dist": 950.0, "night_chance": 0.20, "xp_mult": 1.70, "enemy_pool": ["zombie", "devil", "runner", "screamer", "spitter"], "new_monsters": ["screamer", "spitter"]},
	{"level": 6, "title": "МАЙОР", "desc": "Отряд в огне. Не задерживайся.", "enemy_mult": 1.45, "time_mult": 1.06, "damage_mult": 1.20, "hp_mult": 1.30, "speed_mult": 1.30, "extra_count": 1.5, "modifier_count": 2, "spawn_interval": 3.5, "max_alive": 82, "group_min": 3, "group_max": 5, "patrol_count": 20, "alarm_wave_size": 18, "objectives_min": 2, "objectives_max": 2, "min_objective_dist": 950.0, "night_chance": 0.25, "xp_mult": 1.90, "enemy_pool": ["zombie", "devil", "runner", "screamer", "spitter"], "new_monsters": []},
	{"level": 7, "title": "ПОДПОЛКОВНИК", "desc": "Враги не ждут. Считай секунды.", "enemy_mult": 1.60, "time_mult": 1.00, "damage_mult": 1.30, "hp_mult": 1.50, "speed_mult": 1.50, "extra_count": 2.0, "modifier_count": 2, "spawn_interval": 3.0, "max_alive": 92, "group_min": 3, "group_max": 5, "patrol_count": 22, "alarm_wave_size": 20, "objectives_min": 2, "objectives_max": 2, "min_objective_dist": 1000.0, "night_chance": 0.30, "xp_mult": 2.15, "enemy_pool": ["zombie", "devil", "runner", "screamer", "spitter", "swamper", "bomber"], "new_monsters": ["swamper", "bomber"]},
	{"level": 8, "title": "ПОЛКОВНИК", "desc": "Тяжёлая операция. Терпение важнее пули.", "enemy_mult": 1.75, "time_mult": 0.95, "damage_mult": 1.40, "hp_mult": 1.50, "speed_mult": 1.50, "extra_count": 2.5, "modifier_count": 2, "spawn_interval": 2.5, "max_alive": 102, "group_min": 3, "group_max": 6, "patrol_count": 25, "alarm_wave_size": 22, "objectives_min": 2, "objectives_max": 2, "min_objective_dist": 1000.0, "night_chance": 0.35, "xp_mult": 2.35, "enemy_pool": ["zombie", "devil", "runner", "screamer", "spitter", "swamper", "bomber"], "new_monsters": []},
	{"level": 9, "title": "ГЕНЕРАЛ", "desc": "Один шанс. Ошибка стоит жизни.", "enemy_mult": 1.90, "time_mult": 0.90, "damage_mult": 1.50, "hp_mult": 1.75, "speed_mult": 1.75, "extra_count": 3.0, "modifier_count": 3, "spawn_interval": 2.0, "max_alive": 112, "group_min": 4, "group_max": 6, "patrol_count": 28, "alarm_wave_size": 24, "objectives_min": 2, "objectives_max": 3, "min_objective_dist": 1050.0, "night_chance": 0.40, "xp_mult": 2.60, "enemy_pool": ["zombie", "devil", "runner", "screamer", "spitter", "swamper", "bomber", "tank", "queen"], "new_monsters": ["tank", "queen"]},
	{"level": 10, "title": "МАРШАЛ", "desc": "Последнее задание. Держись до эвакуации.", "enemy_mult": 2.10, "time_mult": 0.85, "damage_mult": 1.60, "hp_mult": 1.75, "speed_mult": 1.75, "extra_count": 3.5, "modifier_count": 3, "spawn_interval": 1.5, "max_alive": 120, "group_min": 4, "group_max": 6, "patrol_count": 30, "alarm_wave_size": 25, "objectives_min": 2, "objectives_max": 3, "min_objective_dist": 1050.0, "night_chance": 0.45, "xp_mult": 2.80, "enemy_pool": ["zombie", "devil", "runner", "screamer", "spitter", "swamper", "bomber", "tank", "queen"], "new_monsters": []}
]

# ---------------------------------------------------------------- names

## Operation names are rolled from this list, so two runs never share a name.
const OPERATION_NAMES: Array[String] = [
	"ДЛИННЫЙ БАМБУК", "СЕРАЯ ГАЗЕЛЬ", "ЖЁЛТЫЙ КЛЮВ", "ТИХИЙ РУЧЕЙ",
	"МОКРЫЙ ЛИСТ", "СТАРЫЙ МОСТ", "ГЛУБОКАЯ ТЕНЬ", "КОСТЯНОЙ ПУТЬ",
	"ЗЕЛЁНЫЙ РУБЕЖ", "ПЕПЕЛЬНЫЙ ХОЛМ", "ДАЛЬНИЙ БУХТА", "СОЛДАТСКАЯ ТРОПА",
	"НОЧНОЙ ДОЖДЬ", "ТИХИЙ ПЕРЕДОК", "ЖЕЛЕЗНЫЙ ЛИСТ", "БУРЯН",
	"ПОРОСЛЬ", "СТУЖЕНЫЙ БЕРЕГ", "ТРИ СОСНЫ", "ПОСЛЕДНИЙ ПЕРЕХОД"
]


static func objective_by_id(id: String) -> Dictionary:
	for o in OBJECTIVES:
		if str(o.get("id", "")) == id:
			return o
	return {}


static func modifier_by_id(id: String) -> Dictionary:
	for m in MODIFIERS:
		if str(m.get("id", "")) == id:
			return m
	return {}


static func difficulty_by_index(index: int) -> Dictionary:
	if DIFFICULTIES.is_empty():
		return {}
	return DIFFICULTIES[clampi(index, 0, DIFFICULTIES.size() - 1)]


static func difficulty_count() -> int:
	return DIFFICULTIES.size()


static func operation_name(rng: RandomNumberGenerator) -> String:
	if OPERATION_NAMES.is_empty():
		return "ОПЕРАЦИЯ"
	return OPERATION_NAMES[rng.randi_range(0, OPERATION_NAMES.size() - 1)]


static func monster_title(id: String) -> String:
	return str(MONSTER_TITLES.get(id, id))


static func enemy_pool_for_difficulty(index: int) -> Array:
	var diff := difficulty_by_index(index)
	return diff.get("enemy_pool", ["zombie", "devil"]).duplicate()


static func is_monster_unlocked(monster_id: String, difficulty_index: int) -> bool:
	return enemy_pool_for_difficulty(difficulty_index).has(monster_id)


## Squad reinforcement pool for the given difficulty index (0..9),
## matching §21 of docs/DESIGN_HD1_VIETNAM.md: lvl 1 = 20, lvl 5 = 15, lvl 10 = 10.
static func reinforcements_for_difficulty(index: int) -> int:
	var level := clampi(index, 0, DIFFICULTIES.size() - 1) + 1
	return clampi(int(round(lerpf(20.0, 10.0, float(level - 1) / 9.0))), 10, 20)
