class_name ProgressionData
extends RefCounted

## Player rank table (1..25) and mission XP calculation per DESIGN_HD1_VIETNAM.md §11.3 & §12.1.

const SQUAD_PREPARATION=preload("res://scripts/squad_preparation.gd")
const MAX_RANK: int = 25
const RANDOM_LOADOUT_XP_RATE:=0.25

const RANK_TABLE: Array[Dictionary] = [
	{"rank": 1, "xp_required": 0, "title": "Рядовой", "unlock_id": "m16a1", "unlock_ids": ["m16a1", "m1911", "m26"], "unlock_name": "M16A1, M1911, M26 «Лимон»"},
	{"rank": 2, "xp_required": 400, "title": "Рядовой 1-го класса", "unlock_id": "m1_carbine", "unlock_ids": ["m1_carbine"], "unlock_name": "M1 Carbine"},
	{"rank": 3, "xp_required": 950, "title": "Капрал", "unlock_id": "mg_turret", "unlock_ids": ["m3_grease_gun", "signal_decoy", "mg_turret"], "unlock_name": "M3 «Маслёнка», Пулемётная турель"},
	{"rank": 4, "xp_required": 1700, "title": "Сержант", "unlock_id": "m14", "unlock_ids": ["m14", "m1911_ap"], "unlock_name": "M14, M1911 (усиленный)"},
	{"rank": 5, "xp_required": 2700, "title": "Штаб-сержант", "unlock_id": "napalm", "unlock_ids": ["sw_model_10", "napalm"], "unlock_name": "S&W Model 10, Напалмовый удар"},
	{"rank": 6, "xp_required": 4000, "title": "Сержант 1-го класса", "unlock_id": "ithaca_37", "unlock_ids": ["ithaca_37"], "unlock_name": "Ithaca 37"},
	{"rank": 7, "xp_required": 5600, "title": "Мастер-сержант", "unlock_id": "smoke_screen", "unlock_ids": ["m18_smoke", "smoke_screen"], "unlock_name": "M18 дымовая, Дымовая завеса"},
	{"rank": 8, "xp_required": 7500, "title": "Первый сержант", "unlock_id": "m60", "unlock_ids": ["m60"], "unlock_name": "Пулемёт M60"},
	{"rank": 9, "xp_required": 9750, "title": "Сержант-майор", "unlock_id": "tunnel_rat", "unlock_ids": ["tunnel_rat"], "unlock_name": "Обрез «Тоннельная крыса»"},
	{"rank": 10, "xp_required": 12400, "title": "Прапорщик", "unlock_id": "mortar_barrage", "unlock_ids": ["xm177", "mortar_barrage"], "unlock_name": "XM177 «CAR-15», Миномётный залп"},
	{"rank": 11, "xp_required": 15500, "title": "Старший прапорщик", "unlock_id": "flamethrower_m2a1", "unlock_ids": ["flamethrower_m2a1"], "unlock_name": "Огнемёт M2A1"},
	{"rank": 12, "xp_required": 19100, "title": "Второй лейтенант", "unlock_id": "ac47_spooky", "unlock_ids": ["m21", "ac47_spooky"], "unlock_name": "M21 снайперская, AC-47 «Спуки»"},
	{"rank": 13, "xp_required": 23250, "title": "Первый лейтенант", "unlock_id": "claymore", "unlock_ids": ["claymore"], "unlock_name": "Мина Клеймор M18A1"},
	{"rank": 14, "xp_required": 28000, "title": "Капитан", "unlock_id": "ak47", "unlock_ids": ["ak47"], "unlock_name": "АК-47 (трофейный)"},
	{"rank": 15, "xp_required": 33400, "title": "Майор", "unlock_id": "shotgun_turret", "unlock_ids": ["blooper_m79", "shotgun_turret"], "unlock_name": "Обрез M79 «Блупер», Дробовиковая турель"},
	{"rank": 16, "xp_required": 39500, "title": "Подполковник", "unlock_id": "m79_thumper", "unlock_ids": ["m79_thumper"], "unlock_name": "M79 «Тампер»"},
	{"rank": 17, "xp_required": 46300, "title": "Полковник", "unlock_id": "flame_turret", "unlock_ids": ["m34_wp", "flame_turret"], "unlock_name": "Белый фосфор M34, Огнемётная турель"},
	{"rank": 18, "xp_required": 53800, "title": "Бригадный генерал", "unlock_id": "crossbow", "unlock_ids": ["crossbow"], "unlock_name": "Китайский арбалет (трофей)"},
	{"rank": 19, "xp_required": 62100, "title": "Генерал-майор", "unlock_id": "rocket_turret", "unlock_ids": ["dynamite", "rocket_turret"], "unlock_name": "Динамит, Ракетная турель"},
	{"rank": 20, "xp_required": 71200, "title": "Генерал-лейтенант", "unlock_id": "b52_carpet", "unlock_ids": ["flare_gun", "b52_carpet"], "unlock_name": "Ракетница, Ковровая бомбардировка B-52"},
	{"rank": 21, "xp_required": 81200, "title": "Генерал армии", "unlock_id": "at_mine", "unlock_ids": ["m72_law", "at_mine"], "unlock_name": "M72 LAW, Противотанковая мина"},
	{"rank": 22, "xp_required": 92100, "title": "Ветеран 1-го тура", "unlock_id": "napalm_barrel", "unlock_ids": ["napalm_barrel"], "unlock_name": "Напалм-бочка"},
	{"rank": 23, "xp_required": 104000, "title": "Ветеран 2-го тура", "unlock_id": "tesla_coil", "unlock_ids": ["m67_recoilless", "tesla_coil"], "unlock_name": "Безоткатка M67, Электротурель"},
	{"rank": 24, "xp_required": 117000, "title": "Командир эскадрильи", "unlock_id": "recon_flare", "unlock_ids": ["recon_flare"], "unlock_name": "Осветительная ракета"},
	{"rank": 25, "xp_required": 131000, "title": "Легенда Вьетнама", "unlock_id": "m151_jeep", "unlock_ids": ["m151_jeep"], "unlock_name": "Джип M151"}
]


static func get_rank_entry(rank: int) -> Dictionary:
	var idx := clampi(rank, 1, MAX_RANK) - 1
	var entry:Dictionary=RANK_TABLE[idx].duplicate(true)
	var ids:=get_unlocks_for_rank(idx+1)
	var names:Array[String]=[]
	for id in ids:
		var data:=SQUAD_PREPARATION.definition(id) if id in SQUAD_PREPARATION.IDS else (StratagemData.get_stratagem(id) if StratagemData.STRATAGEMS.has(id) else WeaponData.get_weapon(id))
		names.append(str(data.get("name",id)))
	entry["unlock_ids"]=ids
	entry["unlock_id"]=ids[0] if not ids.is_empty() else ""
	entry["unlock_name"]=", ".join(names)
	return entry


static func get_rank_title(rank: int) -> String:
	return String(get_rank_entry(rank).get("title", ""))


static func get_unlocks_for_rank(rank: int) -> Array[String]:
	var out: Array[String] = []
	var entry:Dictionary=RANK_TABLE[clampi(rank,1,MAX_RANK)-1]
	for raw in entry.get("unlock_ids",[]):
		var uid:=str(raw).strip_edges()
		# Keep canonical weapon unlocks; outdated stratagem aliases are
		# replaced by actual catalogue IDs below.
		if WeaponData.WEAPONS.has(uid) and not out.has(uid):out.append(uid)
	for id in StratagemData.selectable_ids():
		if StratagemData.required_rank(id)==rank and not out.has(id):out.append(id)
	for id in SQUAD_PREPARATION.IDS:
		if SQUAD_PREPARATION.required_rank(id)==rank and not out.has(id):out.append(id)
	return out


static func get_required_rank_for_item(item_id: String) -> int:
	var needle := item_id.strip_edges().to_lower()
	if needle.is_empty():
		return 1
	if WeaponData.has_weapon(needle):
		needle = WeaponData.resolve_id(needle)
	elif StratagemData.STRATAGEMS.has(needle):
		return StratagemData.required_rank(needle)
	elif needle in SQUAD_PREPARATION.IDS:return SQUAD_PREPARATION.required_rank(needle)
	for entry in RANK_TABLE:
		var r := int(entry.get("rank", 1))
		var ids := get_unlocks_for_rank(r)
		if ids.has(needle):
			return r
	return 1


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
