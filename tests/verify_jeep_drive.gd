extends Node2D

class ReplicaWorld extends MissionWorld:
	func _ready() -> void:
		entities = Node2D.new()
		add_child(entities)
		for index in 4:
			var actor := PlayerEntity.new()
			actor.player_index = index + 1
			players.append(actor)
			entities.add_child(actor)
		process_mode = Node.PROCESS_MODE_DISABLED

var failed := false

func check(ok: bool, label: String) -> void:
	print(label, " ", ok)
	failed = failed or not ok


func _ready() -> void:
	var jeep := JeepM151.new()
	jeep.position = Vector2(400, 450)
	add_child(jeep)
	var player := preload("res://entities/player.tscn").instantiate() as PlayerEntity
	add_child(player)
	player.position = jeep.position + Vector2(55, 0)
	await get_tree().physics_frame
	check(jeep.enter(player), "enter")
	var zombie := preload("res://entities/zombie.tscn").instantiate() as ZombieEntity
	add_child(zombie)
	zombie.position = Vector2(400, 295)
	zombie.set_physics_process(false)
	zombie.health = 500
	var hp := zombie.health
	var passengers := []
	for i in 3:
		var rider := PlayerEntity.new()
		rider.player_index = i + 2
		add_child(rider)
		passengers.append(rider)
		check(jeep.enter(rider), "seat %d" % (i + 2))
	check(jeep.riders.size() == 4 and null not in jeep.riders, "full cabin")
	player.is_remote_controlled = true
	var mirror := ReplicaWorld.new()
	add_child(mirror)
	mirror._apply_jeep_snapshot({"m151":[jeep.network_state()]})
	var echo_car: JeepM151 = mirror._replica_jeeps[jeep.get_instance_id()]
	check(echo_car.riders == mirror.players, "four seats replicated")
	echo_car.collision_layer = 0
	for i in 65:
		player.set_remote_input(Vector2.UP, Vector2.UP, false)
		await get_tree().physics_frame
	check(jeep.position.y < 345 and player.position.distance_to(jeep.position) < 6, "forward")
	check(jeep.health < jeep.max_health and zombie.health < hp, "both damaged")
	check(jeep.health >= jeep.max_health - 16.1, "single hit")
	zombie.queue_free()
	player.remote_move_vec = Vector2.ZERO
	var speed := jeep._current_speed
	await get_tree().physics_frame
	check(jeep._current_speed > 0 and jeep._current_speed < speed, "coast")
	for i in 44:
		player.set_remote_input(Vector2.DOWN, Vector2.DOWN, false)
		await get_tree().physics_frame
	check(jeep._current_speed < 0, "brake then reverse")
	var angle := jeep.rotation
	for i in 20:
		player.set_remote_input(Vector2(1,1), Vector2.DOWN, false)
		await get_tree().physics_frame
	check(jeep.rotation < angle, "reverse steering")
	player.remote_move_vec = Vector2.ZERO
	check(jeep.exit() == player and player.collision_layer == 2 and player.collision_mask == 7, "exit")
	check(jeep.driver == passengers[0], "driver handover")
	check(jeep.leave(passengers[2]) == passengers[2] and jeep.driver == passengers[0], "passenger exit")
	mirror._apply_jeep_snapshot({"m151":[jeep.network_state()]})
	check(echo_car.driver == mirror.players[1] and mirror.players[0].visible and mirror.players[3].visible, "replica seat change")
	mirror._apply_jeep_snapshot({"m151":[]})
	check(mirror.players[1].visible and mirror.players[2].visible, "replica removed")
	mirror.queue_free()
	jeep._empty()
	for rider in passengers:
		check(rider.visible and not rider.input_locked, "passenger restored")
		rider.queue_free()
	if "--preview" in OS.get_cmdline_user_args():
		jeep.queue_free()
		player.queue_free()
		get_window().content_scale_size = Vector2i(1600, 960)
		get_window().size = Vector2i(1600, 960)
		for effect in get_children():
			if effect is CanvasItem:
				effect.hide()
		RenderingServer.set_default_clear_color(Color("857854"))
		for i in 8:
			var car := JeepM151.new()
			add_child(car)
			car.scale = Vector2.ONE * 2.8
			car.position = Vector2(200 + (i % 4) * 400, 290 + (i / 4) * 440)
			var actor := preload("res://entities/player.tscn").instantiate() as PlayerEntity
			add_child(actor)
			car.rotation = i * PI / 4.0
			car.collision_layer = 0
			car.collision_mask = 0
			car.replica = true
			car.apply_replica([0, car.position, car.rotation, 0.0, car.max_health, [0,0,0,0], Vector2.ZERO], self)
			car.enter(actor)
			for k in 3:
				var rider := preload("res://entities/player.tscn").instantiate() as PlayerEntity
				rider.player_index = k + 2
				add_child(rider)
				car.enter(rider)
			car._sync_riders()
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("../jeep-drive.png")
	get_tree().quit(1 if failed else 0)
