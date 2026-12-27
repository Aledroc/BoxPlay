extends Node
## Release regression guard for actual solo scene generation and insertion.
var cases:=[Vector2i(777,0),Vector2i(22,4),Vector2i(431,9)]
var errors:=0
func frames(n:int=1)->void:
	for i in n:await get_tree().process_frame
func _ready()->void:_run.call_deferred()
func _run()->void:
	get_tree().current_scene=null
	for c in cases:
		var mission:MissionWorld=load("res://world/missions/mission_world.tscn").instantiate()
		mission.mission_seed=c.x;mission.difficulty_index=c.y
		add_child(mission);await frames(3)
		print("LANDING_LIVE seed=",c.x," level=",c.y+1," phase=",mission.phase," actors=",mission.players.size()," main=",mission.objectives.size()," optional=",mission.side_jobs.size())
		var suspended:=false
		var began:=Time.get_ticks_msec()
		while Time.get_ticks_msec()-began<45000 and mission.phase=="landing":
			var actor:=mission._get_local_player()
			if is_instance_valid(actor) and actor.airlift_active and actor.visible:suspended=true
			await get_tree().process_frame
		await get_tree().create_timer(1.1).timeout
		var p:=mission._get_local_player()
		var ok:=suspended and mission.phase=="station" and is_instance_valid(p) and not p.airlift_active and not p.input_locked and mission._intro_hud_alpha>=.99
		print("LANDING_RESULT seed=",c.x," phase=",mission.phase," suspended=",suspended," HUD=",mission._intro_hud_alpha," success=",ok)
		if not ok:errors+=1
		mission.queue_free();await frames(5)
	print("LANDING_REGRESSION_RESULT failures=",errors);get_tree().quit(1 if errors else 0)
