extends Node

const RiverGenerator = preload("res://world/missions/river_generator.gd")


func _ready() -> void:
	var plan_a: Dictionary = MissionGenerator.generate(777, 1)
	var plan_b: Dictionary = MissionGenerator.generate(777, 1)

	var ponds_a: Array = plan_a.get("ponds", [])
	var ponds_b: Array = plan_b.get("ponds", [])

	if ponds_a.size() < 2:
		_fail("Expected at least 2 ponds, got %d" % ponds_a.size())
		return
	if ponds_a.size() != ponds_b.size():
		_fail("Non-deterministic pond count: %d vs %d" % [ponds_a.size(), ponds_b.size()])
		return
	for i in range(ponds_a.size()):
		if ponds_a[i].get("pos") != ponds_b[i].get("pos"):
			_fail("Non-deterministic pond position at index %d" % i)
			return

	for pr in plan_a.get("props", []):
		var tex_path := str(pr.get("tex", ""))
		if tex_path.find("lobby_prop_pond.png") >= 0:
			_fail("Found legacy lobby_prop_pond.png in props")
			return

	var clearings: Array[Vector2] = [plan_a["landing_pos"], plan_a["extract_pos"]]
	for st in plan_a.get("stations", []):
		clearings.append(st["pos"])
	var rivers: Array = plan_a.get("rivers", [])

	for i in range(ponds_a.size()):
		var p: Dictionary = ponds_a[i]
		var pos: Vector2 = p.get("pos", Vector2.ZERO)
		var rad: float = float(p.get("radius", 120.0))
		for cc in clearings:
			if pos.distance_to(cc) < rad + 200.0:
				_fail("Pond %d too close to clearing: %.1f" % [i, pos.distance_to(cc)])
				return
		if RiverGenerator.is_in_river_corridor(rivers, pos, rad):
			_fail("Pond %d overlaps river corridor" % i)
			return

	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan_a)
	add_child(room)
	await get_tree().process_frame

	var ponds_node := room.get_node_or_null("Ponds")
	if ponds_node == null:
		_fail("Missing Ponds node in MissionStripRoom")
		return
	if ponds_node.get_child_count() < 2:
		_fail("Expected at least 2 rendered ponds, got %d" % ponds_node.get_child_count())
		return

	print("VERIFY_PONDS: PASS (ponds=%d)" % ponds_a.size())
	get_tree().quit(0)


func _fail(msg: String) -> void:
	push_error("VERIFY_PONDS FAIL: " + msg)
	get_tree().quit(1)
