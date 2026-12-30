class_name MissionGenerator
extends RefCounted

## Builds a whole Helldivers-1-style operation from one seed: ONE continuous
## Vietnam painting (4096 x 4096) stretched over the whole 4800 x 4800 px
## operation area, with objectives scattered over it in any order, a landing
## zone and an extraction pad.
##
## The terrain layer is read straight off the painting: the analyser turns the
## picture into a 24 x 24 grid of water / jungle / rock, so the river, the
## jungle and the boulders the player bumps into are exactly the ones he can
## see. Routes are carved from the landing zone to every station and to the
## extraction so the sector always stays walkable. Everything is deterministic
## from `seed_value`, so two runs of the same seed always match.

# ------------------------------------------------------- 6x6 modular chunk grid

const MissionMapsScript = preload("res://world/missions/mission_maps.gd")
const RiverGenerator = preload("res://world/missions/river_generator.gd")
const PondGenerator = preload("res://world/missions/pond_generator.gd")

const GRID_COLS: int = 6
const GRID_ROWS: int = 6
const CHUNK_SIZE: float = 800.0
const MAP_WIDTH: float = float(GRID_COLS) * CHUNK_SIZE   # 4800.0
const MAP_HEIGHT: float = float(GRID_ROWS) * CHUNK_SIZE  # 4800.0
const MAP_MARGIN: float = 360.0
const MIN_OBJ_DIST: float = 900.0
const MIN_PAD_DIST: float = 900.0
const MIN_LANDING_EXTRACT_DIST: float = 2100.0
const MIN_SIDE_OBJECTIVES: int = 2
const MAX_SIDE_OBJECTIVES: int = 4

const SIDE_OBJECTIVE_TYPES: Array[Dictionary] = [
	{
		"id": "side_cache",
		"title": "ТАЙНИК СНАБЖЕНИЯ",
		"desc": "Откройте схрон [E], дождитесь открытия и заберите два пакета [E] в любом порядке.",
		"kind": "cache",
		"bonus_xp": 120,
	},
	{
		"id": "side_jammer",
		"title": "РАДИОАРХИВ",
		"desc": "Прочитайте журнал [E], принесите три найденные записи в архив в любом порядке и подтвердите сверку.",
		"kind": "jammer",
		"bonus_xp": 180,
	},
	{
		"id": "side_mia",
		"title": "ПОИСК ПРОПАВШИХ (MIA)",
		"desc": "Изучите след пропавшего патруля, найдите выжившего и сопроводите его к знаку.",
		"kind": "mia",
		"bonus_xp": 150,
	},
	{
		"id": "side_sam",
		"title": "ПОЛЕВОЙ ЖУРНАЛ",
		"desc": "Осмотрите погодный пост [E], подберите журнал [E] и передайте его в архив [E].",
		"kind": "sam",
		"bonus_xp": 200,
	},
	{
		"id": "side_infected_camp",
		"title": "ЗАРАЖЁННЫЙ ПРИВАЛ",
		"desc": "Очистите оставленный привал от трёх вымышленных очагов заражения.",
		"kind": "infested_camp",
		"bonus_xp": 150,
	},
	{
		"id": "side_medical_camp",
		"title": "ЗАБРОШЕННЫЙ ЛАЗАРЕТ",
		"desc": "Осмотрите две койки [E], заберите найденные записи и восстановите список эвакуированных.",
		"kind": "medical_camp",
		"bonus_xp": 160,
	},
	{
		"id": "side_waypost",
		"title": "ПУТЕВОЙ ПОСТ",
		"desc": "Сверьте карту, запустите запись у радиостола и продолжайте маршрут.",
		"kind": "waypost",
		"bonus_xp": 170,
	},
]

const NORTHERN_POSTAL_OBJECTIVE:Dictionary={
	"id":"side_postal", "title":"ПОЛЕВАЯ ПОЧТА С-7",
	"desc":"Откройте реестр [E], доставьте два почтовых мешка в соответствующие приёмные ящики и опечатайте ведомость [E].",
	"kind":"postal", "bonus_xp":180
}

const DELTA_DRYING_OBJECTIVE:Dictionary={
	"id":"side_delta_drying", "title":"СУШИЛЬНЫЙ ДВОР Р-3",
	"desc":"Разложите полевые образцы на двух сушильных поддонах, переверните их после сигнала и сдайте готовый журнал. Поддоны работают независимо, без терминалов.",
	"kind":"delta_drying", "bonus_xp":180
}

## Kept for backward compatibility with older scenes/assets.
const ART_WIDTH: float = 7104.0
const ART_HEIGHT: float = 2368.0
const BAND_TOP: float = 710.0
const BAND_HEIGHT: float = 948.0
const ROOM_HEIGHT: float = MAP_HEIGHT
const STRIP_SCALE: float = 0.58
const STRIP_LENGTH: float = MAP_WIDTH
const LANDING_WIDTH: float = 520.0
const EXTRACTION_WIDTH: float = 520.0
const STATION_MARGIN: float = MAP_MARGIN

const MIN_STATIONS: int = 1
const MAX_STATIONS: int = 3
const BIOMES: Array[String] = ["jungle", "desert", "swamp"]

## The callsigns of the stations, the player never sees the name of the task.
## Terrain tiles used for the pads, the station ground and the plain filler.
const PAD_TILE := "tile_12_pad_clearing"
const CLEARING_TILE := "tile_11_clearing"
const STATION_TILES: Array[String] = [
	"tile_11_clearing", "tile_13_ruins", "tile_16_rice_paddy", "tile_17_camp_tents"
]

## The callsigns of the stations, the player never sees the name of the task.
const CALLSIGN_WORDS: Array[String] = [
	"АЛЬФА", "БРАВО", "ГАММА", "ДЕЛЬТА", "ЭКО", "ЗЕТА", "ИКС", "КРАМБ",
	"ЛИМБ", "МИДО", "НОРД", "ОМЕГА", "ПИ", "КВ", "РОМБ", "СИГМА"
]


## Lightweight lobby metadata from the same deterministic station prefix as
## the full operation. No terrain, rivers, ponds, scenery or routes are built.
static func generate_summary(seed_value: int, difficulty_index: int, station_count: int = -1) -> Dictionary:
	return _generate(seed_value, difficulty_index, station_count, true)


## Builds the plan of a run.
## `station_count` of -1 means roll the difficulty budget (1..3 stations).
static func generate(seed_value: int, difficulty_index: int, station_count: int = -1) -> Dictionary:
	return _generate(seed_value, difficulty_index, station_count, false)


static func _generate(seed_value: int, difficulty_index: int, station_count: int, summary_only: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var faction:=FactionRegistry.from_seed(seed_value)
	var soviet:=faction==SovietFaction.SOVIET
	var vietnam:=faction==VietnamFaction.ID

	var diff := MissionTypes.difficulty_by_index(difficulty_index)
	var count := station_count
	if count <= 0:
		var obj_min := int(diff.get("objectives_min", MIN_STATIONS))
		var obj_max := int(diff.get("objectives_max", MAX_STATIONS))
		count = rng.randi_range(obj_min, obj_max)
	var is_night: bool = rng.randf() < float(diff.get("night_chance", 0.0))
	# Keep the lobby's existing deterministic display name, independent of
	# geometry RNG. The full generator keeps every original random draw.
	var name_rng := RandomNumberGenerator.new()
	name_rng.seed = seed_value
	name_rng.state = rng.state
	var operation_title := MissionTypes.operation_name(name_rng)
	if soviet:operation_title="С-7 / "+["Рубеж","Перевал","Пограничье","Дозор","Почтовый тракт"][posmod(seed_value>>2,5)]
	if vietnam:operation_title="Р-3 / "+["Переправа","Бамбуковая роща","Дождь","Тропы","Омут"][posmod(seed_value>>2,5)]

	# 0. Pick one of the 4 cohesive full-sector Vietnam jungle map paintings.
	var map_defs: Array[Dictionary] = MissionMapsScript.DEFINITIONS
	var map_def: Dictionary = map_defs[rng.randi_range(0, map_defs.size() - 1)]
	var sector_id := str(map_def.get("id", "vietnam_sector_01_mekong"))
	var sector_tex := str(map_def.get("tex", ""))
	var biome: String = MapNoise.NAMES[MapNoise.dominant_for(seed_value)]

	# 1. Shuffle the map's open grassy clearings for landing, extraction and stations.
	var clearing_pool: Array[Vector2] = []
	for cp in map_def.get("clearings", []):
		if cp is Vector2:
			clearing_pool.append(Vector2(cp.x * MAP_WIDTH, cp.y * MAP_HEIGHT))
	for ci in range(clearing_pool.size() - 1, 0, -1):
		var cj := rng.randi_range(0, ci)
		var tmp := clearing_pool[ci]
		clearing_pool[ci] = clearing_pool[cj]
		clearing_pool[cj] = tmp

	var landing_pos := clearing_pool[0] if not clearing_pool.is_empty() else Vector2(MAP_MARGIN, MAP_MARGIN)
	var extract_pos := landing_pos
	var extract_idx := 1
	var best_dist := -1.0
	for ei in range(1, clearing_pool.size()):
		var d := clearing_pool[ei].distance_to(landing_pos)
		if d >= MIN_LANDING_EXTRACT_DIST and d > best_dist:
			best_dist = d
			extract_idx = ei
			extract_pos = clearing_pool[ei]
	if best_dist < 0.0 and clearing_pool.size() > 1:
		for ei in range(1, clearing_pool.size()):
			var d := clearing_pool[ei].distance_to(landing_pos)
			if d > best_dist:
				best_dist = d
				extract_idx = ei
				extract_pos = clearing_pool[ei]

	var landing_cell := Vector2i(int(landing_pos.x / CHUNK_SIZE), int(landing_pos.y / CHUNK_SIZE))
	var extract_cell := Vector2i(int(extract_pos.x / CHUNK_SIZE), int(extract_pos.y / CHUNK_SIZE))

	# 2. Shuffle objective pool so tasks rarely repeat inside one run.
	var pool: Array[Dictionary] = []
	pool.append_array(FactionRegistry.operation_pool(faction))
	if (soviet and difficulty_index<4) or (vietnam and difficulty_index<5):pool=pool.filter(func(item):return str(item.mode)!="boss")
	_shuffle(pool, rng)
	# Both variants use the same gun. Keep only the first one drawn.
	var has_gun := false
	for entry in pool.duplicate():
		if entry.mode in ["deliver", "artillery_battery"]:
			if has_gun:
				pool.erase(entry)
			has_gun = true

	# 3. Sample well-spaced objective points via Bridson Poisson-disk sampling (>= 900px).
	var seed_points: Array[Vector2] = [landing_pos, extract_pos]
	var candidates: Array[Vector2] = _sample_poisson_points(rng, seed_points, MIN_OBJ_DIST, MAP_MARGIN)
	# Preserve the legacy optional range for explicitly sized custom/test operations.
	# Normal sorties have fewer required objectives and more independent diversions.
	var side_min := MIN_SIDE_OBJECTIVES
	var side_max := MAX_SIDE_OBJECTIVES
	if station_count <= 0:
		var level := int(diff.get("level",1))
		if level <= 2:
			side_min = 3; side_max = 4
		elif level <= 5:
			side_min = 4; side_max = 5
		elif level <= 8:
			side_min = 5; side_max = 7
		else:
			side_min = 6; side_max = 8
	var side_count := rng.randi_range(side_min, side_max)
	if candidates.size() < count + side_count:
		var fallback_seeds: Array[Vector2] = []
		fallback_seeds.append_array(seed_points)
		fallback_seeds.append_array(candidates)
		var extra: Array[Vector2] = _sample_poisson_points(rng, fallback_seeds, MIN_OBJ_DIST * 0.78, MAP_MARGIN)
		candidates.append_array(extra)

	var stations: Array[Dictionary] = []
	for i in count:
		var objective: Dictionary = pool[i % pool.size()]
		var station_rng := RandomNumberGenerator.new()
		station_rng.seed = rng.randi()

		var pos: Vector2
		if i < candidates.size():
			pos = candidates[i]
		else:
			pos = Vector2(
				rng.randf_range(MAP_MARGIN, MAP_WIDTH - MAP_MARGIN),
				rng.randf_range(MAP_MARGIN, MAP_HEIGHT - MAP_MARGIN)
			)
		pos.x = clampf(pos.x, MAP_MARGIN, MAP_WIDTH - MAP_MARGIN)
		pos.y = clampf(pos.y, MAP_MARGIN, MAP_HEIGHT - MAP_MARGIN)
		var cell := Vector2i(int(pos.x / CHUNK_SIZE), int(pos.y / CHUNK_SIZE))

		var base_count := int(objective.get("count", 1))
		var params := _roll_params(objective, diff, station_rng, i, count)

		stations.append({
			"index": i,
			"x": pos.x,
			"y": pos.y,
			"pos": pos,
			"cell": cell,
			"codename": _codename(rng),
			"objective": objective,
			"params": params,
			"modifiers": _roll_modifiers(diff, station_rng, i, count, soviet, vietnam),
			"enemy_mult": float(diff.get("enemy_mult", 1.0)),
			"damage_mult": float(diff.get("damage_mult", 1.0)),
			"base_count": base_count
		})

	# All seven existing optional types can appear on any normal difficulty.
	# Mix field jobs with developed sites, without forcing a fixed trio.
	var available:=mini(side_count,maxi(0,candidates.size()-count))
	var side_pool: Array[Dictionary] = []
	side_pool.append_array(SIDE_OBJECTIVE_TYPES if station_count<=0 else SIDE_OBJECTIVE_TYPES.slice(0,4))
	if soviet or vietnam:
		side_pool=side_pool.filter(func(item):return str(item.id)!="side_infected_camp")
		if soviet and station_count<=0:side_pool.append(NORTHERN_POSTAL_OBJECTIVE)
		if vietnam and station_count<=0:side_pool.append(DELTA_DRYING_OBJECTIVE)
	_shuffle(side_pool, rng)
	if station_count<=0:
		_balance_optional_mix(side_pool,available)
	var side_types:Array[String]=[]
	for i in available:side_types.append(str(side_pool[i%side_pool.size()].id))

	# Metadata must use the exact same actual station roll, including any
	# RNG consumed by its parameters. Return before expensive terrain work.
	if summary_only:
		var metadata_stations: Array[Dictionary] = []
		for st in stations:
			var objective:Dictionary=st.get("objective",{})
			metadata_stations.append({"modifiers": st.get("modifiers", []),"codename":str(st.get("codename","")),"pos":st.pos,
				"objective":{"id":str(objective.get("id","")),"title":str(objective.get("title","")),"mode":str(objective.get("mode",""))}})
		return {"seed": seed_value, "difficulty": difficulty_index, "name": operation_title,"faction":faction,"region":FactionRegistry.region_name(faction),
			"biome": biome, "station_count": count, "is_night": is_night, "stations": metadata_stations,
			"sector_id":sector_id,"side_objective_count":available,"side_types":side_types,"landing_pos":landing_pos,"extract_pos":extract_pos,"map_width":MAP_WIDTH,"map_height":MAP_HEIGHT}

	# 3b. Independent side objectives placed on the remaining Poisson points.
	var side_objectives: Array[Dictionary] = []
	for si in side_count:
		var cand_idx := count + si
		if cand_idx >= candidates.size():
			break
		var s_def: Dictionary = side_pool[si % side_pool.size()]
		var s_pos: Vector2 = candidates[cand_idx]
		s_pos.x = clampf(s_pos.x, MAP_MARGIN, MAP_WIDTH - MAP_MARGIN)
		s_pos.y = clampf(s_pos.y, MAP_MARGIN, MAP_HEIGHT - MAP_MARGIN)
		var s_cell := Vector2i(int(s_pos.x / CHUNK_SIZE), int(s_pos.y / CHUNK_SIZE))
		side_objectives.append({
			"index": si,
			"x": s_pos.x,
			"y": s_pos.y,
			"pos": s_pos,
			"cell": s_cell,
			"codename": _codename(rng),
			"optional": true,
			"id": str(s_def.get("id", "side_cache")),
			"title": str(s_def.get("title", "ПОБОЧНАЯ ЦЕЛЬ")) + (" · %02d" % (si + 1) if side_count > side_pool.size() else ""),
			"desc": str(s_def.get("desc", "")),
			"kind": str(s_def.get("kind", "cache")),
			"bonus_xp": int(s_def.get("bonus_xp", 100)),
			"completed": false,
		})

	# 4. Balanced Helldivers-1 procedural Vietnam map using the brand-new
	#    Boxhead comic-ink lobby-style jungle assets + organic dirt trails.
	var clearing_centers: Array[Vector2] = [landing_pos, extract_pos]
	for st in stations:
		clearing_centers.append(st["pos"])
	for so in side_objectives:
		clearing_centers.append(so["pos"])

	# Noise height/moisture/splat masks + deterministic A* rivers + procedural ponds
	var noise_data := MapNoise.generate(seed_value, 256)
	var rivers := RiverGenerator.generate(seed_value, noise_data, clearing_centers, MAP_WIDTH)
	RiverGenerator.paint_rivers_to_splat(rivers, noise_data["splat"], MAP_WIDTH)
	var ponds := PondGenerator.generate(seed_value, noise_data, clearing_centers, rivers, MAP_WIDTH)
	PondGenerator.paint_ponds_to_splat(ponds, noise_data["splat"], MAP_WIDTH)

	# Smooth Line2D trails connecting landing -> stations -> extraction (also painted into splat G)
	var dirt_patches: Array[Dictionary] = []
	var trails: Array[PackedVector2Array] = []
	var trail_nodes: Array[Vector2] = [landing_pos]
	for st in stations:
		trail_nodes.append(st["pos"])
	trail_nodes.append(extract_pos)
	for ti in range(trail_nodes.size() - 1):
		var a: Vector2 = trail_nodes[ti]
		var b: Vector2 = trail_nodes[ti + 1]
		var dist := a.distance_to(b)
		var steps := maxi(4, int(dist / 160.0))
		var perp := (b - a).normalized().rotated(PI * 0.5)
		var line_pts := PackedVector2Array()
		for si in range(steps + 1):
			var t := float(si) / float(steps)
			var wobble := sin(t * PI * 2.5 + float(ti) * 1.7) * rng.randf_range(14.0, 34.0) if (si > 0 and si < steps) else 0.0
			var pt := a.lerp(b, t) + perp * wobble
			line_pts.append(pt)
		trails.append(line_pts)
	RiverGenerator.bend_shallow_approaches(rivers,trails)
	RiverGenerator.align_trail_bridges(rivers,trails)
	RiverGenerator.connect_bridge_landings(rivers,trails)
	_paint_trails_to_splat(trails, noise_data["splat"], MAP_WIDTH)

	var chunk_grid: Array[Dictionary] = []
	for gy in range(GRID_ROWS):
		for gx in range(GRID_COLS):
			var cell := Vector2i(gx, gy)
			chunk_grid.append({
				"gx": gx,
				"gy": gy,
				"center": _cell_center(cell),
				"tex": "",
				"rot_steps": 0
			})

	var chunk_colliders: Array[Dictionary] = []
	var props: Array[Dictionary] = []
	var water_bodies: Array[Dictionary] = []
	var trenches: Array[Dictionary] = []
	var obstacles: Array[Dictionary] = []
	var jungle_clusters: Array[Dictionary] = []
	var log_obstacles: Array[Dictionary] = []
	var placed_props: Array[Dictionary] = []

	var base_dir := "res://assets/missions/vn_lobby_style/"

	# Procedural ponds/swamps from MapNoise moisture/height masks (replaces lobby_prop_pond.png)
	for pond in ponds:
		var p_pos: Vector2 = pond.get("pos", Vector2.ZERO)
		var col_r: float = float(pond.get("radius", 120.0)) * 0.92
		var is_deep: bool = bool(pond.get("is_deep", true))
		var wb := {
			"type": "circle",
			"kind": "water" if is_deep else "swamp",
			"pos": p_pos,
			"radius": col_r,
			"passable": not is_deep,
			"pts": pond.get("pts", PackedVector2Array()),
		}
		water_bodies.append(wb)
		chunk_colliders.append(wb)

	# Jungle groves (16-22 groves of 3-5 palms & bushes at crisp 1:1 scale)
	var grove_count := rng.randi_range(16, 22)
	for _gi in range(grove_count):
		var g_center := Vector2(rng.randf_range(260.0, MAP_WIDTH - 260.0), rng.randf_range(260.0, MAP_HEIGHT - 260.0))
		if not _is_far_from(g_center, clearing_centers, 350.0):
			continue
		if not _is_far_from_cols(g_center, water_bodies, 140.0):
			continue
		var tree_n := rng.randi_range(3, 5)
		for _ti in range(tree_n):
			var p_pos := g_center + Vector2(rng.randf_range(-135.0, 135.0), rng.randf_range(-135.0, 135.0))
			if not _is_far_from(p_pos, clearing_centers, 290.0):
				continue
			if not _is_far_from_cols(p_pos, water_bodies, 70.0):
				continue
			if RiverGenerator.is_in_river_corridor(rivers, p_pos, 70.0):
				continue
			var is_palm := rng.randf() < 0.72
			var sc := rng.randf_range(0.58, 0.78) if is_palm else rng.randf_range(0.48, 0.66)
			var palm_idx := rng.randi_range(1, 3)
			var palm_tex := "res://assets/missions/foliage/approved_palm.png"
			var bush_variant:=rng.randf()<.5
			var bush_tex := "res://assets/missions/foliage/approved_bush.png"
			var target_w := (float([126, 142, 138][palm_idx - 1]) if is_palm else 96.0) * sc
			var footprint_r := target_w * 0.52
			if _overlaps_placed_props(p_pos, footprint_r, placed_props, 14.0):
				continue
			props.append({
				"kind": "palm" if is_palm else "bush",
				"tex": palm_tex if is_palm else bush_tex,
				"target_w": target_w,
				"flip_h": palm_idx==2 if is_palm else bush_variant,
				"pos": p_pos,
				"scale": sc,
				# Upright isometric bushes may lean slightly, but never flip upside-down.
				# Same RNG draw count preserves all placement and mission seeds.
				"rot": 0.0 if is_palm else rng.randf_range(-0.15, 0.15),
				"solid": true,
				"shadow": true,
				"z_index": -1 if is_palm else 0
			})
			var col_r := rng.randf_range(26.0, 36.0) if is_palm else rng.randf_range(20.0, 28.0)
			var jcol := {
				"type": "circle",
				"kind": "jungle",
				"pos": p_pos,
				"radius": col_r,
				"pts": _gen_blob_pts(rng, col_r, col_r, 16)
			}
			jungle_clusters.append(jcol)
			obstacles.append(jcol)
			chunk_colliders.append(jcol)
			placed_props.append({"pos": p_pos, "radius": footprint_r})

	# Fallen logs (8-12)
	var log_count := rng.randi_range(8, 12)
	for _li in range(log_count):
		for _try in range(25):
			var l_pos := Vector2(rng.randf_range(280.0, MAP_WIDTH - 280.0), rng.randf_range(280.0, MAP_HEIGHT - 280.0))
			if not _is_far_from(l_pos, clearing_centers, 310.0):
				continue
			if not _is_far_from_cols(l_pos, water_bodies, 130.0) or RiverGenerator.is_in_river_corridor(rivers,l_pos,105.0):
				continue
			var lrot := rng.randf_range(-.20,.20)
			var sc := rng.randf_range(0.64, 0.84)
			var lsz := Vector2(148.0 * sc, 38.0 * sc)
			var footprint_r := lsz.x * 0.52
			if _overlaps_placed_props(l_pos, footprint_r, placed_props, 14.0):
				continue
			props.append({
				"kind": "log",
				"tex": "res://assets/missions/foliage/approved_log.png",
				"target_w": 165.0 * sc,
				"pos": l_pos,
				"scale": sc,
				"rot": lrot,
				"solid": true,
				"shadow": true,
				"z_index": 0
			})
			var lcol := {
				"type": "box",
				"kind": "log",
				"pos": l_pos,
				"size": lsz,
				"rot": lrot,
				"radius": lsz.x * 0.4,
				"pts": _gen_box_pts(lsz, lrot)
			}
			log_obstacles.append(lcol)
			obstacles.append(lcol)
			chunk_colliders.append(lcol)
			placed_props.append({"pos": l_pos, "radius": footprint_r})
			break

	# Mossy boulders & ruins (8-12)
	var rock_count := rng.randi_range(8, 12)
	for _ri in range(rock_count):
		for _try in range(25):
			var r_pos := Vector2(rng.randf_range(280.0, MAP_WIDTH - 280.0), rng.randf_range(280.0, MAP_HEIGHT - 280.0))
			if not _is_far_from(r_pos, clearing_centers, 300.0):
				continue
			if not _is_far_from_cols(r_pos, water_bodies, 110.0) or RiverGenerator.is_in_river_corridor(rivers,r_pos,95.0):
				continue
			var sc := rng.randf_range(0.48, 0.68)
			var target_w := 112.0 * sc
			var footprint_r := target_w * 0.52
			if _overlaps_placed_props(r_pos, footprint_r, placed_props, 14.0):
				continue
			props.append({
				"kind": "rock",
				"tex": "res://assets/missions/foliage/approved_ruin.png" if _ri%4==0 else "res://assets/missions/foliage/approved_stone.png",
				"target_w": target_w,
				"pos": r_pos,
				"scale": sc,
				"rot": rng.randf_range(0.0, TAU),
				"solid": true,
				"shadow": true,
				"z_index": 0
			})
			var rcol := {
				"type": "circle",
				"kind": "rock",
				"pos": r_pos,
				"radius": 36.0 * sc,
				"pts": _gen_blob_pts(rng, 36.0 * sc, 34.0 * sc, 16)
			}
			obstacles.append(rcol)
			chunk_colliders.append(rcol)
			placed_props.append({"pos": r_pos, "radius": footprint_r})
			break

	# Vietnamese thatched bamboo huts (5-8)
	var hut_count := rng.randi_range(5, 8)
	for _hi in range(hut_count):
		for _try in range(30):
			var h_pos := Vector2(rng.randf_range(320.0, MAP_WIDTH - 320.0), rng.randf_range(320.0, MAP_HEIGHT - 320.0))
			if not _is_far_from(h_pos, clearing_centers, 340.0):
				continue
			if not _is_far_from_cols(h_pos, water_bodies, 140.0):
				continue
			if RiverGenerator.is_in_river_corridor(rivers, h_pos, 70.0):
				continue
			var sc := rng.randf_range(0.62, 0.76)
			var hsz := Vector2(170.0 * sc, 114.0 * sc)
			var footprint_r := maxf(hsz.x, hsz.y) * 0.55
			if _overlaps_placed_props(h_pos, footprint_r, placed_props, 14.0):
				continue
			var _discarded_hrot := rng.randf_range(-0.25, 0.25)
			props.append({
				"kind": "hut",
				"tex": "res://assets/missions/foliage/approved_hut.png",
				"target_w": 195.0 * sc,
				"pos": h_pos,
				"scale": sc,
				"rot": 0.0,
				"solid": true,
				"shadow": true,
				"z_index": 0
			})
			var hcol := {
				"type": "box",
				"kind": "hut",
				"pos": h_pos,
				"size": hsz,
				"rot": 0.0,
				"radius": hsz.x * 0.42,
				"pts": _gen_box_pts(hsz, 0.0)
			}
			obstacles.append(hcol)
			chunk_colliders.append(hcol)
			placed_props.append({"pos": h_pos, "radius": footprint_r})
			break

	# Lobby-style sandbag barricades (8-12)
	var sb_count := rng.randi_range(8, 12)
	for _si in range(sb_count):
		for _try in range(25):
			var s_pos := Vector2(rng.randf_range(280.0, MAP_WIDTH - 280.0), rng.randf_range(280.0, MAP_HEIGHT - 280.0))
			if not _is_far_from(s_pos, clearing_centers, 300.0):
				continue
			if not _is_far_from_cols(s_pos, water_bodies, 110.0):
				continue
			if RiverGenerator.is_in_river_corridor(rivers, s_pos, 70.0):
				continue
			var sb_footprint_r := 62.0
			if _overlaps_placed_props(s_pos, sb_footprint_r, placed_props, 14.0):
				continue
			props.append({
				"kind": "sandbags",
				"tex": "res://assets/lobby/vn12_atlas.png",
				"region": Rect2(1208.0, 1402.0, 530.0, 92.0),
				"target_w": 112.0,
				"pos": s_pos,
				"scale": 1.0,
				"rot": 0.0,
				"solid": true,
				"shadow": true,
				"z_index": 0
			})
			var scol := {
				"type": "box",
				"kind": "sandbags",
				"pos": s_pos,
				"size": Vector2(104.0, 24.0),
				"rot": 0.0,
				"radius": 48.0,
				"pts": _gen_box_pts(Vector2(104.0, 24.0), 0.0)
			}
			obstacles.append(scol)
			chunk_colliders.append(scol)
			placed_props.append({"pos": s_pos, "radius": sb_footprint_r})
			break

	var trophies := _generate_trophies(seed_value, difficulty_index, landing_pos, stations, water_bodies, rivers)

	# The old full-plan name consumed a draw on this stream. Preserve it,
	# because later terrain-facet generation still uses this RNG.
	MissionTypes.operation_name(rng)
	var plan_dict: Dictionary = {
		"seed": seed_value,
		"faction":faction,
		"region":FactionRegistry.region_name(faction),
		"difficulty": difficulty_index,
		"is_night": is_night,
		"enemy_pool": VietnamFaction.eligible(difficulty_index+1) if vietnam else (SovietFaction.eligible(difficulty_index+1) if soviet else diff.get("enemy_pool", ["zombie", "devil"]).duplicate()),
		"xp_mult": float(diff.get("xp_mult", 1.0)),
		"min_objective_dist": float(diff.get("min_objective_dist", MIN_OBJ_DIST)),
		"name": operation_title,
		"biome": biome,
		"stations": stations,
		"station_count": count,
		"side_objectives": side_objectives,
		"side_objective_count": side_objectives.size(),
		"side_types": side_types,
		"grid_cols": GRID_COLS,
		"grid_rows": GRID_ROWS,
		"chunk_size": CHUNK_SIZE,
		"sector_id": sector_id,
		"sector_tex": "",
		"chunk_grid": chunk_grid,
		"chunk_colliders": chunk_colliders,
		"props": props,
		"map_width": MAP_WIDTH,
		"map_height": MAP_HEIGHT,
		"strip_length": MAP_WIDTH,
		"landing_pos": landing_pos,
		"extract_pos": extract_pos,
		"landing_x": landing_pos.x,
		"extract_x": extract_pos.x,
		"dirt_patches": dirt_patches,
		"trails": trails,
		"water_bodies": water_bodies,
		"trenches": trenches,
		"jungle_clusters": jungle_clusters,
		"log_obstacles": log_obstacles,
		"obstacles": obstacles,
		"noise_data": noise_data,
		"rivers": rivers,
		"ponds": ponds,
		"trophies": trophies
	}
	plan_dict["trophy_sites"] = TrophySites.generate(seed_value, plan_dict, difficulty_index)
	plan_dict["rice_paddies"]=RicePaddyFields.generate(plan_dict)
	plan_dict["jungle_massifs"]=JungleMassifs.generate(plan_dict)
	plan_dict["marsh_districts"]=MarshDistricts.generate(plan_dict)
	# Refit the old oversized generic log only near the new marshes.
	# Its physical box, visual width and minimap contour stay consistent.
	for prop in props:
		if prop.get("kind","")!="log" or not MarshDistricts.contains(plan_dict.marsh_districts,prop.pos,42.):continue
		prop.tex="res://assets/missions/foliage/marsh_log.png";prop.target_w=clampf(float(prop.target_w)*.57,82.,105.)
		for col in log_obstacles:
			if Vector2(col.pos).distance_squared_to(prop.pos)>.1:continue
			var adjusted:=Vector2(float(prop.target_w)*.86,float(prop.target_w)*.26)
			col.size=adjusted;col.radius=adjusted.x*.4;col.pts=_gen_box_pts(adjusted,float(col.rot))
			break
	for district in plan_dict.marsh_districts:
		for blocker in district.blockers:chunk_colliders.append(blocker);obstacles.append(blocker)
	plan_dict["rocky_districts"]=RockyDistricts.generate(plan_dict)
	for district in plan_dict.rocky_districts:
		for blocker in district.blockers:chunk_colliders.append(blocker);obstacles.append(blocker)
	for prop in props:
		if not RockyDistricts.contains(plan_dict.rocky_districts,prop.pos):continue
		var kind:String=prop.get("kind","")
		if kind=="rock" and str(prop.tex).ends_with("approved_stone.png"):
			prop.tex="res://assets/missions/foliage/rocky_boulder.png"
		elif kind in ["palm","bush"]:
			var width:=clampf(float(prop.get("target_w",80.))*.72,52.,78.) if kind=="palm" else 44.
			prop.kind="rock" if kind=="palm" else "bush"
			prop.tex="res://assets/missions/foliage/rocky_crag.png" if kind=="palm" else "res://assets/missions/foliage/rocky_scrub.png"
			prop.target_w=width;prop.rot=0.;prop.z_index=0
			for col in jungle_clusters:
				if Vector2(col.pos).distance_squared_to(prop.pos)>.1:continue
				col.kind="rocky_outcrop" if kind=="palm" else "dry_scrub";col.radius=width*.31;col.pts=_gen_blob_pts(rng,float(col.radius),float(col.radius)*.86,12)
				break
	plan_dict["shore_margins"]=RiverMargins.generate(plan_dict)
	for margin in plan_dict.shore_margins:
		for blocker in margin.blockers:chunk_colliders.append(blocker);obstacles.append(blocker)
	plan_dict["plateaus"] = preload("res://world/missions/high_ground.gd").generate(plan_dict)
	for hill in plan_dict.plateaus:
		for wall in hill.walls:
			chunk_colliders.append(wall)
			obstacles.append(wall)
	# Reserve the same two sites regardless of the eventual lobby choice.
	# This is a read-only survey of the finished terrain, not another RNG draw.
	plan_dict["landing_sites"] = survey_landing_sites(plan_dict)
	preload("res://world/missions/mission_site_dressing.gd").populate(plan_dict)
	preload("res://world/missions/trophy_ground_placement.gd").repair(plan_dict)
	_paint_trails_to_splat(plan_dict.get("site_trails",[]), noise_data["splat"], MAP_WIDTH, 38.0)
	plan_dict["foot_trails"]=preload("res://world/missions/field_ecology.gd").paths(plan_dict)
	_paint_trails_to_splat(plan_dict.foot_trails, noise_data["splat"], MAP_WIDTH, 16.0)
	return plan_dict


## An alternative clearing must be on the existing trail network, dry,
## away from all mission sites and clear of the actual generated geometry.
## Some maps intentionally offer only the original landing.
static func survey_landing_sites(plan:Dictionary)->Array[Vector2]:
	var sites:Array[Vector2]=[Vector2(plan.landing_pos)]
	var best:=Vector2.ZERO
	var best_score:=0.
	for trail in plan.trails:
		for point in trail:
			var p:=Vector2(point).snapped(Vector2(.25,.25))
			if not _landing_survey_clear(plan,p):continue
			var distance:=p.distance_to(Vector2(plan.landing_pos))
			if distance>best_score:best_score=distance;best=p
	if best_score>0.:sites.append(best)
	return sites


static func _landing_survey_clear(plan:Dictionary,p:Vector2)->bool:
	const CLEAR:=150.
	if not Rect2(Vector2.ONE*300.,Vector2(float(plan.map_width),float(plan.map_height))-Vector2.ONE*600.).has_point(p):return false
	if p.distance_to(Vector2(plan.landing_pos))<650. or p.distance_to(Vector2(plan.extract_pos))<650.:return false
	for group in [plan.stations,plan.side_objectives]:
		for st in group:
			if p.distance_to(Vector2(st.pos))<430.:return false
	for site in plan.get("trophy_sites",[]):
		if p.distance_to(Vector2(site.pos))<300.:return false
	if RiverGenerator.is_in_river_corridor(plan.rivers,p,CLEAR):return false
	for pond in plan.ponds:
		if p.distance_to(Vector2(pond.pos))<float(pond.get("radius",120.))+CLEAR:return false
	for col in plan.chunk_colliders:
		var r:=float(col.get("radius",0.))
		if col.has("size"):r=maxf(r,Vector2(col.size).length()*.5)
		if col.has("a") and col.has("b"):
			if Geometry2D.get_closest_point_to_segment(p,col.a,col.b).distance_to(p)<CLEAR+20.:return false
		elif p.distance_to(Vector2(col.pos))<r+CLEAR:return false
	for group in [plan.jungle_massifs,plan.marsh_districts,plan.rocky_districts,plan.shore_margins,plan.plateaus]:
		for district in group:
			if district.has("poly") and JungleMassifs.point_distance(p,PackedVector2Array(district.poly))<=CLEAR:return false
	for district in plan.rice_paddies:
		if RicePaddyFields.contains_district(district,p,CLEAR):return false
	return true


static func choose_landing(plan:Dictionary,index:int)->Vector2:
	var sites:Array=plan.get("landing_sites",[plan.landing_pos])
	return Vector2(sites[index]) if index>=0 and index<sites.size() else Vector2(sites[0])


static func trophy_counts_for_difficulty(difficulty_index: int) -> Dictionary:
	var level := clampi(difficulty_index, 0, 9) + 1
	var dogtags := int(round(lerpf(15.0, 25.0, float(level - 1) / 9.0)))
	var intel := 0
	if level >= 4:
		intel = int(round(lerpf(4.0, 8.0, float(level - 4) / 6.0)))
	var blackbox := 1 if level >= 7 else 0
	return {"dogtag": dogtags, "intel": intel, "blackbox": blackbox}


static func _generate_trophies(
	seed_value: int,
	difficulty_index: int,
	landing_pos: Vector2,
	stations: Array,
	water_bodies: Array,
	rivers: Array
) -> Array[Dictionary]:
	var trng := RandomNumberGenerator.new()
	trng.seed = seed_value + 9091
	var counts := trophy_counts_for_difficulty(difficulty_index)
	var result: Array[Dictionary] = []
	var idx := 0

	# Dogtags (common): scattered across walkable map area
	var dogtag_count := int(counts.get("dogtag", 15))
	for _i in range(dogtag_count):
		var pos := Vector2(
			trng.randf_range(MAP_MARGIN, MAP_WIDTH - MAP_MARGIN),
			trng.randf_range(MAP_MARGIN, MAP_HEIGHT - MAP_MARGIN)
		)
		for _try in range(20):
			var cand := Vector2(
				trng.randf_range(MAP_MARGIN, MAP_WIDTH - MAP_MARGIN),
				trng.randf_range(MAP_MARGIN, MAP_HEIGHT - MAP_MARGIN)
			)
			if cand.distance_to(landing_pos) < 140.0:
				continue
			if not _is_far_from_cols(cand, water_bodies, 60.0):
				continue
			if RiverGenerator.is_in_river_corridor(rivers, cand, 40.0):
				continue
			pos = cand
			break
		result.append({"id": "trophy_%d" % idx, "type": "dogtag", "pos": pos})
		idx += 1

	# Intel (rare, diff 4+): near stations (preferring stations with modifiers)
	var intel_count := int(counts.get("intel", 0))
	if intel_count > 0:
		var mod_stations: Array = []
		for st in stations:
			if st.get("modifiers", []).size() > 0:
				mod_stations.append(st)
		var intel_pool: Array = mod_stations if not mod_stations.is_empty() else stations
		for ii in range(intel_count):
			var pos := Vector2(trng.randf_range(MAP_MARGIN, MAP_WIDTH - MAP_MARGIN), trng.randf_range(MAP_MARGIN, MAP_HEIGHT - MAP_MARGIN))
			if not intel_pool.is_empty():
				var st: Dictionary = intel_pool[ii % intel_pool.size()]
				var center: Vector2 = st.get("pos", landing_pos)
				var ang := trng.randf_range(0.0, TAU)
				var dist := trng.randf_range(120.0, 280.0)
				pos = Vector2(
					clampf(center.x + cos(ang) * dist, MAP_MARGIN, MAP_WIDTH - MAP_MARGIN),
					clampf(center.y + sin(ang) * dist, MAP_MARGIN, MAP_HEIGHT - MAP_MARGIN)
				)
			result.append({"id": "trophy_%d" % idx, "type": "intel", "pos": pos})
			idx += 1

	# Blackbox (unique, diff 7+): near farthest station from landing
	var bb_count := int(counts.get("blackbox", 0))
	if bb_count > 0:
		var far_center := Vector2(MAP_WIDTH * 0.75, MAP_HEIGHT * 0.75)
		var far_dist := -1.0
		for st in stations:
			var sp: Vector2 = st.get("pos", landing_pos)
			var d := sp.distance_to(landing_pos)
			if d > far_dist:
				far_dist = d
				far_center = sp
		var ang := trng.randf_range(0.0, TAU)
		var dist := trng.randf_range(120.0, 240.0)
		var bb_pos := Vector2(
			clampf(far_center.x + cos(ang) * dist, MAP_MARGIN, MAP_WIDTH - MAP_MARGIN),
			clampf(far_center.y + sin(ang) * dist, MAP_MARGIN, MAP_HEIGHT - MAP_MARGIN)
		)
		result.append({"id": "trophy_%d" % idx, "type": "blackbox", "pos": bb_pos})
		idx += 1

	return result


static func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2((float(cell.x) + 0.5) * CHUNK_SIZE, (float(cell.y) + 0.5) * CHUNK_SIZE)


static func _paint_trails_to_splat(trails: Array, splat_img: Image, world_size: float, r_world:float=59.0) -> void:
	if splat_img == null or trails.is_empty():
		return
	var mw := splat_img.get_width()
	var mh := splat_img.get_height()
	if mw <= 0 or mh <= 0:
		return
	var scale_x := float(mw) / maxf(world_size, 1.0)
	var scale_y := float(mh) / maxf(world_size, 1.0)
	var wear:=FastNoiseLite.new();wear.seed=1771;wear.frequency=.014;wear.fractal_octaves=2
	var r_px := maxi(2, int(ceil(r_world * scale_x)))
	for pts in trails:
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var seg_len := a.distance_to(b)
			var steps := maxi(1, int(ceil(seg_len / 28.0)))
			for si in range(steps + 1):
				var p := a.lerp(b, float(si) / float(steps))
				var cx := int(round(p.x * scale_x))
				var cy := int(round(p.y * scale_y))
				var min_x := maxi(0, cx - r_px)
				var max_x := mini(mw - 1, cx + r_px)
				var min_y := maxi(0, cy - r_px)
				var max_y := mini(mh - 1, cy + r_px)
				for py in range(min_y, max_y + 1):
					for px in range(min_x, max_x + 1):
						var dist := Vector2(float(px - cx), float(py - cy)).length()
						if dist > float(r_px):
							continue
						var falloff := clampf(1.0 - dist / float(r_px), 0.0, 1.0)
						var c := splat_img.get_pixel(px, py)
						var world_p:=Vector2(float(px)/maxf(scale_x,.001),float(py)/maxf(scale_y,.001))
						var exposed:=.12+.88*smoothstep(-.17,.23,wear.get_noise_2dv(world_p))
						c.g = maxf(c.g, falloff * .62 * exposed)
						splat_img.set_pixel(px, py, c)


static func _cell_key(cell: Vector2i) -> int:
	return cell.y * GRID_COLS + cell.x


static func _pick_landing_cell(rng: RandomNumberGenerator, grid: Array) -> Vector2i:
	var corners: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1),
		Vector2i(GRID_COLS - 1, 0), Vector2i(GRID_COLS - 2, 0), Vector2i(GRID_COLS - 1, 1),
		Vector2i(0, GRID_ROWS - 1), Vector2i(1, GRID_ROWS - 1), Vector2i(0, GRID_ROWS - 2),
		Vector2i(GRID_COLS - 1, GRID_ROWS - 1), Vector2i(GRID_COLS - 2, GRID_ROWS - 1), Vector2i(GRID_COLS - 1, GRID_ROWS - 2)
	]
	var open_corners: Array[Vector2i] = []
	for c in corners:
		if _cell_open_ratio(grid, c) >= 0.55:
			open_corners.append(c)
	var pool: Array[Vector2i] = open_corners if not open_corners.is_empty() else corners
	return pool[rng.randi_range(0, pool.size() - 1)]


static func _pick_extract_cell(rng: RandomNumberGenerator, grid: Array, landing_cell: Vector2i) -> Vector2i:
	var lp := _cell_center(landing_cell)
	var best := Vector2i(GRID_COLS - 1 - landing_cell.x, GRID_ROWS - 1 - landing_cell.y)
	var best_d := 0.0
	var open_far: Array[Vector2i] = []
	for _attempt in range(50):
		var cand := Vector2i(rng.randi_range(0, GRID_COLS - 1), rng.randi_range(0, GRID_ROWS - 1))
		if cand == landing_cell:
			continue
		var d := _cell_center(cand).distance_to(lp)
		if d >= MIN_LANDING_EXTRACT_DIST:
			if _cell_open_ratio(grid, cand) >= 0.55:
				return cand
			open_far.append(cand)
		if d > best_d:
			best_d = d
			best = cand
	if not open_far.is_empty():
		return open_far[rng.randi_range(0, open_far.size() - 1)]
	return best


## Share of the logical cell that is not jungle or rock.
static func _cell_open_ratio(grid: Array, cell: Vector2i) -> float:
	if grid.is_empty():
		return 1.0
	return MissionSector.open_ratio(grid, cell.x, cell.y, GRID_COLS, GRID_ROWS)


static func _pick_station_cell(
		rng: RandomNumberGenerator,
		grid: Array,
		used_cells: Dictionary,
		existing_positions: Array[Vector2],
		landing_pos: Vector2,
		extract_pos: Vector2,
		needs_right_clear: bool) -> Vector2i:
	var max_col := (GRID_COLS - 2) if needs_right_clear else (GRID_COLS - 1)
	for attempt in range(120):
		var min_d := MIN_OBJ_DIST if attempt < 65 else (MIN_OBJ_DIST * 0.68)
		var cand := Vector2i(rng.randi_range(0, max_col), rng.randi_range(0, GRID_ROWS - 1))
		if used_cells.has(_cell_key(cand)):
			continue
		var pos := _cell_center(cand)
		if attempt < 95:
			if pos.distance_to(landing_pos) < MIN_PAD_DIST:
				continue
			if pos.distance_to(extract_pos) < MIN_PAD_DIST:
				continue
		var ok := true
		for p in existing_positions:
			if pos.distance_to(p) < min_d:
				ok = false
				break
		if ok and attempt < 80 and _cell_open_ratio(grid, cand) < 0.55:
			ok = false
		if ok:
			return cand

	# Fallback: pick any free cell
	for gy in range(GRID_ROWS):
		for gx in range(GRID_COLS):
			var c := Vector2i(gx, gy)
			if not used_cells.has(_cell_key(c)):
				return c
	return Vector2i(2, 2)


## Carves walkable routes from the landing zone to every station and to the
## extraction pad, so a dense jungle or a rock field can never seal the sector.
static func _carve_routes(grid: Array, landing_cell: Vector2i, extract_cell: Vector2i, stations: Array[Dictionary]) -> void:
	if grid.is_empty():
		return
	var start := MissionSector.analysis_cell(landing_cell, GRID_COLS, GRID_ROWS)
	MissionSector.carve_path(grid, start, MissionSector.analysis_cell(extract_cell, GRID_COLS, GRID_ROWS))
	for st in stations:
		var cell: Vector2i = st.get("cell", Vector2i.ZERO)
		MissionSector.carve_path(grid, start, MissionSector.analysis_cell(cell, GRID_COLS, GRID_ROWS))


## Backward-compatible helper returning an X inside the map width.
static func station_x(index: int, count: int) -> float:
	if count <= 1:
		return MAP_WIDTH * 0.5
	var t := (float(index) + 0.5) / float(count)
	return lerpf(MAP_MARGIN, MAP_WIDTH - MAP_MARGIN, t)


## Random callsign of a station ("АЛЬФА-3").
static func _codename(rng: RandomNumberGenerator) -> String:
	var word: String = CALLSIGN_WORDS[rng.randi_range(0, CALLSIGN_WORDS.size() - 1)]
	return "%s-%d" % [word, rng.randi_range(1, 9)]


static func _roll_params(objective: Dictionary, diff: Dictionary, rng: RandomNumberGenerator, index: int, count: int) -> Dictionary:
	var params := {}
	var base_count := int(objective.get("count", 1))
	var extra := float(diff.get("extra_count", 0.0))
	var ramp := (float(index) + 1.0) / float(maxi(count, 1))
	params["count"] = maxi(1, base_count + int(round(extra * ramp)))
	if objective.get("mode") == "destroy":
		params["count"] = 3
	if objective.get("mode") in ["deliver", "artillery_battery", "search", "demolition"]:
		params["count"] = mini(base_count + 1, int(params["count"]))
	params["time"] = float(objective.get("time", 45.0)) * float(diff.get("time_mult", 1.0)) * rng.randf_range(0.92, 1.12)
	params["radius"] = float(objective.get("radius", 0.0))
	params["zone_radius"] = float(objective.get("zone_radius", 0.0))
	params["enemy_mult"] = float(diff.get("enemy_mult", 1.0))
	params["damage_mult"] = float(diff.get("damage_mult", 1.0))
	return params


static func _roll_modifiers(diff: Dictionary, rng: RandomNumberGenerator, _index: int, _count: int, soviet:bool=false,vietnam:bool=false) -> Array[Dictionary]:
	return MissionModifiers.roll_for_station(int(diff.get("level", 1)), rng,VietnamFaction.EXCLUDED_MODIFIERS if vietnam else (SovietFaction.EXCLUDED_MODIFIERS if soviet else []))


# Retain the seeded shuffle unless its prefix would consist entirely of one
# family. No extra random draws, no duplicates before all seven are used.
static func _balance_optional_mix(pool:Array[Dictionary],available:int)->void:
	var limit:=mini(available,pool.size())
	if limit<2:return
	var site_ids:=["side_infected_camp","side_medical_camp","side_waypost","side_postal","side_delta_drying"]
	var first_is_site:bool=pool[0].id in site_ids
	for i in range(1,limit):
		if (pool[i].id in site_ids)!=first_is_site:return
	for i in range(limit,pool.size()):
		if (pool[i].id in site_ids)!=first_is_site:
			var displaced:=pool[limit-1]
			pool[limit-1]=pool[i];pool[i]=displaced
			return


static func _shuffle(arr: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _shuffle_strings(arr: Array[String], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _gen_blob_pts(rng: RandomNumberGenerator, rx: float, ry: float, segments: int) -> PackedVector2Array:
	var n := maxi(segments, 44)
	var p1 := rng.randf_range(0.0, TAU)
	var p2 := rng.randf_range(0.0, TAU)
	var p3 := rng.randf_range(0.0, TAU)
	var pts := PackedVector2Array()
	for i in range(n):
		var a := TAU * float(i) / float(n)
		var wob := 1.0 + 0.09 * sin(2.0 * a + p1) + 0.06 * cos(3.0 * a + p2) + 0.03 * sin(5.0 * a + p3)
		pts.append(Vector2(cos(a) * rx * wob, sin(a) * ry * wob))
	return pts


static func _gen_box_pts(sz: Vector2, rot: float) -> PackedVector2Array:
	var hw := sz.x * 0.5
	var hh := sz.y * 0.5
	var corners := [
		Vector2(-hw, -hh),
		Vector2(hw, -hh),
		Vector2(hw, hh),
		Vector2(-hw, hh)
	]
	var pts := PackedVector2Array()
	for p in corners:
		pts.append(p.rotated(rot))
	return pts


static func _sample_poisson_points(
	rng: RandomNumberGenerator,
	seed_points: Array[Vector2],
	min_dist: float,
	margin: float
) -> Array[Vector2]:
	var cell_size := min_dist / sqrt(2.0)
	var min_x := margin
	var max_x := MAP_WIDTH - margin
	var min_y := margin
	var max_y := MAP_HEIGHT - margin
	var cols := maxi(1, int(ceil((max_x - min_x) / cell_size)) + 1)
	var rows := maxi(1, int(ceil((max_y - min_y) / cell_size)) + 1)

	var grid := PackedInt32Array()
	grid.resize(cols * rows)
	grid.fill(-1)

	var all_pts: Array[Vector2] = []
	var active: Array[int] = []
	var generated: Array[Vector2] = []

	for sp in seed_points:
		var idx := all_pts.size()
		all_pts.append(sp)
		active.append(idx)
		var gx := clampi(int((sp.x - min_x) / cell_size), 0, cols - 1)
		var gy := clampi(int((sp.y - min_y) / cell_size), 0, rows - 1)
		grid[gy * cols + gx] = idx

	var k_tries := 30
	while not active.is_empty():
		var active_i := rng.randi_range(0, active.size() - 1)
		var origin := all_pts[active[active_i]]
		var found := false
		for _t in range(k_tries):
			var angle := rng.randf_range(0.0, TAU)
			var dist := rng.randf_range(min_dist, min_dist * 2.0)
			var cand := origin + Vector2(cos(angle), sin(angle)) * dist
			if cand.x < min_x or cand.x > max_x or cand.y < min_y or cand.y > max_y:
				continue
			var cgx := int((cand.x - min_x) / cell_size)
			var cgy := int((cand.y - min_y) / cell_size)
			if cgx < 0 or cgx >= cols or cgy < 0 or cgy >= rows:
				continue
			var ok := true
			for dy in range(-2, 3):
				var ny := cgy + dy
				if ny < 0 or ny >= rows:
					continue
				for dx in range(-2, 3):
					var nx := cgx + dx
					if nx < 0 or nx >= cols:
						continue
					var n_idx := grid[ny * cols + nx]
					if n_idx != -1 and all_pts[n_idx].distance_to(cand) < min_dist:
						ok = false
						break
				if not ok:
					break
			if ok:
				var new_idx := all_pts.size()
				all_pts.append(cand)
				generated.append(cand)
				active.append(new_idx)
				grid[cgy * cols + cgx] = new_idx
				found = true
				break
		if not found:
			active.remove_at(active_i)

	for i in range(generated.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := generated[i]
		generated[i] = generated[j]
		generated[j] = tmp
	return generated


static func _is_far_from(p: Vector2, centers: Array[Vector2], min_dist: float) -> bool:
	for c in centers:
		if p.distance_to(c) < min_dist:
			return false
	return true


static func _is_far_from_cols(p: Vector2, cols: Array[Dictionary], min_dist: float) -> bool:
	for col in cols:
		var cp: Vector2 = col.get("pos", Vector2.ZERO)
		if p.distance_to(cp) < min_dist + float(col.get("radius", 0.0)):
			return false
	return true


static func _overlaps_placed_props(pos: Vector2, radius: float, placed: Array, pad: float = 12.0) -> bool:
	for item in placed:
		var pp: Vector2 = item.get("pos", Vector2.ZERO)
		var pr: float = float(item.get("radius", 0.0))
		var min_d := radius + pr + pad
		if pos.distance_squared_to(pp) < min_d * min_d:
			return true
	return false
