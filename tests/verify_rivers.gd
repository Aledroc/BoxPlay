extends Node2D

const RiverGenerator = preload("res://world/missions/river_generator.gd")


func _ready() -> void:
	var clearings: Array[Vector2] = [Vector2(400.0, 400.0), Vector2(4400.0, 4400.0)]
	var noise_a := MapNoise.generate(777, 256)
	var noise_b := MapNoise.generate(777, 256)

	var rivers_a := RiverGenerator.generate(777, noise_a, clearings, 4800.0)
	var rivers_b := RiverGenerator.generate(777, noise_b, clearings, 4800.0)

	_assert_true(rivers_a.size() >= 1 and rivers_a.size() <= 2, "Expected 1-2 rivers, got %d" % rivers_a.size())
	_assert_true(rivers_a.size() == rivers_b.size(), "River count must be deterministic")

	if rivers_a.size() == 2:
		var r0_pts: PackedVector2Array = rivers_a[0].get("points", PackedVector2Array())
		var r1_pts: PackedVector2Array = rivers_a[1].get("points", PackedVector2Array())
		var min_dist := 999999.0
		for p0 in r0_pts:
			for p1 in r1_pts:
				min_dist = minf(min_dist, p0.distance_to(p1))
		_assert_true(min_dist > 200.0, "Two rivers must not intersect (min_dist=%.1f)" % min_dist)

	for i in range(rivers_a.size()):
		var pts_a: PackedVector2Array = rivers_a[i].get("points", PackedVector2Array())
		var pts_b: PackedVector2Array = rivers_b[i].get("points", PackedVector2Array())
		_assert_true(pts_a.size() >= 10, "River %d should have >= 10 points, got %d" % [i, pts_a.size()])
		_assert_true(pts_a.size() == pts_b.size(), "River %d point count must be deterministic" % i)
		_assert_true(pts_a[0].distance_to(pts_b[0]) < 0.001, "River %d start point must match" % i)

		var widths:PackedFloat32Array=rivers_a[i].get("widths",PackedFloat32Array())
		_assert_true(widths.size()==pts_a.size(),"Every channel point must have a width")
		_assert_true(widths[0]<widths[widths.size()-1]*.31,"Narrow inland source must widen into mouth")
		_assert_true(widths==rivers_b[i].get("widths"),"Width profile deterministic")
		var source:Vector2=rivers_a[i].source;var mouth:Vector2=rivers_a[i].mouth
		_assert_true(source.x>150.0 and source.y>150.0 and source.x<4650.0 and source.y<4650.0,"Source is inland")
		_assert_true(mouth.x>=4799.0 or mouth.y>=4799.0 or mouth.x<=1. or mouth.y<=1.,"Mouth exits map edge")
		var fords: Array = rivers_a[i].get("fords", [])
		_assert_true(fords.size() >= 1 and fords.size() <= 3, "River %d should have 1-3 fords, got %d" % [i, fords.size()])
		for f in fords:
			var fpos: Vector2 = f.get("pos", Vector2.ZERO)
			var nearest:=0
			for ni in range(pts_a.size()):
				if pts_a[ni].distance_squared_to(fpos)<pts_a[nearest].distance_squared_to(fpos):nearest=ni
			_assert_true(float(f.width)>=widths[nearest]+25.0,"Crossing spans local river width")
			_assert_true(RiverGenerator.is_in_ford(rivers_a, fpos), "Ford center must report is_in_ford=true")
			_assert_true(not RiverGenerator.is_in_deep_water(rivers_a, fpos, 0.0), "Ford center must not report deep water")

	var splat_before: Image = noise_a["splat"].duplicate()
	RiverGenerator.paint_rivers_to_splat(rivers_a, noise_a["splat"], 4800.0)
	var sample_pt: Vector2 = rivers_a[0]["points"][rivers_a[0]["points"].size() / 2]
	var sx := clampi(int(round(sample_pt.x / 4800.0 * 255.0)), 0, 255)
	var sy := clampi(int(round(sample_pt.y / 4800.0 * 255.0)), 0, 255)
	var a_after: float = noise_a["splat"].get_pixel(sx, sy).a
	var a_before: float = splat_before.get_pixel(sx, sy).a
	_assert_true(a_after >= a_before and a_after > 0.5, "River bank silt should be painted to splat alpha (got %.2f)" % a_after)

	var plan: Dictionary = MissionGenerator.generate(777, 1)
	_assert_true(plan.has("rivers") and plan["rivers"].size() >= 1, "MissionGenerator plan must include rivers")

	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan)
	add_child(room)
	await get_tree().process_frame

	var rivers_root := room.get_node_or_null("Rivers")
	_assert_true(rivers_root != null, "MissionStripRoom must create Rivers node")
	var line_count := 0
	var col_count := 0
	for child in rivers_root.get_children():
		if child is Line2D:
			line_count += 1
		elif child is StaticBody2D and child.is_in_group("river_water"):
			col_count += 1
	_assert_true(line_count >= 1, "Rivers node must contain water Line2D nodes")
	_assert_true(col_count >= 1, "Rivers node must contain deep water StaticBody2D colliders")

	# Actual generated collision and terrain area: the infected must be
	# able to use the same passable channel that the navmesh advertises.
	var river_body:=rivers_root.get_node("RiverColliders") as StaticBody2D
	var wading:=rivers_root.get_node("RiverWadeArea") as Area2D
	_assert_true((wading.collision_mask&4)!=0,"River slowdown sees infected")
	await get_tree().physics_frame
	var start:=Vector2.INF
	var goal:=Vector2.INF
	for river in plan.rivers:
		var points:PackedVector2Array=river.points
		for idx in range(3,points.size()-3):
			var at:=points[idx]
			if RiverGenerator.is_in_ford(plan.rivers,at) or RiverGenerator.width_at(river,idx)<40.:continue
			var normal:Vector2=(points[idx+1]-points[idx-1]).normalized().orthogonal()
			var reach:=RiverGenerator.width_at(river,idx)*.7+24.
			var a:=at-normal*reach;var b:=at+normal*reach
			if a.x<40. or a.x>4760. or a.y<40. or a.y>4760. or b.x<40. or b.x>4760. or b.y<40. or b.y>4760.:continue
			var q:=PhysicsRayQueryParameters2D.create(a,b,1,[river_body.get_rid()])
			if get_world_2d().direct_space_state.intersect_ray(q).is_empty():
				start=a;goal=b;break
		if start.is_finite():break
	_assert_true(start.is_finite(),"generated safe crossing sample")
	if not start.is_finite():return
	var zombie:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	zombie.position=start;add_child(zombie);zombie.set_physics_process(false)
	_assert_true(zombie.get_collision_exceptions().has(river_body),"infected bypasses solid water only")
	var slowed:=false
	for i in 420:
		await get_tree().physics_frame
		var distance:=zombie.global_position.distance_to(goal)
		if distance<8.:break
		slowed=slowed or zombie.terrain_mobility_mult()<=.26
		zombie.velocity=zombie.global_position.direction_to(goal)*130.*zombie.terrain_mobility_mult()
		zombie.move_and_slide()
	_assert_true(slowed,"actual infected slows during wade")
	_assert_true(zombie.global_position.distance_to(goal)<12.,"infected physically reaches opposite bank")
	zombie.queue_free()
	print("PASS: verify_rivers (rivers=%d, lines=%d, colliders=%d, crossing=true)" % [plan["rivers"].size(), line_count, col_count])
	get_tree().quit(0)


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		get_tree().quit(1)
