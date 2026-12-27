extends Node
## One startup check: existing practice props instantiate from their scene.
const LOBBY:=preload("res://world/lobby_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var lobby:=LOBBY.instantiate() as LobbyWorld
	add_child(lobby);await get_tree().process_frame
	var valid:=true
	for item in lobby._range_barrels:
		valid=valid and is_instance_valid(item) and item.get_node_or_null("VisualRoot/Sprite2D")!=null
	print("LOBBY_RANGE_PROPS ",valid," count=",lobby._range_barrels.size())
	lobby.queue_free();await get_tree().process_frame
	get_tree().quit(0 if valid else 1)
