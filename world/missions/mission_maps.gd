class_name MissionMaps
extends RefCounted

## Catalog of 4 cohesive full-sector Vietnamese jungle map paintings.
## Each map covers the entire 4800 x 4800 px operation sector (single seamless
## hand-drawn top-down painting, no grid seams or rotated tiles). Every run
## picks one map variation randomly and shuffles landing, extraction, and
## mission station positions across its open grassy clearings.

const DEFINITIONS: Array[Dictionary] = [
	{
		"id": "vietnam_sector_01_mekong",
		"name": "Дельта Меконга",
		"tex": "res://assets/missions/maps/vietnam_sector_01.jpg",
		"biome": "jungle",
		"clearings": [
			Vector2(0.14, 0.14),
			Vector2(0.18, 0.48),
			Vector2(0.16, 0.84),
			Vector2(0.42, 0.22),
			Vector2(0.50, 0.50),
			Vector2(0.46, 0.80),
			Vector2(0.76, 0.16),
			Vector2(0.82, 0.48),
			Vector2(0.84, 0.84)
		],
		"colliders": [
			{"type": "circle", "kind": "water", "cx": 0.30, "cy": 0.34, "r": 0.055},
			{"type": "circle", "kind": "water", "cx": 0.62, "cy": 0.64, "r": 0.060},
			{"type": "circle", "kind": "jungle", "cx": 0.32, "cy": 0.14, "r": 0.050},
			{"type": "circle", "kind": "jungle", "cx": 0.62, "cy": 0.28, "r": 0.052},
			{"type": "circle", "kind": "jungle", "cx": 0.28, "cy": 0.68, "r": 0.055},
			{"type": "circle", "kind": "jungle", "cx": 0.72, "cy": 0.78, "r": 0.052},
			{"type": "box", "kind": "log", "cx": 0.34, "cy": 0.52, "w": 0.10, "h": 0.025, "deg": -28.0},
			{"type": "box", "kind": "log", "cx": 0.64, "cy": 0.44, "w": 0.11, "h": 0.025, "deg": 24.0},
			{"type": "box", "kind": "trench", "cx": 0.56, "cy": 0.16, "w": 0.12, "h": 0.032, "deg": 10.0}
		]
	},
	{
		"id": "vietnam_sector_02_highland",
		"name": "Долина Руин",
		"tex": "res://assets/missions/maps/vietnam_sector_02.jpg",
		"biome": "jungle",
		"clearings": [
			Vector2(0.14, 0.16),
			Vector2(0.16, 0.52),
			Vector2(0.16, 0.84),
			Vector2(0.46, 0.16),
			Vector2(0.50, 0.48),
			Vector2(0.52, 0.82),
			Vector2(0.80, 0.18),
			Vector2(0.82, 0.52),
			Vector2(0.84, 0.84)
		],
		"colliders": [
			{"type": "circle", "kind": "water", "cx": 0.32, "cy": 0.30, "r": 0.055},
			{"type": "circle", "kind": "water", "cx": 0.68, "cy": 0.66, "r": 0.055},
			{"type": "box", "kind": "ruin", "cx": 0.34, "cy": 0.64, "w": 0.09, "h": 0.06, "deg": 0.0},
			{"type": "box", "kind": "ruin", "cx": 0.66, "cy": 0.32, "w": 0.09, "h": 0.06, "deg": 15.0},
			{"type": "circle", "kind": "jungle", "cx": 0.28, "cy": 0.14, "r": 0.050},
			{"type": "circle", "kind": "jungle", "cx": 0.66, "cy": 0.14, "r": 0.050},
			{"type": "circle", "kind": "jungle", "cx": 0.34, "cy": 0.84, "r": 0.050},
			{"type": "box", "kind": "log", "cx": 0.66, "cy": 0.50, "w": 0.10, "h": 0.024, "deg": -18.0}
		]
	},
	{
		"id": "vietnam_sector_03_swamp",
		"name": "Болотный Аванпост",
		"tex": "res://assets/missions/maps/vietnam_sector_03.jpg",
		"biome": "swamp",
		"clearings": [
			Vector2(0.15, 0.15),
			Vector2(0.18, 0.50),
			Vector2(0.16, 0.84),
			Vector2(0.48, 0.16),
			Vector2(0.50, 0.50),
			Vector2(0.48, 0.84),
			Vector2(0.82, 0.16),
			Vector2(0.82, 0.50),
			Vector2(0.84, 0.84)
		],
		"colliders": [
			{"type": "circle", "kind": "water", "cx": 0.34, "cy": 0.32, "r": 0.062},
			{"type": "circle", "kind": "water", "cx": 0.66, "cy": 0.34, "r": 0.056},
			{"type": "circle", "kind": "water", "cx": 0.32, "cy": 0.68, "r": 0.056},
			{"type": "circle", "kind": "water", "cx": 0.68, "cy": 0.68, "r": 0.062},
			{"type": "circle", "kind": "jungle", "cx": 0.32, "cy": 0.14, "r": 0.048},
			{"type": "circle", "kind": "jungle", "cx": 0.68, "cy": 0.84, "r": 0.048},
			{"type": "box", "kind": "log", "cx": 0.34, "cy": 0.50, "w": 0.095, "h": 0.024, "deg": 12.0},
			{"type": "box", "kind": "log", "cx": 0.66, "cy": 0.50, "w": 0.095, "h": 0.024, "deg": -12.0}
		]
	},
	{
		"id": "vietnam_sector_04_bamboo",
		"name": "Бамбуковый Хребет",
		"tex": "res://assets/missions/maps/vietnam_sector_04.jpg",
		"biome": "jungle",
		"clearings": [
			Vector2(0.14, 0.14),
			Vector2(0.16, 0.48),
			Vector2(0.14, 0.84),
			Vector2(0.46, 0.18),
			Vector2(0.50, 0.50),
			Vector2(0.48, 0.82),
			Vector2(0.82, 0.16),
			Vector2(0.84, 0.50),
			Vector2(0.84, 0.84)
		],
		"colliders": [
			{"type": "circle", "kind": "rock", "cx": 0.32, "cy": 0.28, "r": 0.052},
			{"type": "circle", "kind": "rock", "cx": 0.68, "cy": 0.66, "r": 0.052},
			{"type": "circle", "kind": "water", "cx": 0.64, "cy": 0.34, "r": 0.052},
			{"type": "circle", "kind": "jungle", "cx": 0.30, "cy": 0.66, "r": 0.056},
			{"type": "circle", "kind": "jungle", "cx": 0.30, "cy": 0.12, "r": 0.048},
			{"type": "circle", "kind": "jungle", "cx": 0.70, "cy": 0.84, "r": 0.050},
			{"type": "box", "kind": "trench", "cx": 0.34, "cy": 0.48, "w": 0.11, "h": 0.030, "deg": -8.0},
			{"type": "box", "kind": "trench", "cx": 0.66, "cy": 0.50, "w": 0.11, "h": 0.030, "deg": 8.0}
		]
	}
]


static func by_id(id: String) -> Dictionary:
	for d in DEFINITIONS:
		if str(d.get("id", "")) == id:
			return d
	return DEFINITIONS[0]


static func build_world_colliders(def: Dictionary, map_w: float, map_h: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Array = def.get("colliders", [])
	for c in raw:
		var pos := Vector2(float(c.get("cx", 0.5)) * map_w, float(c.get("cy", 0.5)) * map_h)
		var ctype := str(c.get("type", "circle"))
		var kind := str(c.get("kind", "rock"))
		if ctype == "circle":
			var radius := float(c.get("r", 0.05)) * minf(map_w, map_h)
			out.append({
				"type": "circle",
				"kind": kind,
				"pos": pos,
				"radius": radius,
				"pts": _circle_pts(radius, 10)
			})
		else:
			var sz := Vector2(float(c.get("w", 0.1)) * map_w, float(c.get("h", 0.03)) * map_h)
			var rot := deg_to_rad(float(c.get("deg", 0.0)))
			out.append({
				"type": "box",
				"kind": kind,
				"pos": pos,
				"size": sz,
				"rot": rot,
				"radius": maxf(sz.x, sz.y) * 0.45,
				"pts": _box_pts(sz, rot)
			})
	return out


static func _circle_pts(r: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		var a := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(a) * r, sin(a) * r))
	return pts


static func _box_pts(sz: Vector2, rot: float) -> PackedVector2Array:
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
