extends Node
## Controlled run of the warehouse's stocktaking interaction in a real
## generated scene; the final game-state condition is tested with disposable
## virtual object removal, not a detonation, weapon or damage test.
const SCENE := preload("res://world/missions/mission_world.tscn")
var checks := 0
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	print("WAREHOUSE ", "PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func _run() -> void:
	var seed_value := -1
	for seed in [777, 3, 4242, 1, 5, 42, 17, 103, 99]:
		var plan := MissionGenerator.generate(seed, 2)
		for st in plan.get("stations", []):
			if str(st.get("objective", {}).get("mode", "")) == "destroy":
				seed_value = seed
				break
		if seed_value >= 0:
			break
	check(seed_value >= 0, "warehouse generated")
	if seed_value < 0:
		get_tree().quit(1)
		return
	print("WAREHOUSE_SEED ", seed_value)
	var world := SCENE.instantiate() as MissionWorld
	world.mission_seed = seed_value
	world.difficulty_index = 2
	world.field_terminals_enabled=false # prior interaction path retained for deferred multiplayer
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame
	world.set_process(false)
	world.phase = "station"
	var obj: MissionObjective = null
	for task in world.objectives:
		if task.mode == "destroy":
			obj = task
			break
	check(obj != null and is_instance_valid(obj.station_prop), "real warehouse station")
	if obj == null:
		get_tree().quit(1)
		return
	var player := world._get_local_player()
	for enemy in world.enemies():
		enemy.queue_free()
	await get_tree().process_frame
	world._update_warehouse_visuals()
	var art := obj.station_prop.get_node("WarehouseVisual")
	check(art.art.texture.resource_path.ends_with("warehouse_storage.png"), "approved wooden storage art")
	player.global_position = obj.zone
	world._tick_station(0.0)
	check(bool(obj.state.get("started")) and obj.stage == 0 and obj.cargo.size() == 1, "stage 1 activates and creates manifest")
	var early_points:Array=obj.state.inventory_points
	var early_per:=float(obj.route[1][3])/3.0
	check(early_points.size()==3,"all three stock labels available before manifest")
	player.global_position=early_points[2]
	obj.tick(early_per*.5)
	world._update_warehouse_visuals()
	art._process(1.0)
	check(obj.stage==0 and obj.cargo.size()==1 and is_equal_approx(float(obj.state.inventory_times[2]),early_per*.5),"inspection starts independently of courier")
	check(absf(art.audit-1.0/6.0)<.001,"physical ledger reflects partial early inspection")
	var early_ring:=false
	for ring in world._collect_objective_rings():
		if Vector2(ring.x,ring.y).distance_to(early_points[2])<.001 and absf(ring.w-.5)<.001:early_ring=true
	check(early_ring,"inspection ring visible while courier still pending")
	player.global_position=obj.zone
	obj.tick(1.0)
	check(is_equal_approx(float(obj.state.inventory_times[2]),early_per*.5),"early inspection pauses and preserves progress")
	var manifest: Sprite2D = obj.cargo[0].box
	check(manifest.texture.resource_path.ends_with("warehouse_manifest.svg"), "separate manifest artwork")
	player.global_position = manifest.global_position
	obj.tick(0.1)
	check(player.carrying_cargo and player.cargo_texture == manifest.texture, "real manifest pickup")
	player.global_position = obj.dropoff
	obj.tick(0.1)
	check(obj.stage == 1 and not player.carrying_cargo, "manifest delivered, stocktake begins")
	var points: Array = obj.state.inventory_points
	var tags: Array = obj.state.inventory_props
	var per := float(obj.route[1][3])/3.0
	check(points.size()==3 and tags.size()==3 and points[0].distance_to(points[1])>64 and points[0].distance_to(points[2])>64 and points[1].distance_to(points[2])>64, "three different inspection points")
	var valid := true
	for i in 3:
		valid = valid and world.is_spawn_pos_walkable(points[i]) and (tags[i] as Sprite2D).texture.resource_path.ends_with("warehouse_tag_open.svg")
	check(valid, "walkable points and visible unconfirmed tags")
	player.global_position = obj.zone
	obj.tick(1.0)
	check(is_equal_approx(obj.stage_time,per*.5), "outside all tags preserves earlier progress")
	for i in [2,0,1]:
		player.global_position = points[i]
		if i!=2:obj.tick(per*0.5)
		world._update_warehouse_visuals()
		var exact := false
		for ring in world._collect_objective_rings():
			if Vector2(ring.x,ring.y).distance_to(points[i])<0.001 and is_equal_approx(ring.z,32.0) and is_equal_approx(ring.w,0.5):
				exact=true
		check(exact and is_equal_approx(float(obj.state.inventory_times[i]),per*0.5), "tag %d independent half progress" % i)
		player.global_position = obj.zone
		obj.tick(1.0)
		check(is_equal_approx(float(obj.state.inventory_times[i]),per*0.5), "tag %d pause outside" % i)
		player.global_position = points[i]
		obj.tick(per*0.5)
		check((tags[i] as Sprite2D).texture.resource_path.ends_with("warehouse_tag_checked.svg"), "tag %d changes confirmed appearance" % i)
	check(obj.stage==2 and obj.state.inventory_confirmed==3, "all independent tags, arbitrary order 2,0,1")
	world._update_warehouse_visuals()
	art._process(1.0)
	check(art.audit==1.0 and art.target_audit==1.0, "ledger full")
	player.global_position=obj.zone
	obj.tick(float(obj.route[2][3])+0.1)
	await get_tree().process_frame
	world._update_warehouse_visuals()
	check(obj.stage==3 and art.finishing and is_instance_valid(obj.station_prop), "final game task begins, artwork remains")
	var removed:=0
	var groups: Array = obj.state.get("groups",[])
	check(not groups.is_empty(), "existing virtual goal objects preserved")
	for group in groups:
		for node in group:
			if is_instance_valid(node):
				node.queue_free()
		removed+=1
		await get_tree().process_frame
		obj.tick(0.1)
		world._update_warehouse_visuals()
		check(absf(art.target_result-float(removed)/groups.size())<0.001, "confirmed virtual-object completion %d/%d" % [removed,groups.size()])
	check(obj.done and not obj.failed and obj.progress_ratio()==1.0, "warehouse genuine state completion")
	print("WAREHOUSE_RESULT checks=", checks, " failures=", failures, " seed=", seed_value)
	world.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
