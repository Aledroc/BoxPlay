extends Node
## Real ENet peers transporting the existing authoritative mission snapshot
## encoder/receiver in an isolated visual-only harness. The actual operation
## scene is instantiated; operation actions/effects and weapon paths are idle.
const SCENE := preload("res://world/missions/mission_world.tscn")
const PORT := 18197
var host := true
var late := false
var transport: SceneMultiplayer
var mission: MissionWorld
var baseline := Vector2.ONE
var baseline_rect := Rect2()
var stage := 0
var hello := {}
var received := {}
var failure := 0
var start_ms := 0

func _ready() -> void:
	host = "--client" not in OS.get_cmdline_user_args()
	late = "--late" in OS.get_cmdline_user_args()
	call_deferred("start")

func ck(ok: bool, label: String) -> void:
	print("MODIFIER_NET ", "host" if host else ("late" if late else "client"), " ", label," = ",ok)
	if not ok: failure += 1

func settle() -> void:
	for i in 240: mission._update_elevation(1.0/60.0)

func start() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280,720)
	add_child(vp)
	mission = SCENE.instantiate() as MissionWorld
	mission.mission_seed = 777
	vp.add_child(mission)
	mission.set_process(false)
	mission.set_physics_process(false)
	mission.phase = "station"
	mission._intro_camera_active = false
	var actor := mission._get_local_player()
	actor.set_process(false)
	actor.set_physics_process(false)
	actor.airlift_active = false
	actor.input_locked = false
	actor.is_dead = false
	mission._active_modifier_ids.clear()
	mission._active_modifiers.clear()
	settle()
	baseline = mission.camera.zoom
	baseline_rect = mission.get_camera_world_rect()
	# Isolated SceneMultiplayer below this test node; don't join the global
	# game's control channel or invoke actions. Packets still travel over
	# genuine separate ENet processes.
	transport = SceneMultiplayer.new()
	get_tree().set_multiplayer(transport,get_path())
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(PORT,2,1) if host else peer.create_client("127.0.0.1",PORT,1)
	if result != OK:
		ck(false,"ENet start error %s"%error_string(result))
		get_tree().quit(2)
		return
	transport.multiplayer_peer = peer
	if not host:
		transport.connected_to_server.connect(func(): client_hello.rpc_id(1,late))
	start_ms = Time.get_ticks_msec()
	print("MODIFIER_NET_START ", "host" if host else ("late" if late else "client"))

func _process(_delta: float) -> void:
	if start_ms > 0 and Time.get_ticks_msec()-start_ms > 90000:
		push_error("visual ENet timeout")
		get_tree().quit(2)

func capture() -> Dictionary:
	mission._publish_mission_state(null)
	return mission.mission_state.duplicate(true)

@rpc("any_peer","call_remote","reliable")
func client_hello(joining_late: bool) -> void:
	if not host:return
	var id := transport.get_remote_sender_id()
	hello[id] = joining_late
	if stage == 0:
		stage = 1
		mission._active_modifier_ids.assign(["monsoon"])
		mission._active_modifiers.assign(["Муссон"])
		settle()
		ck(mission.camera.zoom.is_equal_approx(baseline/0.65),"local active crop")
		ck(mission.get_camera_world_rect().is_equal_approx(baseline_rect),"local baseline rect unchanged")
	receive_visual_state.rpc_id(id,capture(),1)

@rpc("authority","call_remote","reliable")
func receive_visual_state(snapshot: Dictionary, state_stage: int) -> void:
	if host:return
	var previous_factor := mission._visibility_zoom_factor
	mission._on_mission_state_received(snapshot)
	mission._update_elevation(1.0/60.0)
	var first_factor := mission._visibility_zoom_factor
	settle()
	var desired := baseline/0.65 if state_stage==1 else baseline
	var active := mission.is_modifier_active("monsoon")
	var step_ok := (first_factor>1.0 and first_factor<1.0/0.65) if state_stage==1 else (first_factor>1.0 and first_factor<previous_factor)
	ck(step_ok,"smooth transition stage %s"%state_stage)
	ck(mission.camera.zoom.is_equal_approx(desired) and active==(state_stage==1), "same confirmed crop stage %s"%state_stage)
	ck(mission.get_camera_world_rect().is_equal_approx(baseline_rect),"unchanged logical rectangle")
	peer_visual_ack.rpc_id(1,state_stage, failure == 0, mission._visibility_zoom_factor)

@rpc("any_peer","call_remote","reliable")
func peer_visual_ack(state_stage: int, ok: bool, factor: float) -> void:
	if not host:return
	var id := transport.get_remote_sender_id()
	received[id] = state_stage
	ck(ok and is_equal_approx(factor,1.0/0.65 if state_stage==1 else 1.0),"remote stage %s late=%s"%[state_stage,hello.get(id,false)])
	if state_stage == 1 and hello.size()==1:
		print("MODIFIER_NET_FIRST_ACTIVE")
	if stage==1 and hello.size()==2 and received.size()==2 and not received.values().has(2):
		stage = 2
		mission._active_modifier_ids.clear()
		mission._active_modifiers.clear()
		settle()
		ck(mission.camera.zoom.is_equal_approx(baseline),"local zoom restored")
		var snapshot := capture()
		for participant in hello:receive_visual_state.rpc_id(int(participant),snapshot,2)
	elif stage==2 and received.size()==2 and not received.values().has(1):
		for participant in hello:
			complete_visual_test.rpc_id(int(participant))
		print("MODIFIER_NET_RESULT host failure=",failure)
		await get_tree().create_timer(0.7).timeout
		get_tree().quit(1 if failure else 0)

@rpc("authority","call_remote","reliable")
func complete_visual_test() -> void:
	print("MODIFIER_NET_RESULT ", "late" if late else "client"," failure=",failure)
	get_tree().quit(1 if failure else 0)
