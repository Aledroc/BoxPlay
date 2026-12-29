class_name ProgressionData
extends RefCounted

## Player rank table (1..25) and mission XP calculation per DESIGN_HD1_VIETNAM.md §11.3 & §12.1.

const SQUAD_PREPARATION=preload("res://scripts/squad_preparation.gd")
const MAX_RANK: int = 25
const RANDOM_LOADOUT_XP_RATE:=0.25

const RANK_TABLE: Array[Dictionary] = [
	{"rank": 1, "xp_required": 0, "title": "Рядовой"},
	{"rank": 2, "xp_required": 400, "title": "Рядовой 1-го класса"},
	{"rank": 3, "xp_required": 950, "title": "Капрал"},
	{"rank": 4, "xp_required": 1700, "title": "Сержант"},
	{"rank": 5, "xp_required": 2700, "title": "Штаб-сержант"},
	{"rank": 6, "xp_required": 4000, "title": "Сержант 1-го класса"},
	{"rank": 7, "xp_required": 5600, "title": "Мастер-сержант"},
	{"rank": 8, "xp_required": 7500, "title": "Первый сержант"},
	{"rank": 9, "xp_required": 9750, "title": "Сержант-майор"},
	{"rank": 10, "xp_required": 12400, "title": "Прапорщик"},
	{"rank": 11, "xp_required": 15500, "title": "Старший прапорщик"},
	{"rank": 12, "xp_required": 19100, "title": "Второй лейтенант"},
	{"rank": 13, "xp_required": 23250, "title": "Первый лейтенант"},
	{"rank": 14, "xp_required": 28000, "title": "Капитан"},
	{"rank": 15, "xp_required": 33400, "title": "Майор"},
	{"rank": 16, "xp_required": 39500, "title": "Подполковник"},
	{"rank": 17, "xp_required": 46300, "title": "Полковник"},
	{"rank": 18, "xp_required": 53800, "title": "Бригадный генерал"},
	{"rank": 19, "xp_required": 62100, "title": "Генерал-майор"},
	{"rank": 20, "xp_required": 71200, "title": "Генерал-лейтенант"},
	{"rank": 21, "xp_required": 81200, "title": "Генерал армии"},
	{"rank": 22, "xp_required": 92100, "title": "Ветеран 1-го тура"},
	{"rank": 23, "xp_required": 104000, "title": "Ветеран 2-го тура"},
	{"rank": 24, "xp_required": 117000, "title": "Командир эскадрильи"},
	{"rank": 25, "xp_required": 131000, "title": "Легенда Вьетнама"}
]


# Canonical catalogues own requirements. The table above retains XP and titles;
# never show obsolete aliases or duplicate whole-rank text as item names.
static func get_rank_entry(rank: int) -> Dictionary:
	var idx := clampi(rank,1,MAX_RANK)-1
	var entry:Dictionary=RANK_TABLE[idx].duplicate(true)
	var ids:=get_unlocks_for_rank(idx+1)
	var names:Array[String]=[]
	for id in ids:names.append(get_unlock_name(id))
	entry["unlock_ids"]=ids
	entry["unlock_id"]=ids[0] if not ids.is_empty() else ""
	entry["unlock_name"]=", ".join(names)
	return entry

static func get_rank_title(rank: int) -> String:
	return str(RANK_TABLE[clampi(rank,1,MAX_RANK)-1].title)

static func get_unlock_name(id:String)->String:
	if id.begins_with("beer:"):return str(OysterLoreData.get_drink(id.trim_prefix("beer:")).name)
	if id in SQUAD_PREPARATION.IDS:return str(SQUAD_PREPARATION.definition(id).get("name",id))
	if StratagemData.STRATAGEMS.has(id):return str(StratagemData.get_stratagem(id).get("name",id))
	return str(WeaponData.get_weapon(id).get("name",id))

static func get_unlock_kind(id:String)->String:
	if id.begins_with("beer:"):return "НАПИТОК"
	if id in SQUAD_PREPARATION.IDS:return "УСИЛЕНИЕ"
	if StratagemData.STRATAGEMS.has(id):
		return "СНАРЯЖЕНИЕ / ВЫЗОВ" if WeaponData.WEAPONS.has(id) else "СТРАТАГЕМА"
	return "ОРУЖИЕ"

static func get_unlocks_for_rank(rank: int) -> Array[String]:
	var out:Array[String]=[]
	if rank<1 or rank>MAX_RANK:return out
	for id in WeaponData.get_all_ids():
		if int(WeaponData.WEAPONS[id].get("rank",99))==rank:out.append(id)
	for id in StratagemData.selectable_ids():
		if StratagemData.required_rank(id)==rank and id not in out:out.append(id)
	for id in SQUAD_PREPARATION.IDS:
		if SQUAD_PREPARATION.required_rank(id)==rank and id not in out:out.append(id)
	for drink in OysterLoreData.DRINKS:
		if OysterLoreData.required_rank(str(drink.id))==rank:out.append("beer:"+str(drink.id))
	return out

static func get_required_rank_for_item(item_id:String)->int:
	var needle:=item_id.strip_edges().to_lower()
	if needle.begins_with("beer:"):return OysterLoreData.required_rank(needle.trim_prefix("beer:"))
	if needle in ["shotgun","uzi","pistol","grenade","machete"]:return 1
	if WeaponData.WEAPONS.has(needle):return int(WeaponData.WEAPONS[needle].get("rank",99))
	if StratagemData.STRATAGEMS.has(needle):return StratagemData.required_rank(needle)
	if needle in SQUAD_PREPARATION.IDS:return SQUAD_PREPARATION.required_rank(needle)
	if WeaponData.has_weapon(needle):return int(WeaponData.get_weapon(needle).get("rank",99))
	return 99

static func get_rank_for_xp(total_xp: int) -> int:
	var xp := maxi(0, total_xp)
	var result := 1
	for entry in RANK_TABLE:
		if xp >= int(entry.get("xp_required", 0)):
			result = int(entry.get("rank", 1))
		else:
			break
	return clampi(result, 1, MAX_RANK)


static func get_xp_for_next_rank(rank: int) -> int:
	if rank >= MAX_RANK:
		return int((RANK_TABLE[MAX_RANK - 1] as Dictionary).get("xp_required", 0))
	var next_idx := clampi(rank, 1, MAX_RANK - 1)
	return int((RANK_TABLE[next_idx] as Dictionary).get("xp_required", 0))


static func get_rank_progress(total_xp: int) -> Dictionary:
	var xp := maxi(0, total_xp)
	var rank := get_rank_for_xp(xp)
	var entry := get_rank_entry(rank)
	var current_floor := int(entry.get("xp_required", 0))
	var is_max := rank >= MAX_RANK
	var next_threshold := get_xp_for_next_rank(rank)
	var ratio := 1.0
	if not is_max and next_threshold > current_floor:
		ratio = clampf(float(xp - current_floor) / float(next_threshold - current_floor), 0.0, 1.0)
	return {
		"rank": rank,
		"title": String(entry.get("title", "")),
		"xp": xp,
		"current_floor": current_floor,
		"next_threshold": next_threshold,
		"progress_ratio": ratio,
		"is_max": is_max
	}


static func get_unlocks_up_to_rank(rank: int) -> Array[String]:
	var out: Array[String] = []
	var clamped := clampi(rank, 1, MAX_RANK)
	for r in range(1, clamped + 1):
		for uid in get_unlocks_for_rank(r):
			if not out.has(uid):
				out.append(uid)
	return out


## §11.3 formula:
## XP = (base_by_difficulty * completed_objectives) + modifier_bonuses - death_penalty (-5% per death, capped at 50%).
static func calculate_mission_xp(params: Dictionary) -> Dictionary:
	var difficulty_index := clampi(int(params.get("difficulty_index", 0)), 0, 9)
	var completed_objectives := maxi(0, int(params.get("completed_objectives", 0)))
	var modifier_count := maxi(0, int(params.get("modifier_count", 0)))
	var deaths := maxi(0, int(params.get("deaths", 0)))

	var base_per_objective := 100 + difficulty_index * 35
	var objective_xp := base_per_objective * completed_objectives
	var modifier_bonus := modifier_count * (40 + difficulty_index * 15)
	var side_bonus:=maxi(0,int(params.get("side_bonus",0)))
	# A physically delivered main-objective survivor is a confirmed task
	# contribution even when the remaining survivors or paperwork fail.
	var rescued_count:=maxi(0,int(params.get("rescued_count",0)))
	var rescue_bonus:=rescued_count*roundi(float(base_per_objective)*.5)
	var subtotal := objective_xp + modifier_bonus + side_bonus + rescue_bonus
	var death_penalty_pct := minf(0.50, float(deaths) * 0.05)
	var death_penalty := int(round(float(subtotal) * death_penalty_pct))
	var earned_xp := maxi(0, subtotal - death_penalty)
	var random_bonus := roundi(earned_xp * RANDOM_LOADOUT_XP_RATE) if bool(params.get("random_loadout",false)) else 0
	var total_xp := earned_xp + random_bonus

	return {
		"base_per_objective": base_per_objective,
		"objective_xp": objective_xp,
		"modifier_bonus": modifier_bonus,
		"side_bonus": side_bonus,
		"rescued_count": rescued_count,
		"rescue_bonus": rescue_bonus,
		"subtotal": subtotal,
		"deaths": deaths,
		"death_penalty_pct": death_penalty_pct,
		"death_penalty": death_penalty,
		"total_xp": total_xp,
		"random_bonus": random_bonus
	}
