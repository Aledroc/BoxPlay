extends Node
## Isolated local ENet test: two actual Godot scene instances have opposite
## screen gestures for the same two decorative entity positions. No action
## RPC, world state mutation, weapon function or gameplay is involved.
const MISSION := preload("res://world/missions/mission_world.tscn")
const PORT := 18196
var host := true
var transport: SceneMultiplayer
var own_result := {}
var begin := 0

func _ready() -> void:call_deferred("start")

func sample() -> Dictionary:
	var vp := SubViewport.new();vp.size=Vector2i(1280,720);add_child(vp)
	var world := MISSION.instantiate() as MissionWorld
	vp.add_child(world)
	world.set_process(false);world.set_physics_process(false)
	var actor:=world._get_local_player()
	actor.set_process(false);actor.set_physics_process(false)
	var display=world._hud.get_node("FocusVignette")
	display.set_process(false)
	var a:=CreatureBase.new();var b:=CreatureBase.new();var side:=CreatureBase.new();var nearby:=CreatureBase.new();var prop:=Node2D.new()
	for item in [a,b,side,nearby,prop]:
		world.entities.add_child(item);item.set_process(false);item.set_physics_process(false)
	var original:=Color(0.7,0.8,0.6,0.65)
	a.modulate=original;b.modulate=original
	var origin:=actor.get_global_transform_with_canvas().origin
	var inverse:=world.entities.get_global_transform_with_canvas().affine_inverse()
	a.position=inverse*(origin+Vector2(-210,0));b.position=inverse*(origin+Vector2(210,0))
	side.position=inverse*(origin+Vector2(0,-210));nearby.position=inverse*(origin+Vector2(0,45));prop.position=inverse*(origin+Vector2(0,210))
	display._local_actor=actor
	display._update_pointer_visual(0.05,origin+Vector2(100.0 if host else -100.0,0),vp.size,origin)
	display._step(0.20,true,true)
	display._update_entity_presentation(0.20)
	var left_alpha:=float(display._presentation_alpha.get(a,1.0))
	var right_alpha:=float(display._presentation_alpha.get(b,1.0))
	var side_alpha:=float(display._presentation_alpha.get(side,1.0))
	var nearby_alpha:=float(display._presentation_alpha.get(nearby,1.0))
	var props_same:bool=a.visible and b.visible and side.visible and not display._presentation_alpha.has(prop) and not display._presentation_alpha.has(actor) and a.modulate.is_equal_approx(original) and b.modulate.is_equal_approx(original)
	display._step(0.20,false,true)
	display._update_entity_presentation(0.20)
	var restored:bool=display._presentation_alpha.is_empty() and a.modulate.is_equal_approx(original) and b.modulate.is_equal_approx(original)
	return {"left":left_alpha,"right":right_alpha,"side":side_alpha,"nearby":nearby_alpha,"props_same":props_same,"restored":restored}

func start() -> void:
	host="--client" not in OS.get_cmdline_user_args()
	own_result=sample()
	transport=SceneMultiplayer.new()
	get_tree().set_multiplayer(transport,get_path())
	var peer:=ENetMultiplayerPeer.new()
	var result:=peer.create_server(PORT,1,1) if host else peer.create_client("127.0.0.1",PORT,1)
	if result != OK:
		print("FOCUS_NET_ERROR ",error_string(result));get_tree().quit(2);return
	transport.multiplayer_peer=peer
	if not host:transport.connected_to_server.connect(func():local_result.rpc_id(1,own_result))
	begin=Time.get_ticks_msec()
	print("FOCUS_NET_START ", "host" if host else "client", " ",own_result)

func _process(_delta:float)->void:
	if begin>0 and Time.get_ticks_msec()-begin>70000:
		push_error("visual ENet timeout");get_tree().quit(2)

@rpc("any_peer","call_remote","reliable")
func local_result(other:Dictionary)->void:
	if not host:return
	var ok:=float(own_result.left)<0.001 and float(own_result.right)>0.999 and float(other.left)>0.999 and float(other.right)<0.001 and float(own_result.side)<0.001 and float(other.side)<0.001 and float(own_result.nearby)>0.999 and float(other.nearby)>0.999 and bool(own_result.props_same) and bool(other.props_same) and bool(own_result.restored) and bool(other.restored)
	print("FOCUS_NET_RESULT host independent_opposite_local_views=",ok," remote=",other)
	finish_proof.rpc_id(transport.get_remote_sender_id(),ok)
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)

@rpc("authority","call_remote","reliable")
func finish_proof(ok:bool)->void:
	print("FOCUS_NET_RESULT client independent_opposite_local_views=",ok," own=",own_result)
	get_tree().quit(0 if ok else 1)
