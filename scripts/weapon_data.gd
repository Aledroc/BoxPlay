class_name WeaponData
extends RefCounted

## Complete §24.3 weapon catalog (24 weapons across 4 categories) per DESIGN_HD1_VIETNAM.md.

const CAT_PRIMARY: String = "primary"
const CAT_SECONDARY: String = "secondary"
const CAT_GRENADE: String = "grenade"
const CAT_HEAVY: String = "heavy"
const ICON_DIR: String = "res://assets/weapons/icons"
const SPRITE_DIR: String = "res://assets/weapons/sprites"
const _LORE_SCRIPT = preload("res://scripts/lore_data.gd")

const ALIASES: Dictionary = {
	"pistol": "m1911",
	"m16_a1": "m16a1",
	"ak47_trophy": "ak47",
	"flamethrower": "flamethrower_m2a1",
	"m79_grenade": "m79_thumper",
	"m79": "m79_thumper",
	"m67": "m67_recoilless",
	"claymore_mine": "claymore",
	"m26_cluster": "m26"
}

const WEAPONS: Dictionary = {
	# --- PRIMARY (10) ---
	"m16a1": {
		"id": "m16a1",
		"name": "M16A1",
		"category": CAT_PRIMARY,
		"penetration": 1,
		"damage": 26.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 720.0,
		"mag_size": 25,
		"mag_count": 12,
		"reload_time": 1.5,
		"is_auto": true,
		"spread_deg": 2.5,
		"range_px": 420.0,
		"rank": 1,
		"special": "select_fire"
	},
	"m1_carbine": {
		"id": "m1_carbine",
		"name": "M1 Carbine",
		"category": CAT_PRIMARY,
		"penetration": 1,
		"damage": 36.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 420.0,
		"mag_size": 15,
		"mag_count": 14,
		"reload_time": 1.05,
		"is_auto": false,
		"spread_deg": 1.2,
		"range_px": 440.0,
		"rank": 2,
		"special": "fast_reload"
	},
	"ithaca_37": {
		"id": "ithaca_37",
		"name": "Ithaca 37",
		"category": CAT_PRIMARY,
		"penetration": 1,
		"damage": 20.0,
		"damage_type": "ballistic",
		"pellets": 8,
		"rpm": 70.0,
		"mag_size": 6,
		"mag_count": 11,
		"reload_time": 2.2,
		"is_auto": false,
		"spread_deg": 14.0,
		"range_px": 240.0,
		"rank": 6,
		"special": "shell_by_shell_reload"
	},
	"m14": {
		"id": "m14",
		"name": "M14",
		"category": CAT_PRIMARY,
		"penetration": 2,
		"damage": 52.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 240.0,
		"mag_size": 16,
		"mag_count": 9,
		"reload_time": 1.9,
		"is_auto": false,
		"spread_deg": 3.0,
		"range_px": 500.0,
		"rank": 4,
		"special": "armor_piercing_high_recoil"
	},
	"ak47": {
		"id": "ak47",
		"name": "АК-47 (трофейный)",
		"category": CAT_PRIMARY,
		"penetration": 1,
		"damage": 33.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 600.0,
		"mag_size": 30,
		"mag_count": 9,
		"reload_time": 1.75,
		"is_auto": true,
		"spread_deg": 4.8,
		"range_px": 400.0,
		"rank": 14,
		"special": "high_spread_high_damage"
	},
	"m3_grease_gun": {
		"id": "m3_grease_gun",
		"name": "M3 «Маслёнка»",
		"category": CAT_PRIMARY,
		"penetration": 0,
		"damage": 26.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 500.0,
		"mag_size": 32,
		"mag_count": 11,
		"reload_time": 1.4,
		"is_auto": true,
		"spread_deg": 1.5,
		"range_px": 300.0,
		"rank": 3,
		"special": "close_accuracy"
	},
	"tunnel_rat": {
		"id": "tunnel_rat",
		"name": "Обрез «Тоннельная крыса»",
		"category": CAT_PRIMARY,
		"penetration": 0,
		"damage": 26.0,
		"damage_type": "ballistic",
		"pellets": 10,
		"rpm": 120.0,
		"mag_size": 2,
		"mag_count": 18,
		"reload_time": 1.25,
		"is_auto": false,
		"spread_deg": 20.0,
		"range_px": 180.0,
		"rank": 9,
		"special": "double_barrel_knockback"
	},
	"xm177": {
		"id": "xm177",
		"name": "XM177 «CAR-15»",
		"category": CAT_PRIMARY,
		"penetration": 1,
		"damage": 24.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 780.0,
		"mag_size": 30,
		"mag_count": 11,
		"reload_time": 1.6,
		"is_auto": true,
		"spread_deg": 3.2,
		"range_px": 380.0,
		"move_speed_mult": 1.0,
		"rank": 10,
		"special": "no_run_penalty"
	},
	"m21": {
		"id": "m21",
		"name": "M21 снайперская",
		"category": CAT_PRIMARY,
		"penetration": 3,
		"damage": 165.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 65.0,
		"mag_size": 10,
		"mag_count": 8,
		"reload_time": 2.4,
		"is_auto": false,
		"spread_deg": 0.3,
		"range_px": 720.0,
		"pierce_count": 3,
		"rank": 12,
		"special": "pierce_3_laser_sight"
	},
	"crossbow": {
		"id": "crossbow",
		"name": "Китайский арбалет (трофей)",
		"category": CAT_PRIMARY,
		"penetration": 1,
		"damage": 125.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 55.0,
		"mag_size": 1,
		"mag_count": 45,
		"reload_time": 0.85,
		"is_auto": false,
		"spread_deg": 0.8,
		"range_px": 420.0,
		"status": "poison",
		"silent": true,
		"rank": 18,
		"special": "silent_poison"
	},

	# --- SECONDARY (4) ---
	"m1911": {
		"id": "m1911",
		"name": "M1911",
		"category": CAT_SECONDARY,
		"penetration": 0,
		"damage": 28.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 320.0,
		"mag_size": 8,
		"mag_count": -1,
		"reload_time": 1.1,
		"is_auto": false,
		"spread_deg": 2.0,
		"range_px": 300.0,
		"rank": 1,
		"special": "starter_infinite"
	},
	"sw_model_10": {
		"id": "sw_model_10",
		"name": "S&W Model 10 «Тоннельный»",
		"category": CAT_SECONDARY,
		"penetration": 1,
		"damage": 46.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 140.0,
		"mag_size": 6,
		"mag_count": -1,
		"reload_time": 1.5,
		"is_auto": false,
		"spread_deg": 1.5,
		"range_px": 320.0,
		"rank": 5,
		"special": "flashlight_cone"
	},
	"blooper_m79": {
		"id": "blooper_m79",
		"name": "Обрез M79 «Блупер»",
		"category": CAT_SECONDARY,
		"penetration": 2,
		"damage": 130.0,
		"damage_type": "explosive",
		"pellets": 1,
		"rpm": 45.0,
		"mag_size": 1,
		"mag_count": 15,
		"reload_time": 1.8,
		"is_auto": false,
		"spread_deg": 3.0,
		"range_px": 320.0,
		"blast_radius": 95.0,
		"rank": 15,
		"special": "friendly_fire_blast"
	},
	"flare_gun": {
		"id": "flare_gun",
		"name": "Ракетница",
		"category": CAT_SECONDARY,
		"penetration": 0,
		"damage": 25.0,
		"damage_type": "fire",
		"ignores_armor": true,
		"pellets": 1,
		"rpm": 40.0,
		"mag_size": 1,
		"mag_count": 9,
		"reload_time": 1.6,
		"is_auto": false,
		"spread_deg": 2.0,
		"range_px": 420.0,
		"status": "burn",
		"rank": 22,
		"special": "illuminates_and_ignites"
	},

	# --- GRENADES / GAME CONSUMABLES ---
	"signal_decoy":{
		"id":"signal_decoy","name":"Шумовая граната «Эхо»","category":CAT_GRENADE,
		"damage":0.0,"damage_type":"utility","penetration":0,"mag_size":3,"mag_count":1,
		"rank":3,"special":"signal_decoy","range_px":280.0,"rpm":60.0,"reload_time":0.0
	},
	"m26": {
		"id": "m26",
		"name": "M26 «Лимон»",
		"category": CAT_GRENADE,
		"penetration": 2,
		"damage": 160.0,
		"damage_type": "explosive",
		"pellets": 1,
		"rpm": 60.0,
		"mag_size": 4,
		"mag_count": 1,
		"reload_time": 0.5,
		"is_auto": false,
		"spread_deg": 0.0,
		"range_px": 280.0,
		"blast_radius": 110.0,
		"rank": 1,
		"special": "frag_r110"
	},
	"m18_smoke": {
		"id": "m18_smoke",
		"name": "M18 дымовая",
		"category": CAT_GRENADE,
		"penetration": 0,
		"damage": 0.0,
		"damage_type": "chemical",
		"pellets": 1,
		"rpm": 60.0,
		"mag_size": 4,
		"mag_count": 1,
		"reload_time": 0.5,
		"is_auto": false,
		"spread_deg": 0.0,
		"range_px": 280.0,
		"blast_radius": 140.0,
		"rank": 7,
		"special": "smoke_12s"
	},
	"m34_wp": {
		"id": "m34_wp",
		"name": "Белый фосфор M34",
		"category": CAT_GRENADE,
		"penetration": 0,
		"damage": 45.0,
		"damage_type": "fire",
		"ignores_armor": true,
		"pellets": 1,
		"rpm": 60.0,
		"mag_size": 4,
		"mag_count": 1,
		"reload_time": 0.5,
		"is_auto": false,
		"spread_deg": 0.0,
		"range_px": 280.0,
		"blast_radius": 120.0,
		"status": "burn",
		"rank": 17,
		"special": "burn_zone_8s"
	},
	"claymore": {
		"id": "claymore",
		"name": "Мина Клеймор M18A1",
		"category": CAT_GRENADE,
		"penetration": 2,
		"damage": 180.0,
		"damage_type": "explosive",
		"pellets": 1,
		"rpm": 60.0,
		"mag_size": 4,
		"mag_count": 1,
		"reload_time": 0.5,
		"is_auto": false,
		"spread_deg": 0.0,
		"range_px": 64.0,
		"blast_radius": 130.0,
		"rank": 13,
		"special": "directional_shrapnel_cone"
	},
	"dynamite": {
		"id": "dynamite",
		"name": "Динамит",
		"category": CAT_GRENADE,
		"penetration": 3,
		"damage": 300.0,
		"damage_type": "explosive",
		"pellets": 1,
		"rpm": 45.0,
		"mag_size": 4,
		"mag_count": 1,
		"reload_time": 0.5,
		"is_auto": false,
		"spread_deg": 0.0,
		"range_px": 180.0,
		"blast_radius": 150.0,
		"rank": 19,
		"special": "fuse_3s_destroys_nests"
	},

	# --- HEAVY (5) ---
	"m60": {
		"id": "m60",
		"name": "M60 «Свинья»",
		"category": CAT_HEAVY,
		"penetration": 2,
		"damage": 50.0,
		"damage_type": "ballistic",
		"pellets": 1,
		"rpm": 540.0,
		"mag_size": 120,
		"mag_count": 5,
		"reload_time": 3.6,
		"is_auto": true,
		"spread_deg": 3.5,
		"range_px": 460.0,
		"move_speed_mult": 0.85,
		"rank": 8,
		"special": "belt_120_reload_3_6s"
	},
	"flamethrower_m2a1": {
		"id": "flamethrower_m2a1",
		"name": "Огнемёт M2A1",
		"category": CAT_HEAVY,
		"penetration": 0,
		"damage": 24.0,
		"damage_type": "fire",
		"ignores_armor": true,
		"pellets": 1,
		"rpm": 600.0,
		"mag_size": 100,
		"mag_count": 3,
		"reload_time": 3.0,
		"is_auto": true,
		"spread_deg": 10.0,
		"range_px": 240.0,
		"status": "burn",
		"move_speed_mult": 0.85,
		"rank": 11,
		"special": "ignites_tank_explodes_on_death"
	},
	"m79_thumper": {
		"id": "m79_thumper",
		"name": "M79 «Тампер»",
		"category": CAT_HEAVY,
		"penetration": 3,
		"damage": 210.0,
		"damage_type": "explosive",
		"pellets": 1,
		"rpm": 40.0,
		"mag_size": 1,
		"mag_count": 18,
		"reload_time": 2.0,
		"is_auto": false,
		"spread_deg": 2.0,
		"range_px": 440.0,
		"blast_radius": 135.0,
		"move_speed_mult": 0.9,
		"rank": 16,
		"special": "lobbed_grenade"
	},
	"m67_recoilless": {
		"id": "m67_recoilless",
		"name": "Безоткатка M67",
		"category": CAT_HEAVY,
		"penetration": 4,
		"damage": 550.0,
		"damage_type": "explosive",
		"pellets": 1,
		"rpm": 20.0,
		"mag_size": 1,
		"mag_count": 9,
		"reload_time": 3.2,
		"is_auto": false,
		"spread_deg": 1.0,
		"range_px": 560.0,
		"blast_radius": 110.0,
		"move_speed_mult": 0.8,
		"rank": 25,
		"special": "backblast_friendly_fire"
	},
	"m72_law": {
		"id": "m72_law",
		"name": "M72 LAW",
		"category": CAT_HEAVY,
		"penetration": 4,
		"damage": 600.0,
		"damage_type": "explosive",
		"pellets": 1,
		"rpm": 25.0,
		"mag_size": 1,
		"mag_count": 5,
		"reload_time": 1.5,
		"is_auto": false,
		"spread_deg": 1.0,
		"range_px": 520.0,
		"blast_radius": 120.0,
		"move_speed_mult": 0.9,
		"rank": 24,
		"special": "disposable_5_shots"
	}
}


static func resolve_id(id: String) -> String:
	var key: String = id.strip_edges().to_lower()
	if ALIASES.has(key):
		return String(ALIASES[key])
	return key


static func has_weapon(id: String) -> bool:
	return WEAPONS.has(resolve_id(id))


static func get_icon_path(id: String) -> String:
	var resolved: String = resolve_id(id)
	if not WEAPONS.has(resolved):
		return ""
	return "%s/%s.png" % [ICON_DIR, resolved]


static func get_sprite_path(id: String) -> String:
	var resolved: String = resolve_id(id)
	if not WEAPONS.has(resolved):
		return ""
	return "%s/%s.png" % [SPRITE_DIR, resolved]


static func get_lore(weapon_id: String) -> String:
	return String(_LORE_SCRIPT.get_weapon_lore(resolve_id(weapon_id)))


static func get_weapon(id: String) -> Dictionary:
	var resolved: String = resolve_id(id)
	if not WEAPONS.has(resolved):
		return {}
	var data: Dictionary = (WEAPONS[resolved] as Dictionary).duplicate()
	data["icon_path"] = get_icon_path(resolved)
	data["sprite_path"] = get_sprite_path(resolved)
	return data


static func get_all_ids() -> Array[String]:
	var ids: Array[String] = []
	for key_var in WEAPONS.keys():
		ids.append(String(key_var))
	return ids


static func get_ids_by_category(category: String) -> Array[String]:
	var ids: Array[String] = []
	for key_var in WEAPONS.keys():
		var entry: Dictionary = WEAPONS[key_var] as Dictionary
		if String(entry.get("category", "")) == category:
			ids.append(String(key_var))
	return ids


# User-visible categories of the existing abstract game armor scale.
static func game_penetration_label(value:int)->String:
	if value>=3:return "ТЯЖЁЛОЕ"
	if value==2:return "СРЕДНЕЕ"
	return "ЛЁГКОЕ"


static func get_cooldown_from_rpm(rpm: float) -> float:
	if rpm <= 0.0:
		return 0.5
	return maxf(0.05, 60.0 / rpm)


static func get_total_ammo(entry: Dictionary) -> int:
	var m_count: int = int(entry.get("mag_count", -1))
	if m_count < 0:
		return WeaponBase.INFINITE_AMMO
	var m_size: int = maxi(1, int(entry.get("mag_size", 1)))
	return m_size * maxi(1, m_count)


# Finite hand-slot inventory per operation, separate from arcade inventory.
static func operation_grenade_capacity(id:String)->int:
	return int({"grenade":4,"m26":4,"m18_smoke":4,"m34_wp":3,"claymore":2,"dynamite":2,"signal_decoy":3}.get(id,4))

static func prepare_operation_grenade(item:WeaponBase)->void:
	var cap:=operation_grenade_capacity(item.weapon_id)
	item.mag_size=0;item.mag_count=0;item.mag_ammo=0;item.magazines_left=0
	item.max_ammo=cap;item.ammo=cap;item.is_reloading=false;item.reload_timer=0.
	item._base_captured=false;item._capture_base_stats()

static func create_weapon_instance(id: String) -> WeaponBase:
	if resolve_id(id)=="signal_decoy":return load("res://weapons/signal_decoy_item.gd").new()
	var data: Dictionary = get_weapon(id)
	if data.is_empty():
		return null
	var weapon:WeaponBase=load("res://weapons/weapon_flamethrower.gd").new() if str(data.get("id",""))=="flamethrower_m2a1" else WeaponBase.new()
	weapon.apply_weapon_data(data)
	match String(data.get("id","")):
		"m26","m18_smoke","m34_wp","dynamite","blooper_m79","m79_thumper":weapon.set_game_action_scene("res://weapons/grenade_projectile.tscn")
		"m67_recoilless","m72_law":weapon.set_game_action_scene("res://weapons/rocket_projectile.tscn")
		"flamethrower_m2a1","flare_gun":weapon.set_game_action_scene("res://weapons/fireball_projectile.tscn")
		"claymore":weapon.set_game_action_scene("res://objects/mine.tscn")
	return weapon
