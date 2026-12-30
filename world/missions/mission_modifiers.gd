class_name MissionModifiers
extends RefCounted

## Data and rules for hidden station modifiers (§9, §17.4 of DESIGN_HD1_VIETNAM.md).
##
## Each objective station rolls 0..2 modifiers deterministically from the
## mission seed. Modifiers stay hidden until a player enters REVEAL_RADIUS,
## sleep when the squad moves farther than SLEEP_RADIUS, wake up again on
## return (without re-showing the banner), and grant bonus XP and samples
## when the objective is cleared.

const REVEAL_RADIUS: float = 300.0
const SLEEP_RADIUS: float = 900.0
const XP_BONUS_PER_MOD: float = 0.15
const SAMPLE_BONUS_PER_MOD: int = 1
const MAX_MODIFIERS_PER_STATION: int = 2

const MODIFIERS: Array[Dictionary] = [
	{
		"id": "monsoon",
		"badge": "МУС",
		"title": "Муссон",
		"desc": "Ливень: обзор -35%, шаги не слышны, броды глубокие",
		"min_difficulty": 1,
		"weight": 1.0,
		"incompatible": ["dry_season"],
	},
	{
		"id": "rice_fog",
		"badge": "ТУМ",
		"title": "Туман над рисом",
		"desc": "Туман постепенно накрывает точку. Вблизи видно лучше, чем вдали.",
		"min_difficulty": 1,
		"weight": 1.0,
		"incompatible": ["night_op"],
	},
	{
		"id": "jammer",
		"badge": "ГЛУ",
		"title": "Глушилка",
		"desc": "Стратагемы заблокированы в радиусе 600px до сноса антенны",
		"min_difficulty": 2,
		"weight": 1.0,
		"incompatible": ["no_air_support"],
	},
	{
		"id": "mined_village",
		"badge": "МИН",
		"title": "Заминированная деревня",
		"desc": "Вокруг точки x3 ловушек панджи и растяжек",
		"min_difficulty": 2,
		"weight": 1.0,
		"incompatible": [],
	},
	{
		"id": "agent_purple",
		"badge": "ХИМ",
		"title": "Агент Пурпурный",
		"desc": "Облака химиката: урон стоящим, убитые зомби встают снова",
		"min_difficulty": 3,
		"weight": 1.0,
		"incompatible": [],
	},
	{
		"id": "dry_season",
		"badge": "ОГН",
		"title": "Сухой сезон",
		"desc": "Выстрелы и взрывы поджигают траву, огонь ползёт",
		"min_difficulty": 3,
		"weight": 1.0,
		"incompatible": ["monsoon"],
	},
	{
		"id": "fever",
		"badge": "ЛИХ",
		"title": "Лихорадка",
		"desc": "Каждые 30с у случайного бойца дрожит прицел (+40% разброс)",
		"min_difficulty": 4,
		"weight": 1.0,
		"incompatible": [],
	},
	{
		"id": "rotten_mire",
		"badge": "ТРЯ",
		"title": "Гнилая трясина",
		"desc": "Вода у точки — трясина, из неё выныривают Болотники",
		"min_difficulty": 5,
		"weight": 1.0,
		"incompatible": [],
	},
	{
		"id": "vc_sniper",
		"badge": "СНА",
		"title": "Снайпер Вьетконга",
		"desc": "Зомби-снайпер бьёт издалека по блику; убей чтобы снять",
		"min_difficulty": 5,
		"weight": 1.0,
		"incompatible": [],
	},
	{
		"id": "night_op",
		"badge": "НОЧ",
		"title": "Ночная операция",
		"desc": "Темно, только фонари и вспышки; осветительная бесплатна",
		"min_difficulty": 6,
		"weight": 1.0,
		"incompatible": ["rice_fog"],
	},
	{
		"id": "comms_intercept",
		"badge": "СВЯ",
		"title": "Перехват связи",
		"desc": "Мини-карта и карта [TAB] отключены возле точки",
		"min_difficulty": 6,
		"weight": 1.0,
		"incompatible": [],
	},
	{
		"id": "no_air_support",
		"badge": "ПВО",
		"title": "Нет авиаподдержки",
		"desc": "Авиа-стратагемы недоступны у точки, турели работают",
		"min_difficulty": 7,
		"weight": 1.0,
		"incompatible": ["jammer"],
	},
	{
		"id": "horde",
		"badge": "ОРД",
		"title": "Орда",
		"desc": "Интервал спавна x0.5, лимит врагов x1.5 у точки",
		"min_difficulty": 8,
		"weight": 1.0,
		"incompatible": [],
	},
	{
		"id": "lair",
		"badge": "ЛОГ",
		"title": "Логово",
		"desc": "У точки спавнится Королева гнезда (мини-босс)",
		"min_difficulty": 9,
		"weight": 1.0,
		"incompatible": [],
	},
]


static func get_by_id(id: String) -> Dictionary:
	for m in MODIFIERS:
		if str(m.get("id", "")) == id:
			return m
	return {}


static func are_compatible(a_id: String, b_id: String) -> bool:
	if a_id == b_id:
		return false
	var a := get_by_id(a_id)
	var b := get_by_id(b_id)
	var a_inc: Array = a.get("incompatible", [])
	var b_inc: Array = b.get("incompatible", [])
	return not a_inc.has(b_id) and not b_inc.has(a_id)


static func _target_count(difficulty_level: int, rng: RandomNumberGenerator) -> int:
	var lvl := clampi(difficulty_level, 1, 10)
	if lvl <= 3:
		var chance := 0.50 if lvl == 1 else (0.65 if lvl == 2 else 0.80)
		return 1 if rng.randf() < chance else 0
	if lvl <= 7:
		if lvl >= 6 and rng.randf() < 0.25:
			return 2
		return 1
	# lvl 8..10: 1 or 2 modifiers, higher chance for 2
	var two_chance := 0.60 if lvl == 8 else (0.75 if lvl == 9 else 0.85)
	return 2 if rng.randf() < two_chance else 1


static func roll_for_station(difficulty_level: int, rng: RandomNumberGenerator, excluded:Array=[]) -> Array[Dictionary]:
	var lvl := clampi(difficulty_level, 1, 10)
	var want := mini(_target_count(lvl, rng), MAX_MODIFIERS_PER_STATION)
	var out: Array[Dictionary] = []
	if want <= 0:
		return out

	var pool: Array[Dictionary] = []
	for m in MODIFIERS:
		if str(m.get("id","")) != "night_op" and not str(m.get("id","")) in excluded and int(m.get("min_difficulty", 1)) <= lvl:
			pool.append(m)

	while out.size() < want and not pool.is_empty():
		var eligible: Array[Dictionary] = []
		var total_weight := 0.0
		for cand in pool:
			var cand_id := str(cand.get("id", ""))
			var ok := true
			for picked in out:
				if not are_compatible(cand_id, str(picked.get("id", ""))):
					ok = false
					break
			if ok:
				eligible.append(cand)
				total_weight += maxf(float(cand.get("weight", 1.0)), 0.001)
		if eligible.is_empty():
			break
		var pick_roll := rng.randf() * total_weight
		var acc := 0.0
		var chosen: Dictionary = eligible[eligible.size() - 1]
		for cand in eligible:
			acc += maxf(float(cand.get("weight", 1.0)), 0.001)
			if pick_roll <= acc:
				chosen = cand
				break
		out.append(chosen)
		pool.erase(chosen)

	return out


static func compute_reward_bonus(mods: Array) -> Dictionary:
	var n := mods.size()
	return {
		"xp_mult": 1.0 + XP_BONUS_PER_MOD * float(n),
		"bonus_samples": SAMPLE_BONUS_PER_MOD * n,
	}
