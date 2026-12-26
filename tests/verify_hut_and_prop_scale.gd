extends Node

const SEEDS: Array[int] = [101, 202, 303, 404, 505, 606, 707, 808]
const TRACKED_KINDS: Array[String] = ["hut", "bush", "bamboo_clump", "rock", "palm", "log", "sandbags"]
const MAX_H_RATIO := {
	"bush": 1.30,
	"rock": 1.60,
	"hut": 2.85,
	"palm": 2.40,
}

func _ready() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var errors: Array[String] = []
	var total_huts := 0
	var prop_overlaps := 0
	var size_stats: Dictionary = {}
	for k in TRACKED_KINDS:
		size_stats[k] = {"count": 0, "min_w": INF, "max_w": 0.0, "min_h": INF, "max_h": 0.0}

	var player_ref := _measure_player_visual_height()
	var first_plan: Dictionary = {}
	for s in SEEDS:
		var plan := MissionGenerator.generate(s, 0)
		if first_plan.is_empty():
			first_plan = plan
		var props: Array = plan.get("props", [])
		var hut_props: Array = []
		var hut_cols: Array = []
		for pr in props:
			var kind := str(pr.get("kind", ""))
			if kind == "hut":
				hut_props.append(pr)
				total_huts += 1
				var rot := float(pr.get("rot", 0.0))
				if absf(rot) >= 0.0001:
					errors.append("seed %d hut prop rot=%f" % [s, rot])
			if size_stats.has(kind):
				_record_prop_size(size_stats[kind], pr)
		# Check prop-to-prop footprint overlaps
		for i in props.size():
			var pi: Vector2 = props[i].get("pos", Vector2.ZERO)
			var ri := _prop_footprint_radius(props[i])
			for j in range(i + 1, props.size()):
				var pj: Vector2 = props[j].get("pos", Vector2.ZERO)
				var rj := _prop_footprint_radius(props[j])
				if pi.distance_to(pj) < ri + rj:
					prop_overlaps += 1
					if prop_overlaps <= 5:
						errors.append("seed %d overlap %s vs %s dist=%.1f < %.1f" % [
							s, str(props[i].get("kind", "")), str(props[j].get("kind", "")),
							pi.distance_to(pj), ri + rj
						])
		for col in plan.get("obstacles", []):
			if str(col.get("kind", "")) == "hut":
				hut_cols.append(col)
				var crot := float(col.get("rot", 0.0))
				if absf(crot) >= 0.0001:
					errors.append("seed %d hut col rot=%f" % [s, crot])
				var pts: Array = col.get("pts", [])
				var hsz: Vector2 = col.get("size", Vector2.ZERO)
				if pts.size() != 4:
					errors.append("seed %d hut col pts.size=%d" % [s, pts.size()])
				else:
					for p in pts:
						var v := Vector2(p)
						if absf(absf(v.x) - hsz.x * 0.5) > 0.01 or absf(absf(v.y) - hsz.y * 0.5) > 0.01:
							errors.append("seed %d hut col non-axial pt=%s hsz=%s" % [s, str(v), str(hsz)])
		if hut_props.size() != hut_cols.size():
			errors.append("seed %d hut count mismatch props=%d cols=%d" % [s, hut_props.size(), hut_cols.size()])
		else:
			for i in hut_props.size():
				var ppos: Vector2 = hut_props[i].get("pos", Vector2.ZERO)
				var cpos: Vector2 = hut_cols[i].get("pos", Vector2.ZERO)
				if ppos.distance_to(cpos) > 0.01:
					errors.append("seed %d hut[%d] pos mismatch %s vs %s" % [s, i, str(ppos), str(cpos)])

	if total_huts == 0:
		errors.append("no huts generated across seeds")

	for k in MAX_H_RATIO.keys():
		var st: Dictionary = size_stats[k]
		if int(st["count"]) > 0:
			var ratio := float(st["max_h"]) / maxf(1.0, player_ref)
			if ratio > float(MAX_H_RATIO[k]):
				errors.append("prop %s max H/player=%.2fx exceeds %.2fx" % [k, ratio, float(MAX_H_RATIO[k])])

	# Build one MissionStripRoom to check Y-sorting, hut rotations, and z_index
	var room := MissionStripRoom.new()
	room.configure_from_plan(first_plan)
	add_child(room)
	await get_tree().process_frame

	if not room.y_sort_enabled:
		errors.append("MissionStripRoom.y_sort_enabled must be true")
	var props_root := room.get_node_or_null("Props") as Node2D
	if not is_instance_valid(props_root) or not props_root.y_sort_enabled:
		errors.append("MissionStripRoom/Props y_sort_enabled must be true")

	var hut_sprites := 0
	var bad_z := 0
	if is_instance_valid(props_root):
		for c in props_root.get_children():
			if c is Sprite2D:
				var spr := c as Sprite2D
				if spr.texture and "approved_hut" in spr.texture.resource_path:
					hut_sprites += 1
					if absf(spr.rotation) >= 0.0001:
						errors.append("rendered hut Sprite2D rot=%f" % spr.rotation)
				if spr.z_index != 0 and spr.z_index != 15:
					bad_z += 1
	if bad_z > 0:
		errors.append("Props contains %d sprites with unexpected z_index (expected 0 or 15)" % bad_z)

	# Check FoliageScatter does not overlap inside solid props
	var foliage_overlaps := 0
	var froot := room.get_node_or_null("Foliage")
	var first_props: Array = first_plan.get("props", [])
	if is_instance_valid(froot):
		for c in froot.get_children():
			if c is MultiMeshInstance2D and c.name.begins_with("Foliage_"):
				var mm := (c as MultiMeshInstance2D).multimesh
				if not mm:
					continue
				for i in mm.instance_count:
					var fp := mm.get_instance_transform_2d(i).origin
					for pr in first_props:
						var pp: Vector2 = pr.get("pos", Vector2.ZERO)
						var pr_r := _prop_footprint_radius(pr)
						if fp.distance_to(pp) < pr_r + 10.0:
							foliage_overlaps += 1
							break
	if foliage_overlaps > 0:
		errors.append("FoliageScatter has %d instances overlapping solid props" % foliage_overlaps)

	print("=== HUT & PROP SCALE + OVERLAP AUDIT ===")
	print("Seeds tested: %d | Total huts: %d | Rendered hut sprites (seed %d): %d | Prop overlaps: %d | Foliage overlaps: %d" % [
		SEEDS.size(), total_huts, SEEDS[0], hut_sprites, prop_overlaps, foliage_overlaps
	])
	print("Player visual reference height: %.1f px" % player_ref)
	for k in TRACKED_KINDS:
		var st: Dictionary = size_stats[k]
		if int(st["count"]) > 0:
			print("  %-14s count=%3d  W: %.1f..%.1f px  H: %.1f..%.1f px  (H/player: %.2fx..%.2fx)" % [
				k, int(st["count"]),
				float(st["min_w"]), float(st["max_w"]),
				float(st["min_h"]), float(st["max_h"]),
				float(st["min_h"]) / maxf(1.0, player_ref),
				float(st["max_h"]) / maxf(1.0, player_ref)
			])
		else:
			print("  %-14s count=  0" % k)

	if errors.is_empty():
		print("PASS verify_hut_and_prop_scale")
		get_tree().quit(0)
	else:
		for e in errors:
			printerr("FAIL: " + e)
		get_tree().quit(1)

func _prop_footprint_radius(pr: Dictionary) -> float:
	var kind := str(pr.get("kind", ""))
	if kind == "hut":
		return float(pr.get("target_w", 140.0)) * 0.50
	if kind == "log":
		return float(pr.get("target_w", 120.0)) * 0.46
	if kind == "sandbags":
		return 56.0
	return float(pr.get("target_w", 80.0)) * 0.50

func _record_prop_size(st: Dictionary, pr: Dictionary) -> void:
	var tex_path := str(pr.get("tex", ""))
	if tex_path.is_empty():
		return
	var tex := load(tex_path) as Texture2D
	if not tex:
		return
	var sz := Vector2(tex.get_width(), tex.get_height())
	if pr.has("region"):
		sz = (pr["region"] as Rect2).size
	var sc := float(pr.get("scale", 1.0))
	if pr.has("target_w"):
		sc = float(pr["target_w"]) / maxf(sz.x, 1.0)
	var w := sz.x * sc
	var h := sz.y * sc
	st["count"] = int(st["count"]) + 1
	st["min_w"] = minf(float(st["min_w"]), w)
	st["max_w"] = maxf(float(st["max_w"]), w)
	st["min_h"] = minf(float(st["min_h"]), h)
	st["max_h"] = maxf(float(st["max_h"]), h)

func _measure_player_visual_height() -> float:
	var ps := load("res://entities/player.tscn") as PackedScene
	if not ps:
		return 56.0
	var p := ps.instantiate() as Node2D
	if not p:
		return 56.0
	add_child(p)
	var h := 56.0
	var spr := p.get_node_or_null("VisualRoot/CharacterSprite") as AnimatedSprite2D
	if spr and spr.sprite_frames and spr.offset.y < 0.0:
		h = maxf(54.0, absf(spr.offset.y) + 2.0)
	p.queue_free()
	return h
