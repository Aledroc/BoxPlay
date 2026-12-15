class_name UpgradeManager
extends Node

signal combo_updated(combo_count: int, multiplier: int)
signal combo_reset()
signal weapon_unlocked(slot_index: int, weapon_id: String)
signal weapon_upgraded(slot_index: int, weapon_id: String, upgrade_info: Dictionary)
signal score_awarded(amount: int, current_score: int, multiplier: int)

const BASE_FPS: float = 25.0
const BASE_ZOMBIE_SCORE: int = 100

# Dynamic decay time matching AS2 CUpgrades.GetTicks(mMultiplier) / 25.0
# Kept as a var named COMBO_DECAY_TIME so hud.gd reads um.combo_timer / um.COMBO_DECAY_TIME cleanly.
var COMBO_DECAY_TIME: float = 3.0

# Weapon slot mappings matching HUD/Player slots 1-9 and AS2 CUpgrades.as unlock thresholds:
# Slot 1: Pistol (Default)
# Slot 2: Shotgun (AS2 x10)
# Slot 3: UZI (AS2 x5)
# Slot 4: Grenade (AS2 x20)
# Slot 5: Barrel (AS2 x15)
# Slot 6: Mine / Claymore (AS2 x40)
# Slot 7: Rocket (AS2 x50)
# Slot 8: Railgun (AS2 x70)
# Slot 9: Fake Wall (AS2 x30)
const SLOT_CONFIG: Dictionary = {
	1: {"id": "pistol", "name": "Pistol", "min_mult": 1, "min_kills": 0, "default": true, "refill": 0},
	2: {"id": "shotgun", "name": "Shotgun", "min_mult": 10, "min_kills": 10, "default": false, "refill": 20},
	3: {"id": "uzi", "name": "UZI", "min_mult": 5, "min_kills": 5, "default": false, "refill": 100},
	4: {"id": "grenade", "name": "Grenade", "min_mult": 20, "min_kills": 20, "default": false, "refill": 20},
	5: {"id": "barrel", "name": "Barrel", "min_mult": 15, "min_kills": 15, "default": false, "refill": 10},
	6: {"id": "mine", "name": "Mine", "min_mult": 40, "min_kills": 40, "default": false, "refill": 10},
	7: {"id": "rocket", "name": "Rocket", "min_mult": 50, "min_kills": 50, "default": false, "refill": 20},
	8: {"id": "railgun", "name": "Railgun", "min_mult": 70, "min_kills": 70, "default": false, "refill": 15},
	9: {"id": "fake_wall", "name": "Wall", "min_mult": 30, "min_kills": 30, "default": false, "refill": 5}
}

# Exact AS2 CUpgrades.as multiplier table (InitLists lines 414-471)
const AS2_MULTIPLIER_UPGRADES: Array[Dictionary] = [
	{"mult": 3,   "target": "pistol",    "prop": "FastFire",       "name": "Pistol+: Fast Fire"},
	{"mult": 5,   "target": "player",    "prop": "NW_uzi",         "weapon": "uzi",       "name": "New Weapon: UZI (Key 3)"},
	{"mult": 8,   "target": "pistol",    "prop": "DoubleDamage",   "name": "Pistol+: Double Damage"},
	{"mult": 10,  "target": "player",    "prop": "NW_shotgun",     "weapon": "shotgun",   "name": "New Weapon: Shotgun (Key 2)"},
	{"mult": 13,  "target": "uzi",       "prop": "RapidFire",      "name": "UZI+: Rapid Fire"},
	{"mult": 15,  "target": "player",    "prop": "NW_barrel",      "weapon": "barrel",    "name": "New Weapon: Barrel (Key 5)"},
	{"mult": 17,  "target": "uzi",       "prop": "DoubleAmmo",     "name": "UZI+: Double Ammo"},
	{"mult": 18,  "target": "shotgun",   "prop": "FastFire",       "name": "Shotgun+: Fast Fire"},
	{"mult": 20,  "target": "player",    "prop": "NW_grenade",     "weapon": "grenade",   "name": "New Weapon: Grenade (Key 4)"},
	{"mult": 21,  "target": "shotgun",   "prop": "DoubleAmmo",     "name": "Shotgun+: Double Ammo"},
	{"mult": 23,  "target": "uzi",       "prop": "LongShot",       "name": "UZI+: Long Shot"},
	{"mult": 26,  "target": "barrel",    "prop": "DoubleAmmo",     "name": "Barrel+: Double Ammo"},
	{"mult": 30,  "target": "player",    "prop": "NW_fakewall",    "weapon": "fake_wall", "name": "New Weapon: Fake Walls (Key 9)"},
	{"mult": 31,  "target": "shotgun",   "prop": "WideShot",       "name": "Shotgun+: Wide Shot"},
	{"mult": 32,  "target": "barrel",    "prop": "BigBang",        "name": "Barrel+: Big Bang"},
	{"mult": 33,  "target": "grenade",   "prop": "ClusterExplode", "name": "Grenade+: Cluster Explode"},
	{"mult": 35,  "target": "shotgun",   "prop": "LongShot",       "name": "Shotgun+: Long Shot"},
	{"mult": 36,  "target": "barrel",    "prop": "QuadAmmo",       "name": "Barrel+: Quad Ammo"},
	{"mult": 37,  "target": "fake_wall", "prop": "DoubleAmmo",     "name": "Fake Wall+: Double Ammo"},
	{"mult": 39,  "target": "uzi",       "prop": "QuadAmmo",       "name": "UZI+: Quad Ammo"},
	{"mult": 40,  "target": "player",    "prop": "NW_mine",        "weapon": "mine",      "name": "New Weapon: Claymore (Key 6)"},
	{"mult": 41,  "target": "shotgun",   "prop": "QuadAmmo",       "name": "Shotgun+: Quad Ammo"},
	{"mult": 42,  "target": "grenade",   "prop": "DoubleAmmo",     "name": "Grenade+: Double Ammo"},
	{"mult": 43,  "target": "shotgun",   "prop": "RapidFire",      "name": "Shotgun+: Rapid Fire"},
	{"mult": 44,  "target": "barrel",    "prop": "BiggerBang",     "name": "Barrel+: Bigger Bang"},
	{"mult": 45,  "target": "grenade",   "prop": "BigBang",        "name": "Grenade+: Big Bang"},
	{"mult": 47,  "target": "mine",      "prop": "ClusterExplode", "name": "Claymore+: Cluster Explode"},
	{"mult": 48,  "target": "uzi",       "prop": "DoubleDamage",   "name": "UZI+: Double Damage"},
	{"mult": 50,  "target": "player",    "prop": "NW_rocket",      "weapon": "rocket",    "name": "New Weapon: Rocket (Key 7)"},
	{"mult": 51,  "target": "shotgun",   "prop": "WiderShot",      "name": "Shotgun+: Wider Shot"},
	{"mult": 52,  "target": "grenade",   "prop": "QuadAmmo",       "name": "Grenade+: Quad Ammo"},
	{"mult": 53,  "target": "fake_wall", "prop": "QuadAmmo",       "name": "Fake Wall+: Quad Ammo"},
	{"mult": 54,  "target": "mine",      "prop": "DoubleAmmo",     "name": "Claymore+: Double Ammo"},
	{"mult": 56,  "target": "shotgun",   "prop": "DoubleDamage",   "name": "Shotgun+: Double Damage"},
	{"mult": 57,  "target": "grenade",   "prop": "BiggerBang",     "name": "Grenade+: Bigger Bang"},
	{"mult": 58,  "target": "mine",      "prop": "BigBang",        "name": "Claymore+: Big Bang"},
	{"mult": 59,  "target": "rocket",    "prop": "FastFire",       "name": "Rocket+: Fast Fire"},
	{"mult": 61,  "target": "uzi",       "prop": "InfinateRange",  "name": "UZI+: Infinite Range"},
	{"mult": 62,  "target": "mine",      "prop": "BiggerBang",     "name": "Claymore+: Bigger Bang"},
	{"mult": 64,  "target": "mine",      "prop": "QuadAmmo",       "name": "Claymore+: Quad Ammo"},
	{"mult": 66,  "target": "rocket",    "prop": "DoubleAmmo",     "name": "Rocket+: Double Ammo"},
	{"mult": 70,  "target": "player",    "prop": "NW_railgun",     "weapon": "railgun",   "name": "New Weapon: Railgun (Key 8)"},
	{"mult": 72,  "target": "rocket",    "prop": "BigBang",        "name": "Rocket+: Big Bang"},
	{"mult": 78,  "target": "railgun",   "prop": "FastFire",       "name": "Railgun+: Fast Fire"},
	{"mult": 80,  "target": "railgun",   "prop": "DoubleAmmo",     "name": "Railgun+: Double Ammo"},
	{"mult": 85,  "target": "rocket",    "prop": "QuadAmmo",       "name": "Rocket+: Quad Ammo"},
	{"mult": 90,  "target": "uzi",       "prop": "QuadDamage",     "name": "UZI+: Quad Damage"},
	{"mult": 100, "target": "railgun",   "prop": "RapidFire",      "name": "Railgun+: Rapid Fire"},
	{"mult": 105, "target": "rocket",    "prop": "BiggerBang",     "name": "Rocket+: Bigger Bang"},
	{"mult": 110, "target": "railgun",   "prop": "QuadAmmo",       "name": "Railgun+: Quad Ammo"},
	{"mult": 120, "target": "rocket",    "prop": "RapidFire",      "name": "Rocket+: Rapid Fire"},
	{"mult": 125, "target": "railgun",   "prop": "LongShot",       "name": "Railgun+: Long Shot"}
]

# Runtime Combo & Score State
var combo_count: int = 0
var current_multiplier: int = 1
var max_combo: int = 0
var max_multiplier: int = 1
var combo_timer: float = 0.0
var multiple_kill_timer: float = 0.0
var score: int = 0
var total_kills: int = 0

var unlocked_slots: Dictionary = {}
# target_id -> { prop: true }
var active_upgrades: Dictionary = {}
var _triggered_milestones: Dictionary = {}

var linked_world: Node = null
var linked_hud: Node = null
var linked_players: Array[Node] = []


func _ready() -> void:
	reset()


func reset() -> void:
	combo_count = 0
	current_multiplier = 1
	combo_timer = 0.0
	multiple_kill_timer = 0.0
	COMBO_DECAY_TIME = get_decay_duration(1)
	score = 0
	total_kills = 0
	max_combo = 0
	max_multiplier = 1
	unlocked_slots.clear()
	active_upgrades.clear()
	_triggered_milestones.clear()

	for slot in SLOT_CONFIG.keys():
		unlocked_slots[slot] = SLOT_CONFIG[slot].get("default", false)

	_sync_hud_all()


func setup(world: Node, hud: Node = null, players: Array = []) -> void:
	reset()
	linked_world = world
	linked_hud = hud
	linked_players.clear()
	for p in players:
		if is_instance_valid(p):
			linked_players.append(p)

	var is_dm := false
	if world and "is_deathmatch" in world and world.is_deathmatch:
		is_dm = true
	elif has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		if gm.game_mode == GameManager.GameMode.DEATHMATCH:
			is_dm = true

	if is_dm:
		for slot in SLOT_CONFIG.keys():
			unlocked_slots[slot] = true
		# AS2 CUpgrades.SetDifficulty DeathMatch -> multiplier 200
		_apply_silent_starting_multiplier(200)
	else:
		var start_mult := 1
		if is_inside_tree() and has_node("/root/SaveData"):
			var sd = get_node("/root/SaveData")
			if "difficulty" in sd:
				match int(sd.difficulty):
					1: start_mult = 10
					2: start_mult = 30
					3: start_mult = 50
					_: start_mult = 1
		if start_mult > 1:
			_apply_silent_starting_multiplier(start_mult)

	_sync_hud_all()


func _apply_silent_starting_multiplier(target_mult: int) -> void:
	var prev_silent := false
	if linked_hud and is_instance_valid(linked_hud) and "silent_messages" in linked_hud:
		prev_silent = linked_hud.silent_messages
		linked_hud.silent_messages = true

	for m in range(2, target_mult + 1):
		current_multiplier = m
		_process_multiplier_milestones(m)
	max_multiplier = maxi(max_multiplier, current_multiplier)
	COMBO_DECAY_TIME = get_decay_duration(current_multiplier)
	combo_timer = COMBO_DECAY_TIME

	if linked_hud and is_instance_valid(linked_hud) and "silent_messages" in linked_hud:
		linked_hud.silent_messages = prev_silent


func get_decay_duration(mult_index: int) -> float:
	# AS2 CUpgrades.GetTicks(index):
	# index = 100 - (min(index, 100) - 1)
	# ticks = pow(index, 2.5) / 100000.0 * (25 * 3 - 3) + 3
	var clamped_idx := clampi(mult_index, 1, 100)
	var inv := 100.0 - float(clamped_idx - 1)
	var ticks := pow(inv, 2.5) / 100000.0 * (BASE_FPS * 3.0 - 3.0) + 3.0
	return ticks / BASE_FPS


func _physics_process(delta: float) -> void:
	if multiple_kill_timer > 0.0:
		multiple_kill_timer -= delta
		if multiple_kill_timer <= 0.0:
			combo_count = 0

	if current_multiplier > 1 and combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			_decay_combo()


## Called whenever an enemy dies
func register_kill(enemy: Node = null, points: int = BASE_ZOMBIE_SCORE) -> void:
	if enemy != null and "score_value" in enemy and points == BASE_ZOMBIE_SCORE:
		points = int(enemy.score_value)

	combo_count += 1
	total_kills += 1

	# AS2 CUpgrades.LogKills(1): ++mMultipleKill; ++mMultiplier;
	var old_multiplier := current_multiplier
	current_multiplier = mini(current_multiplier + 1, 999)

	COMBO_DECAY_TIME = get_decay_duration(current_multiplier)
	combo_timer = COMBO_DECAY_TIME
	multiple_kill_timer = get_decay_duration(combo_count) / 6.0

	var added_score := points * current_multiplier
	score += added_score

	if combo_count > max_combo:
		max_combo = combo_count
	if current_multiplier > max_multiplier:
		max_multiplier = current_multiplier

	if current_multiplier > old_multiplier:
		_process_multiplier_milestones(current_multiplier)

	combo_updated.emit(combo_count, current_multiplier)
	score_awarded.emit(added_score, score, current_multiplier)

	if linked_hud and is_instance_valid(linked_hud):
		if linked_hud.has_method("set_score"):
			linked_hud.set_score(score, current_multiplier)


func _decay_combo() -> void:
	# AS2 CUpgrades.Process: if (mMultiplierTick-- < 0) --mMultiplier;
	if current_multiplier > 1:
		current_multiplier = maxi(1, current_multiplier - 1)
		COMBO_DECAY_TIME = get_decay_duration(current_multiplier)
		if current_multiplier > 1:
			combo_timer = COMBO_DECAY_TIME
			combo_updated.emit(combo_count, current_multiplier)
		else:
			combo_timer = 0.0
			combo_count = 0
			combo_reset.emit()

		if linked_hud and is_instance_valid(linked_hud):
			if linked_hud.has_method("set_score"):
				linked_hud.set_score(score, current_multiplier)


func _process_multiplier_milestones(mult_val: int) -> void:
	for entry in AS2_MULTIPLIER_UPGRADES:
		if int(entry["mult"]) != mult_val:
			continue
		var key := "%d_%s_%s" % [mult_val, entry["target"], entry["prop"]]
		if _triggered_milestones.get(key, false):
			continue
		_triggered_milestones[key] = true

		if entry["target"] == "player":
			var wep_id: String = entry["weapon"]
			var slot_idx := get_slot_for_weapon_id(wep_id)
			if slot_idx > 0:
				var cfg: Dictionary = SLOT_CONFIG[slot_idx]
				if not unlocked_slots.get(slot_idx, false):
					_unlock_slot(slot_idx, cfg)
				else:
					_on_tier_milestone_reached(slot_idx, cfg)
			if linked_hud and is_instance_valid(linked_hud) and linked_hud.has_method("add_message_upgrade"):
				linked_hud.add_message_upgrade(entry["name"])
		else:
			var target_id: String = entry["target"]
			var prop_name: String = entry["prop"]
			if not active_upgrades.has(target_id):
				active_upgrades[target_id] = {}
			active_upgrades[target_id][prop_name] = true

			_apply_upgrades_to_all_players()
			_play_upgrade_sound()

			var slot_idx := get_slot_for_weapon_id(target_id)
			weapon_upgraded.emit(slot_idx, target_id, {"prop": prop_name, "name": entry["name"]})

			if linked_hud and is_instance_valid(linked_hud):
				if linked_hud.has_method("add_message_upgrade"):
					linked_hud.add_message_upgrade(entry["name"])
				if slot_idx > 0:
					_sync_slot_ammo_to_hud(slot_idx)


func _apply_upgrades_to_all_players() -> void:
	for p in linked_players:
		if is_instance_valid(p) and "weapons" in p:
			for w in p.weapons:
				apply_upgrades_to_weapon(w)


func apply_upgrades_to_weapon(weapon: WeaponBase) -> void:
	if not weapon:
		return
	var props: Dictionary = active_upgrades.get(weapon.weapon_id, {})
	if props.is_empty():
		return
	if weapon.has_method("apply_as2_upgrades"):
		weapon.apply_as2_upgrades(props)


func get_object_upgrades(obj_id: String) -> Dictionary:
	return active_upgrades.get(obj_id, {})


func _unlock_slot(slot_idx: int, cfg: Dictionary) -> void:
	unlocked_slots[slot_idx] = true
	var wep_id: String = cfg["id"]

	_play_upgrade_sound()

	for p in linked_players:
		if is_instance_valid(p) and p.has_method("equip_weapon"):
			var wep_instance = _create_weapon_instance(wep_id)
			if wep_instance:
				apply_upgrades_to_weapon(wep_instance)
				p.equip_weapon(wep_instance)

	weapon_unlocked.emit(slot_idx, wep_id)

	if linked_hud and is_instance_valid(linked_hud):
		if linked_hud.has_method("set_slot_unlocked"):
			linked_hud.set_slot_unlocked(slot_idx, true)
		_sync_slot_ammo_to_hud(slot_idx)


func _on_tier_milestone_reached(slot_idx: int, cfg: Dictionary) -> void:
	var wep_id: String = cfg["id"]
	var refill_amount: int = cfg.get("refill", 0)

	if refill_amount > 0:
		for p in linked_players:
			if is_instance_valid(p) and "weapons" in p:
				for w in p.weapons:
					if w.weapon_id == wep_id and w.has_method("add_ammo"):
						w.add_ammo(refill_amount)

		_play_upgrade_sound()
		weapon_upgraded.emit(slot_idx, wep_id, {"refill": refill_amount})
		_sync_slot_ammo_to_hud(slot_idx)


func _play_upgrade_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		if "SOUND_CLICK" in sm and sm.has_method("play_sound"):
			sm.play_sound(sm.SOUND_CLICK, 1.0)


func _create_weapon_instance(wep_id: String) -> WeaponBase:
	match wep_id:
		"pistol":
			return WeaponPistol.new()
		"shotgun":
			return WeaponShotgun.new()
		"uzi":
			return WeaponUZI.new()
		"grenade":
			return WeaponGrenade.new()
		"barrel":
			return WeaponBarrelDeployer.new()
		"mine":
			return WeaponMine.new()
		"rocket":
			return WeaponRocket.new()
		"railgun":
			return WeaponRailgun.new()
		"fake_wall":
			return WeaponFakeWall.new()
		_:
			return null


func is_slot_unlocked(slot_index: int) -> bool:
	return unlocked_slots.get(slot_index, false)


func get_slot_for_weapon_id(wep_id: String) -> int:
	for slot in SLOT_CONFIG.keys():
		if SLOT_CONFIG[slot]["id"] == wep_id:
			return slot
	return -1


func _sync_hud_all() -> void:
	if not linked_hud or not is_instance_valid(linked_hud):
		return

	if linked_hud.has_method("set_score"):
		linked_hud.set_score(score, current_multiplier)

	for slot in SLOT_CONFIG.keys():
		var unlocked: bool = unlocked_slots.get(slot, false)
		if linked_hud.has_method("set_slot_unlocked"):
			linked_hud.set_slot_unlocked(slot, unlocked)
		_sync_slot_ammo_to_hud(slot)


func _sync_slot_ammo_to_hud(slot_idx: int) -> void:
	if not linked_hud or not is_instance_valid(linked_hud):
		return

	var cfg = SLOT_CONFIG.get(slot_idx, null)
	if not cfg:
		return

	var wep_id = cfg["id"]
	var ammo_str: String = ""

	if not unlocked_slots.get(slot_idx, false):
		ammo_str = "-"
	elif wep_id == "pistol":
		ammo_str = "INF"
	else:
		var found_ammo: int = -1
		for p in linked_players:
			if is_instance_valid(p) and "weapons" in p:
				for w in p.weapons:
					if w.weapon_id == wep_id:
						found_ammo = w.ammo
						break
			if found_ammo != -1:
				break
		if found_ammo >= 0:
			ammo_str = str(found_ammo)
		else:
			ammo_str = "0"

	if linked_hud.has_method("set_slot_ammo"):
		linked_hud.set_slot_ammo(slot_idx, ammo_str)
