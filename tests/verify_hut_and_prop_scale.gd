extends Node

const SEEDS: Array[int] = [101, 202, 303, 404, 505, 606, 707, 808]
const TRACKED_KINDS: Array[String] = ["hut", "bush", "bamboo_clump", "rock", "palm"]

func _ready() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var errors: Array[String] = []
	var total_huts := 0
	var size_stats: Dictionary = {}
	for k in TRACKED_KINDS:
		size_stats[k] = {"count": 0, "min_w": INF, "max_w": 0.0, "min_h": INF, "max_h": 0.0}

	var first_plan: Dictionary = {}
	for s in SEEDS:
		var plan := MissionGenerator.generate(s, 0)
		if first_plan.is_empty():
			first_plan = plan
		var hut_props: Array = []
		var hut_cols: Array = []
		for pr in plan.get("props", []):
			var kind := str(pr.get("kind", ""))
			if kind == "hut":
				hut_props.append(pr)
				total_huts += 1
				var rot := float(pr.get("rot", 0.0))
				if absf(rot) >= 0.0001:
					errors.append("seed %d hut prop rot=%f" % [s, rot])
			if size_stats.has(kind):
				_record_prop_size(size_stats[kind], pr)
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

	# Build one MissionStripRoom to check rendered Sprite2D and CollisionShape2D rotations
	var room := MissionStripRoom.new()
	room.configure_from_plan(first_plan)
	add_child(room)
	await get_tree().process_frame

	var hut_sprites := 0
	var hut_shapes := 0
	for n in _all_descendants(room):
		if n is Sprite2D:
			var spr := n as Sprite2D
			if spr.texture and "approved_hut" in spr.texture.resource_path:
				hut_sprites += 1
				if absf(spr.rotation) >= 0.0001:
					errors.append("rendered hut Sprite2D rot=%f" % spr.rotation)
		elif n is CollisionShape2D:
			var cs := n as CollisionShape2D
			if cs.has_meta("kind") and str(cs.get_meta("kind")) == "hut":
				hut_shapes += 1
				if absf(cs.rotation) >= 0.0001:
					errors.append("rendered hut CollisionShape2D rot=%f" % cs.rotation)

	print("=== HUT & PROP SCALE AUDIT ===")
	print("Seeds tested: %d | Total huts: %d | Rendered hut sprites (seed %d): %d | Hut shapes with meta: %d" % [SEEDS.size(), total_huts, SEEDS[0], hut_sprites, hut_shapes])
	var player_ref := _measure_player_height()
	print("Player reference height: %.1f px" % player_ref)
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

func _measure_player_height() -> float:
	var ps := load("res://entities/player.tscn") as PackedScene
	if not ps:
		return 64.0
	var p := ps.instantiate() as Node2D
	if not p:
		return 64.0
	add_child(p)
	var h := 64.0
	var col := p.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col and col.shape is CapsuleShape2D:
		h = (col.shape as CapsuleShape2D).height
	elif col and col.shape is CircleShape2D:
		h = (col.shape as CircleShape2D).radius * 2.0
	p.queue_free()
	return h

func _all_descendants(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	for c in node.get_children():
		out.append(c)
		out.append_array(_all_descendants(c))
	return out
