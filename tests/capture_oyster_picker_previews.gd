extends Node
## Generate menu thumbnails from actual private game-stage render targets.
func _ready()->void:_run.call_deferred()

func _capture(game:Control,id:String)->bool:
	for i in 12:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var view:SubViewport
	for child in game.stage.get_children():
		if child is SubViewport:view=child;break
	if not is_instance_valid(view):return false
	var img:=view.get_texture().get_image()
	if img.is_empty():return false
	# Frame the actual seating/table rather than the UI counters.
	img=img.get_region(Rect2i(52,0,1016,480))
	img.resize(508,240,Image.INTERPOLATE_LANCZOS)
	var ok:=img.save_png("res://assets/lobby/blue_oyster_runtime/previews/"+id+".png")==OK
	print("OYSTER_PREVIEW ",id," captured=",ok)
	game.queue_free();await get_tree().process_frame
	return ok

func _run()->void:
	var arm:Control=load("res://ui/oyster_duel.gd").new()
	arm.skin="rambo";arm.skins=["rambo","swat"];arm.shared=true
	add_child(arm);arm.start_round();arm.elapsed=3.;arm.goal=.2
	await get_tree().create_timer(1.3).timeout
	arm.stage.camera.zoom=Vector2.ONE*8.;arm.stage.camera.position=arm.stage.CENTER+Vector2(0,2)
	var a:=await _capture(arm,"arm")
	var delta:Control=load("res://ui/delta9_table.gd").new()
	delta.skin="rambo";delta.stage.skins=["rambo","swat"]
	add_child(delta);delta.stage.begin()
	var b:=await _capture(delta,"delta")
	var foam:Control=load("res://ui/oyster_party.gd").new()
	foam.mode="foam";foam.skin="rambo";foam.stage.skins=["rambo","swat"];foam.names=["РАМБО","СЧЁТЧИК"]
	add_child(foam)
	var foam_rule=preload("res://world/rooms/oyster_party_rules.gd").new("foam",2)
	foam_rule.advance(3.+2*foam_rule.POUR_SECONDS+.1)
	foam.sync(foam_rule.snapshot())
	await get_tree().create_timer(.6).timeout
	foam_rule.advance(1.2);foam.sync(foam_rule.snapshot())
	var c:=await _capture(foam,"foam")
	var fate:Control=load("res://ui/oyster_party.gd").new()
	fate.mode="fate";fate.skin="rambo";fate.stage.skins=["rambo","swat"];fate.names=["РАМБО","СЧЁТЧИК"]
	add_child(fate)
	var fate_rule=preload("res://world/rooms/oyster_party_rules.gd").new("fate",2)
	fate_rule.advance(4.)
	fate.sync(fate_rule.snapshot())
	# Capture an ordinary non-eliminating turn from the actual stage.
	fate_rule.seal=9
	fate_rule.act(0,0,0);fate.sync(fate_rule.snapshot())
	await get_tree().create_timer(.47).timeout
	var d:=await _capture(fate,"fate")
	get_tree().quit(0 if a and b and c and d else 1)
