extends Node

# Run one host and one --client. Simulate a slow transition from a long lobby.
var client := false
var started := false
var world: MissionWorld
var elapsed := 0.0
var seq := 0
var origin := Vector2.ZERO
var enemy: ZombieEntity
var hp := 0.0
var moved := false

func _ready() -> void:
	client = "--client" in OS.get_cmdline_user_args()
	get_tree().current_scene = null
	var nm := get_node("/root/NetworkManager")
	var result: int = nm.join_game("127.0.0.1",17982) if client else nm.host_game(17982)
	if result != OK:
		get_tree().quit(1)

func _process(delta: float) -> void:
	if Time.get_ticks_msec() > 90000:
		push_error("LAN movement timed out")
		get_tree().quit(1)
		return
	var nm := get_node("/root/NetworkManager")
	if client and elapsed > 0.0 and nm.get_connected_peer_count() == 0:
		get_tree().quit()
		return
	if not client and not started and nm.players_info.size() == 2:
		started = true
		nm.start_operation(2,2,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world = get_tree().current_scene as MissionWorld
		if not world:
			return
		if client:
			world.set_physics_process(false)
		else:
			world._on_client_input_received(multiplayer.get_peers()[0], {"seq":90000})
	if world.phase == "landing":
		return
	elapsed += delta
	if client:
		if seq == 0:
			nm.send_client_input({"lobby":true,"seq":95000})
		seq += 1
		nm.send_client_input({"move":Vector2.RIGHT if elapsed < 0.55 else Vector2.ZERO,"aim":Vector2.RIGHT,"fire":elapsed > 1.0,"seq":seq})
		if elapsed > 5.0:
			get_tree().quit()
		return
	var actor := world._get_player_by_index(2)
	if origin == Vector2.ZERO:
		origin = actor.global_position
	moved = moved or actor.global_position.distance_to(origin) > 5.0
	if hp == 0.0 and elapsed > 0.7:
		enemy = world.spawn_zombie(actor.global_position + Vector2(95,0))
		hp = enemy.health
	if elapsed > 4.0:
		var hit := hp > 0 and (not is_instance_valid(enemy) or enemy.health < hp)
		print("LAN_MOTION moved=",moved," damage=",hit," seq=",actor.remote_input_seq)
		get_tree().quit(0 if moved and hit and actor.remote_input_seq < 90000 else 1)
