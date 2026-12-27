class_name TrophySites
extends RefCounted

## Deterministic procedural trophy sites placed on the mission map (F9, §11.2 / §27).
## Generates 5-8 landmark sites across the jungle strip:
##   - huey_wreck: downed UH-1 Huey helicopter wreck near a trail/clearing
##   - mia_body: fallen MIA patrol soldier with dogtags
##   - tree_hollow: mossy tree hollow near jungle obstacles
##   - sampan: wooden sampan boat near a water/river bank
##   - c123_wreck: crashed C-123 transport fuselage in an open clearing

const SITE_KINDS: Array[String] = [
	"huey_wreck",
	"mia_body",
	"tree_hollow",
	"sampan",
	"c123_wreck",
]

const SITE_TITLES: Dictionary = {
	"huey_wreck": "Обломки Huey",
	"mia_body": "Тело MIA",
	"tree_hollow": "Дупло",
	"sampan": "Сампан",
	"c123_wreck": "Обломки C-123",
}

const SITE_DEFAULT_TROPHY: Dictionary = {
	"huey_wreck": "intel",
	"mia_body": "dogtag",
	"tree_hollow": "dogtag",
	"sampan": "dogtag",
	"c123_wreck": "blackbox",
}

const MIN_SITES: int = 5
const MAX_SITES: int = 8
const BOUND_PAD: float = 120.0


static func get_target_sample_count(difficulty_index: int) -> int:
	if difficulty_index <= 2:
		return 6
	if difficulty_index <= 5:
		return 8
	if difficulty_index <= 7:
		return 10
	return 12


static func generate(seed_value: int, plan: Dictionary, difficulty_index: int = 0) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x5A7E19

	var map_w: float = float(plan.get("map_width", MissionGenerator.MAP_WIDTH))
	var map_h: float = float(plan.get("map_height", MissionGenerator.MAP_HEIGHT))
	var landing_pos: Vector2 = plan.get("landing_pos", Vector2(560.0, 560.0))
	var water_bodies: Array = plan.get("water_bodies", [])
	var rivers: Array = plan.get("rivers", [])
	var obstacles: Array = plan.get("obstacles", [])
	var trails: Array = plan.get("trails", [])
	var stations: Array = plan.get("stations", [])

	var target_samples: int = get_target_sample_count(difficulty_index)
	var max_site_count: int = mini(MAX_SITES, target_samples)
	var target_count: int = clampi(rng.randi_range(MIN_SITES, max_site_count), MIN_SITES, max_site_count)
	var kinds: Array[String] = []
	# Ensure every site type appears at least once so all 5 landmarks are represented.
	for k in SITE_KINDS:
		kinds.append(k)
	while kinds.size() < target_count:
		kinds.append(SITE_KINDS[rng.randi_range(0, SITE_KINDS.size() - 1)])

	var counts: Array[int] = []
	counts.resize(kinds.size())
	counts.fill(1)
	var remaining: int = target_samples - kinds.size()
	var bonus_indices: Array[int] = []
	for i in range(kinds.size()):
		if kinds[i] == "huey_wreck" or kinds[i] == "c123_wreck":
			bonus_indices.append(i)
	var cursor: int = 0
	while remaining > 0:
		var idx: int = bonus_indices[cursor % bonus_indices.size()] if cursor < bonus_indices.size() * 2 and not bonus_indices.is_empty() else (cursor % kinds.size())
		counts[idx] += 1
		remaining -= 1
		cursor += 1

	var results: Array[Dictionary] = []
	var placed: Array[Vector2] = []
	for i in range(kinds.size()):
		var kind: String = kinds[i]
		var pos := _pick_site_pos(rng, kind, map_w, map_h, landing_pos, water_bodies, rivers, obstacles, trails, stations, placed)
		placed.append(pos)
		var t_type: String = str(SITE_DEFAULT_TROPHY.get(kind, "dogtag"))
		if t_type == "blackbox" and difficulty_index < 4:
			t_type = "intel" if difficulty_index >= 1 else "dogtag"
		elif t_type == "intel" and difficulty_index < 1:
			t_type = "dogtag"
		results.append({
			"id": "site_%d_%s" % [i, kind],
			"kind": kind,
			"title": str(SITE_TITLES.get(kind, kind)),
			"pos": pos,
			"trophy_type": t_type,
			"count": counts[i],
		})
	return results


static func _clamp_to_map(pos: Vector2, map_w: float, map_h: float) -> Vector2:
	return Vector2(
		clampf(pos.x, BOUND_PAD, map_w - BOUND_PAD),
		clampf(pos.y, BOUND_PAD, map_h - BOUND_PAD)
	)


static func _is_clear(pos: Vector2, water_bodies: Array, obstacles: Array, placed: Array[Vector2], min_sep: float = 220.0) -> bool:
	for wb in water_bodies:
		if wb is Dictionary and not bool(wb.get("passable", false)):
			var wp: Vector2 = wb.get("pos", Vector2.ZERO)
			var wr: float = float(wb.get("radius", 90.0))
			if pos.distance_to(wp) < wr + 32.0:
				return false
	for ob in obstacles:
		if ob is Dictionary and ob.has("pos") and ob.has("radius"):
			var op: Vector2 = ob.get("pos", Vector2.ZERO)
			var orad: float = float(ob.get("radius", 40.0))
			if pos.distance_to(op) < orad + 28.0:
				return false
	for p in placed:
		if pos.distance_to(p) < min_sep:
			return false
	return true


static func _pick_site_pos(
	rng: RandomNumberGenerator,
	kind: String,
	map_w: float,
	map_h: float,
	landing_pos: Vector2,
	water_bodies: Array,
	rivers: Array,
	obstacles: Array,
	trails: Array,
	stations: Array,
	placed: Array[Vector2]
) -> Vector2:
	for attempt in range(30):
		var cand := Vector2(
			rng.randf_range(BOUND_PAD + 80.0, map_w - BOUND_PAD - 80.0),
			rng.randf_range(BOUND_PAD + 80.0, map_h - BOUND_PAD - 80.0)
		)
		match kind:
			"sampan":
				if not water_bodies.is_empty():
					var wb = water_bodies[rng.randi_range(0, water_bodies.size() - 1)]
					if wb is Dictionary:
						var wp: Vector2 = wb.get("pos", cand)
						var wr: float = float(wb.get("radius", 90.0))
						var ang := rng.randf_range(0.0, TAU)
						cand = wp + Vector2(cos(ang), sin(ang)) * (wr + 48.0)
				elif not rivers.is_empty():
					var rv = rivers[rng.randi_range(0, rivers.size() - 1)]
					if rv is Dictionary:
						var pts: PackedVector2Array = rv.get("points", PackedVector2Array())
						if pts.size() >= 2:
							var idx := rng.randi_range(0, pts.size() - 1)
							var rw: float = RiverGenerator.width_at(rv,idx) * 0.5 + 48.0
							var ang2 := rng.randf_range(0.0, TAU)
							cand = pts[idx] + Vector2(cos(ang2), sin(ang2)) * rw
			"tree_hollow":
				if not obstacles.is_empty():
					var ob = obstacles[rng.randi_range(0, obstacles.size() - 1)]
					if ob is Dictionary and ob.has("pos"):
						var op: Vector2 = ob.get("pos", cand)
						var orad: float = float(ob.get("radius", 40.0))
						var ang3 := rng.randf_range(0.0, TAU)
						cand = op + Vector2(cos(ang3), sin(ang3)) * (orad + 42.0)
			"mia_body", "huey_wreck":
				if not trails.is_empty() and attempt < 20:
					var tr = trails[rng.randi_range(0, trails.size() - 1)]
					if tr is PackedVector2Array and (tr as PackedVector2Array).size() >= 2:
						var tpts: PackedVector2Array = tr
						var tidx := rng.randi_range(0, tpts.size() - 1)
						var off_ang := rng.randf_range(0.0, TAU)
						cand = tpts[tidx] + Vector2(cos(off_ang), sin(off_ang)) * rng.randf_range(40.0, 120.0)
			"c123_wreck":
				if not stations.is_empty() and attempt < 20:
					var st = stations[rng.randi_range(0, stations.size() - 1)]
					if st is Dictionary:
						var sp: Vector2 = st.get("pos", Vector2(float(st.get("x", map_w * 0.5)), float(st.get("y", map_h * 0.5))))
						var off_ang2 := rng.randf_range(0.0, TAU)
						cand = sp + Vector2(cos(off_ang2), sin(off_ang2)) * rng.randf_range(260.0, 420.0)
		cand = _clamp_to_map(cand, map_w, map_h)
		if cand.distance_to(landing_pos) < 180.0:
			continue
		if _is_clear(cand, water_bodies, obstacles, placed, 220.0 if attempt < 20 else 80.0):
			return cand
	# Deterministic fallback
	return _clamp_to_map(Vector2(
		rng.randf_range(BOUND_PAD + 120.0, map_w - BOUND_PAD - 120.0),
		rng.randf_range(BOUND_PAD + 120.0, map_h - BOUND_PAD - 120.0)
	), map_w, map_h)


const SITE_ART:Dictionary={
	"huey_wreck":preload("res://assets/missions/trophy_sites/huey_wreck.png"),
	"c123_wreck":preload("res://assets/missions/trophy_sites/c123_wreck.png"),
	"sampan":preload("res://assets/missions/trophy_sites/sampan.png"),
	"tree_hollow":preload("res://assets/missions/trophy_sites/tree_hollow.png"),
	"mia_body":preload("res://assets/missions/trophy_sites/mia_body.png")
}
const SITE_WIDTH:Dictionary={"huey_wreck":108.0,"c123_wreck":120.0,"sampan":72.0,"tree_hollow":48.0,"mia_body":48.0}

static func build_site_visual(site: Dictionary) -> Node2D:
	var root := Node2D.new()
	var kind: String = str(site.get("kind", "mia_body"))
	root.name = "TrophySite_%s" % str(site.get("id", kind))
	root.position = site.get("pos", Vector2.ZERO)
	root.z_index = 1
	# All five reuse the native game art and its perspective. Only the
	# presentation changes: the site root and each trophy position stay put.
	var sprite:=Sprite2D.new()
	sprite.name="SiteArt"
	sprite.texture=SITE_ART.get(kind,SITE_ART["mia_body"])
	sprite.scale=Vector2.ONE*(float(SITE_WIDTH.get(kind,48.0))/float(sprite.texture.get_width()))
	# Keep the collectible at its existing +14 ground offset, in front of the artwork.
	sprite.position=Vector2(0,-sprite.texture.get_height()*sprite.scale.y*.28)
	root.add_child(sprite)
	GameGroundShadow.attach(root,sprite,"log" if kind=="tree_hollow" or kind=="mia_body" or kind=="sampan" else "jeep",-3)
	return root
