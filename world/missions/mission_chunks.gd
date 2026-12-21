class_name MissionChunks
extends RefCounted

## Catalog of 24 seamless 1024x1024 Vietnam battlefield tiles.
##
## Two families live here:
##  * "band" tiles carry `chain` != "" - a terrain stripe (river, marsh,
##    trench, jungle, rock ridge, logs) that runs across the whole tile and is
##    cut off by the left and right edges, so a run of such tiles keeps the
##    same river / trench / jungle going into the next cell of the 6x6 sector.
##  * "plain" tiles have open dirt on all four edges, so they can be dropped
##    next to any other tile without a visible seam.
##
## Collider kinds: "water", "jungle", "log", "trench", "rock", "ruin",
## "sandbag". A collider may set "passable": true - it is then drawn on the
## tactical map but neither blocks movement nor cuts the navigation mesh, so
## rivers, marsh and trenches can be waded through and never seal the map.

const CHUNK_ART_SIZE: float = 1024.0

## Terrain stripes that can be chained into long continuous features.
const CHAIN_TYPES: Array[String] = ["water", "marsh", "trench", "jungle", "rock", "log"]

## Stripes the player walks through - they may span the whole sector.
const PASSABLE_CHAINS: Array[String] = ["water", "marsh", "trench"]

## Every tile, normalized collider coordinates relative to the cell center
## BEFORE the cell rotation (rot_steps * 90 deg).
const DEFINITIONS: Array[Dictionary] = [
	{
		"id": "tile_01_river_muddy",
		"tex": "res://assets/missions/tiles/tile_01.jpg",
		"open": false,
		"pad": false,
		"weight": 1.25,
		"chain": "water",
		"colliders": [
			{"type": "box", "kind": "water", "cx": 0, "cy": 0, "w": 1, "h": 0.26, "deg": 0, "passable": true}
		]
	},
	{
		"id": "tile_02_stream_shallow",
		"tex": "res://assets/missions/tiles/tile_02.jpg",
		"open": false,
		"pad": false,
		"weight": 1.15,
		"chain": "water",
		"colliders": [
			{"type": "box", "kind": "water", "cx": 0, "cy": 0, "w": 1, "h": 0.17, "deg": 0, "passable": true}
		]
	},
	{
		"id": "tile_03_river_bamboo",
		"tex": "res://assets/missions/tiles/tile_03.jpg",
		"open": false,
		"pad": false,
		"weight": 1.10,
		"chain": "water",
		"colliders": [
			{"type": "box", "kind": "water", "cx": 0, "cy": 0, "w": 1, "h": 0.2, "deg": 0, "passable": true},
			{"type": "circle", "kind": "jungle", "cx": -0.36, "cy": -0.3, "r": 0.07},
			{"type": "circle", "kind": "jungle", "cx": 0.36, "cy": 0.3, "r": 0.07}
		]
	},
	{
		"id": "tile_04_marsh_band",
		"tex": "res://assets/missions/tiles/tile_04.jpg",
		"open": false,
		"pad": false,
		"weight": 1.10,
		"chain": "water",
		"colliders": [
			{"type": "box", "kind": "water", "cx": 0, "cy": 0, "w": 1, "h": 0.3, "deg": 0, "passable": true}
		]
	},
	{
		"id": "tile_05_trench_long",
		"tex": "res://assets/missions/tiles/tile_05.jpg",
		"open": false,
		"pad": false,
		"weight": 1.20,
		"chain": "trench",
		"colliders": [
			{"type": "box", "kind": "trench", "cx": 0, "cy": 0, "w": 1, "h": 0.2, "deg": 0, "passable": true}
		]
	},
	{
		"id": "tile_06_trench_bamboo",
		"tex": "res://assets/missions/tiles/tile_06.jpg",
		"open": false,
		"pad": false,
		"weight": 1.10,
		"chain": "trench",
		"colliders": [
			{"type": "box", "kind": "trench", "cx": 0, "cy": 0, "w": 1, "h": 0.2, "deg": 0, "passable": true},
			{"type": "box", "kind": "ruin", "cx": -0.24, "cy": -0.3, "w": 0.11, "h": 0.09, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": 0.26, "cy": 0.3, "w": 0.11, "h": 0.09, "deg": 0}
		]
	},
	{
		"id": "tile_07_jungle_palms",
		"tex": "res://assets/missions/tiles/tile_07.jpg",
		"open": false,
		"pad": false,
		"weight": 1.25,
		"chain": "jungle",
		"colliders": [
			{"type": "circle", "kind": "jungle", "cx": -0.27, "cy": 0, "r": 0.075},
			{"type": "circle", "kind": "jungle", "cx": 0.27, "cy": 0, "r": 0.075}
		]
	},
	{
		"id": "tile_08_bamboo_thicket",
		"tex": "res://assets/missions/tiles/tile_08.jpg",
		"open": false,
		"pad": false,
		"weight": 1.15,
		"chain": "jungle",
		"colliders": [
			{"type": "circle", "kind": "jungle", "cx": -0.27, "cy": 0, "r": 0.07},
			{"type": "circle", "kind": "jungle", "cx": 0.27, "cy": 0, "r": 0.07}
		]
	},
	{
		"id": "tile_09_rock_ridge",
		"tex": "res://assets/missions/tiles/tile_09.jpg",
		"open": false,
		"pad": false,
		"weight": 1.15,
		"chain": "rock",
		"colliders": [
			{"type": "circle", "kind": "rock", "cx": -0.26, "cy": 0, "r": 0.07},
			{"type": "circle", "kind": "rock", "cx": 0.26, "cy": 0, "r": 0.07}
		]
	},
	{
		"id": "tile_10_logs_band",
		"tex": "res://assets/missions/tiles/tile_10.jpg",
		"open": false,
		"pad": false,
		"weight": 1.10,
		"chain": "log",
		"colliders": [
			{"type": "box", "kind": "log", "cx": -0.27, "cy": 0.03, "w": 0.17, "h": 0.09, "deg": 8},
			{"type": "box", "kind": "log", "cx": 0.27, "cy": -0.03, "w": 0.17, "h": 0.09, "deg": -8}
		]
	},
	{
		"id": "tile_11_clearing",
		"tex": "res://assets/missions/tiles/tile_11.jpg",
		"open": true,
		"pad": false,
		"weight": 1.30,
		"chain": "",
		"colliders": []
	},
	{
		"id": "tile_12_pad_clearing",
		"tex": "res://assets/missions/tiles/tile_12.jpg",
		"open": true,
		"pad": true,
		"weight": 1.00,
		"chain": "",
		"colliders": [
			{"type": "box", "kind": "sandbag", "cx": -0.17, "cy": -0.3, "w": 0.3, "h": 0.07, "deg": -40},
			{"type": "box", "kind": "sandbag", "cx": 0.17, "cy": -0.3, "w": 0.3, "h": 0.07, "deg": 40},
			{"type": "box", "kind": "sandbag", "cx": -0.17, "cy": 0.3, "w": 0.3, "h": 0.07, "deg": 40},
			{"type": "box", "kind": "sandbag", "cx": 0.17, "cy": 0.3, "w": 0.3, "h": 0.07, "deg": -40}
		]
	},
	{
		"id": "tile_13_ruins",
		"tex": "res://assets/missions/tiles/tile_13.jpg",
		"open": true,
		"pad": false,
		"weight": 1.15,
		"chain": "",
		"colliders": [
			{"type": "box", "kind": "ruin", "cx": -0.26, "cy": -0.18, "w": 0.09, "h": 0.22, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": 0.26, "cy": -0.18, "w": 0.09, "h": 0.22, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": -0.26, "cy": 0.18, "w": 0.09, "h": 0.22, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": 0.26, "cy": 0.18, "w": 0.09, "h": 0.22, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": -0.18, "cy": -0.26, "w": 0.2, "h": 0.09, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": 0.18, "cy": -0.26, "w": 0.2, "h": 0.09, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": -0.18, "cy": 0.26, "w": 0.2, "h": 0.09, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": 0.18, "cy": 0.26, "w": 0.2, "h": 0.09, "deg": 0}
		]
	},
	{
		"id": "tile_14_village_huts",
		"tex": "res://assets/missions/tiles/tile_14.jpg",
		"open": false,
		"pad": false,
		"weight": 1.05,
		"chain": "",
		"colliders": [
			{"type": "box", "kind": "ruin", "cx": -0.26, "cy": -0.12, "w": 0.22, "h": 0.17, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": 0.24, "cy": -0.16, "w": 0.2, "h": 0.16, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": 0.02, "cy": 0.22, "w": 0.19, "h": 0.15, "deg": 0}
		]
	},
	{
		"id": "tile_15_bomb_craters",
		"tex": "res://assets/missions/tiles/tile_15.jpg",
		"open": false,
		"pad": false,
		"weight": 1.05,
		"chain": "",
		"colliders": [
			{"type": "circle", "kind": "water", "cx": -0.1, "cy": -0.06, "r": 0.16, "passable": true},
			{"type": "circle", "kind": "water", "cx": 0.16, "cy": 0.1, "r": 0.13, "passable": true}
		]
	},
	{
		"id": "tile_16_rice_paddy",
		"tex": "res://assets/missions/tiles/tile_16.jpg",
		"open": true,
		"pad": false,
		"weight": 1.10,
		"chain": "",
		"colliders": [
			{"type": "box", "kind": "water", "cx": 0, "cy": 0, "w": 0.92, "h": 0.74, "deg": 0, "passable": true}
		]
	},
	{
		"id": "tile_17_camp_tents",
		"tex": "res://assets/missions/tiles/tile_17.jpg",
		"open": true,
		"pad": false,
		"weight": 1.10,
		"chain": "",
		"colliders": [
			{"type": "box", "kind": "ruin", "cx": -0.28, "cy": -0.18, "w": 0.19, "h": 0.15, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": 0.26, "cy": 0.22, "w": 0.19, "h": 0.15, "deg": 0}
		]
	},
	{
		"id": "tile_18_ruined_chapel",
		"tex": "res://assets/missions/tiles/tile_18.jpg",
		"open": false,
		"pad": false,
		"weight": 1.00,
		"chain": "",
		"colliders": [
			{"type": "box", "kind": "ruin", "cx": -0.28, "cy": 0, "w": 0.1, "h": 0.46, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": 0.28, "cy": 0, "w": 0.1, "h": 0.46, "deg": 0},
			{"type": "box", "kind": "ruin", "cx": 0, "cy": -0.24, "w": 0.3, "h": 0.1, "deg": 0}
		]
	},
	{
		"id": "tile_19_quarry",
		"tex": "res://assets/missions/tiles/tile_19.jpg",
		"open": false,
		"pad": false,
		"weight": 0.95,
		"chain": "",
		"colliders": [
			{"type": "circle", "kind": "rock", "cx": -0.18, "cy": -0.12, "r": 0.1},
			{"type": "circle", "kind": "rock", "cx": 0.2, "cy": -0.06, "r": 0.09},
			{"type": "circle", "kind": "rock", "cx": 0.02, "cy": 0.22, "r": 0.11}
		]
	},
	{
		"id": "tile_20_marsh_pool",
		"tex": "res://assets/missions/tiles/tile_20.jpg",
		"open": false,
		"pad": false,
		"weight": 1.00,
		"chain": "",
		"colliders": [
			{"type": "circle", "kind": "water", "cx": 0, "cy": 0, "r": 0.28, "passable": true}
		]
	},
	{
		"id": "tile_21_big_trees",
		"tex": "res://assets/missions/tiles/tile_21.jpg",
		"open": false,
		"pad": false,
		"weight": 1.05,
		"chain": "",
		"colliders": [
			{"type": "circle", "kind": "jungle", "cx": -0.18, "cy": -0.14, "r": 0.11},
			{"type": "circle", "kind": "jungle", "cx": 0.2, "cy": -0.08, "r": 0.1},
			{"type": "circle", "kind": "jungle", "cx": -0.02, "cy": 0.2, "r": 0.105}
		]
	},
	{
		"id": "tile_22_foxholes",
		"tex": "res://assets/missions/tiles/tile_22.jpg",
		"open": false,
		"pad": false,
		"weight": 1.05,
		"chain": "",
		"colliders": [
			{"type": "box", "kind": "trench", "cx": -0.22, "cy": -0.16, "w": 0.22, "h": 0.11, "deg": 0, "passable": true},
			{"type": "box", "kind": "trench", "cx": 0.24, "cy": -0.1, "w": 0.22, "h": 0.11, "deg": 0, "passable": true},
			{"type": "box", "kind": "trench", "cx": 0, "cy": 0.22, "w": 0.22, "h": 0.11, "deg": 0, "passable": true}
		]
	},
	{
		"id": "tile_23_watchtower",
		"tex": "res://assets/missions/tiles/tile_23.jpg",
		"open": false,
		"pad": false,
		"weight": 0.95,
		"chain": "",
		"colliders": [
			{"type": "box", "kind": "sandbag", "cx": 0, "cy": 0, "w": 0.2, "h": 0.2, "deg": 0},
			{"type": "circle", "kind": "rock", "cx": 0.3, "cy": 0.22, "r": 0.07}
		]
	},
	{
		"id": "tile_24_burnt_tree",
		"tex": "res://assets/missions/tiles/tile_24.jpg",
		"open": false,
		"pad": false,
		"weight": 0.95,
		"chain": "",
		"colliders": [
			{"type": "circle", "kind": "jungle", "cx": 0, "cy": 0, "r": 0.09}
		]
	}
]


## All tiles that belong to one chain type, e.g. every river band.
static func chain_ids(chain_type: String) -> Array[String]:
	var out: Array[String] = []
	for d in DEFINITIONS:
		if str(d.get("chain", "")) == chain_type:
			out.append(str(d.get("id", "")))
	return out


## All plain tiles (no stripe) - they fit anywhere.
static func plain_ids() -> Array[String]:
	var out: Array[String] = []
	for d in DEFINITIONS:
		if str(d.get("chain", "")) == "":
			out.append(str(d.get("id", "")))
	return out


static func by_id(chunk_id: String) -> Dictionary:
	for d in DEFINITIONS:
		if str(d.get("id", "")) == chunk_id:
			return d
	return DEFINITIONS[0]


static func open_chunk_ids() -> Array[String]:
	var out: Array[String] = []
	for d in DEFINITIONS:
		if bool(d.get("open", false)):
			out.append(str(d.get("id", "")))
	return out


static func obstacle_chunk_ids() -> Array[String]:
	var out: Array[String] = []
	for d in DEFINITIONS:
		if not bool(d.get("pad", false)):
			out.append(str(d.get("id", "")))
	return out


## Terrain profile of one tile side: "plain" or the name of the stripe that
## continues over that edge. "n", "e", "s", "w" in world space, the artwork of
## a band tile always runs west-east.
static func edge_profile(chunk_id: String, side: String, rot_steps: int) -> String:
	var def := by_id(chunk_id)
	var chain := str(def.get("chain", ""))
	if chain == "":
		return "plain"
	var plain := "plain"
	var n := plain
	var e := plain
	var s := plain
	var w := plain
	match rot_steps % 4:
		1:
			n = chain
			s = chain
		2:
			e = chain
			w = chain
		3:
			n = chain
			s = chain
		_:
			w = chain
			e = chain
	match side:
		"n":
			return n
		"e":
			return e
		"s":
			return s
		_:
			return w


## Builds world-space collider descriptors for one placed cell `(gx, gy)` of size
## `cell_size` rotated by `rot_steps * 90 deg`.
static func build_cell_colliders(def: Dictionary, cell_center: Vector2, cell_size: float, rot_steps: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rot := float(rot_steps % 4) * (PI * 0.5)
	var ca := cos(rot)
	var sa := sin(rot)

	for c in def.get("colliders", []):
		var lx := float(c.get("cx", 0.0)) * cell_size
		var ly := float(c.get("cy", 0.0)) * cell_size
		var wx := cell_center.x + (lx * ca - ly * sa)
		var wy := cell_center.y + (lx * sa + ly * ca)
		var wpos := Vector2(wx, wy)
		var kind := str(c.get("kind", "rock"))
		var ctype := str(c.get("type", "circle"))
		var passable := bool(c.get("passable", false))

		if ctype == "circle":
			var r := float(c.get("r", 0.15)) * cell_size
			var pts := PackedVector2Array()
			for i in range(14):
				var a := TAU * float(i) / 14.0
				pts.append(Vector2(cos(a) * r, sin(a) * r))
			out.append({
				"type": "circle",
				"kind": kind,
				"passable": passable,
				"pos": wpos,
				"radius": r,
				"bound_r": r,
				"rot": rot,
				"pts": pts
			})
		else:
			var bw := float(c.get("w", 0.2)) * cell_size
			var bh := float(c.get("h", 0.1)) * cell_size
			var ang := rot + deg_to_rad(float(c.get("deg", 0.0)))
			var bca := cos(ang)
			var bsa := sin(ang)
			var hw := bw * 0.5
			var hh := bh * 0.5
			var corners := [
				Vector2(-hw, -hh),
				Vector2(hw, -hh),
				Vector2(hw, hh),
				Vector2(-hw, hh)
			]
			var pts := PackedVector2Array()
			for lp in corners:
				pts.append(Vector2(lp.x * bca - lp.y * bsa, lp.x * bsa + lp.y * bca))
			out.append({
				"type": "box",
				"kind": kind,
				"passable": passable,
				"pos": wpos,
				"size": Vector2(bw, bh),
				"radius": maxf(hw, hh),
				"bound_r": sqrt(hw * hw + hh * hh),
				"rot": ang,
				"pts": pts
			})
	return out
