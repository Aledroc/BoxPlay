extends Node2D


func _ready() -> void:
	var world := preload("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
	world.mission_seed = 4242
	world.difficulty_index = 5
	add_child(world)
	world.set_process(false)
	world.set_physics_process(false)
	var plan := world.plan
	print("Plateaus: ",plan.plateaus.size())
	if plan.plateaus.is_empty():
		get_tree().quit(1)
		return
	var room := world.current_room as MissionStripRoom
	var camera := world.camera
	world.phase = "station"
	world._intro_camera_active = false
	var actor := world._get_local_player()
	var initial := camera.zoom
	camera.position = plan.plateaus[0].pos
	camera.make_current()
	camera.reset_smoothing()
	camera.force_update_scroll()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 13
	query.shape = shape
	query.collision_mask = 1
	var passed: bool = plan.plateaus.size() >= 2 and plan.plateaus[-1].basin
	for hill in plan.plateaus:
		var center: Vector2 = hill.pos
		var axis := Vector2.from_angle(hill.angle)
		var length: float = hill.half.x
		for i in range(-int(length)-75,int(length)+76,6):
			query.transform = Transform2D(0,center + axis*i)
			if not space.intersect_shape(query,1).is_empty():
				print("Blocked approach ",center," at ",i)
				passed = false
				break
		for side in [-1,1]:
			var lip: Vector2 = center + axis*length*float(side)
			var slope := absf(room.elevation_at(lip))
			passed = passed and slope > 0 and slope < 1 and room.elevation_at(lip+axis*80*float(side)) == 0
		query.transform = Transform2D(0,hill.walls[2].pos)
		passed = passed and room.elevation_at(center) == (-1 if hill.basin else 1) and not space.intersect_shape(query,1).is_empty()
		print("Ridge ",center," height ",room.elevation_at(center)," angle ",hill.angle)
		actor.global_position = center
		world._update_elevation(2.0)
		passed = passed and camera.zoom.is_equal_approx(initial if hill.basin else initial/1.2)
		actor.global_position = plan.landing_pos
		world._update_elevation(2.0)
		passed = passed and camera.zoom.is_equal_approx(initial)
	if "--preview" in OS.get_cmdline_user_args():
		world._hud.hide()
		for hill in [plan.plateaus[0],plan.plateaus[-1]]:
			camera.position = hill.pos
			camera.reset_smoothing()
			camera.force_update_scroll()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var preview := get_viewport().get_texture().get_image()
			preview.resize(800, int(800.0 * preview.get_height() / preview.get_width()))
			preview.save_png("../BlackLotus-basin.png" if hill.basin else "../BlackLotus-height.png")
	print("High ground pass: ",passed)
	get_tree().quit(0 if passed else 1)
