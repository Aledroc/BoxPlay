extends Node
## Verify independent fictional checkpoint states, paint and retained progress.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("CLEAR ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [1,2,3,7,9,13,22,31,55,404,9876,777,4242]:
		var plan:=MissionGenerator.generate(seed,2)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="clear":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"generated real checkpoint sector")
	if seed_value<0:get_tree().quit(1);return
	print("CLEAR_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	world.field_terminals_enabled=false # prior interaction path retained for deferred multiplayer
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="clear":obj=task;break
	check(obj!=null and is_instance_valid(obj.station_prop),"actual sector")
	if obj==null:get_tree().quit(1);return
	var points:Array=obj.state.survey_points;var posts:Array=obj.state.survey_posts
	check(points.size()==3 and posts.size()==3,"three distinct independent checkpoints")
	var layout:Array=[]
	for q in points:layout.append([q.x,q.y])
	print("CLEAR_LAYOUT ",JSON.stringify({"zone":[obj.zone.x,obj.zone.y],"points":layout,"ring_radius":78.0,"sprite_width":52.0}))
	var min_dist:=10000.0
	for i in 3:
		for j in range(i+1,3):min_dist=minf(min_dist,Vector2(points[i]).distance_to(points[j]))
	check(min_dist>156.0,"separate actual rings")
	var pulse:Node=posts[0].get_node("SectorSignalVisual");var previous:float=pulse.phase;pulse._process(.5)
	check(pulse.phase!=previous and posts[0].texture.resource_path.ends_with("sector_post_idle.svg"),"native artwork has animated signal")
	var player:=world._get_local_player()
	player.global_position=obj.zone;world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0,"real activation")
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	var peer:=world._spawn_player_for_slot(2)
	peer.set_physics_process(false)
	player.global_position=points[2]
	peer.global_position=points[1]
	obj.tick(5.0)
	check(is_equal_approx(float(obj.state.survey_times[2]),5.0) and is_equal_approx(float(obj.state.survey_times[1]),5.0) and obj.state.survey_times[0]==0.0,"two actual local operatives advance different markers")
	peer.global_position=points[2]
	obj.tick(2.0)
	check(is_equal_approx(float(obj.state.survey_times[2]),7.0) and obj.state.survey_times[1]==5.0,"same marker is not accelerated by two actors")
	world.players.erase(peer);peer.queue_free()
	await get_tree().process_frame
	player.global_position=points[2]+Vector2(180,180);obj.tick(4.0)
	check(is_equal_approx(float(obj.state.survey_times[2]),7.0) and is_equal_approx(float(obj.state.survey_times[1]),5.0),"leaving retains both partial checkpoints")
	# Fixture exercises a deliberately overlapping fallback without altering
	# generated terrain or the normal checkpoint placement algorithm.
	var original:Vector2=points[0]
	points[0]=Vector2(points[2])+Vector2(50,0)
	player.global_position=points[2]
	obj.tick(1.0)
	check(is_equal_approx(float(obj.state.survey_times[2]),8.0) and obj.state.survey_times[0]==0.0,"one operative in overlapping circles confirms only nearest")
	points[0]=original
	# Full timer can await the existing fictional confirmation condition.
	# In this fixture, inject only the timer state, not combat or damage.
	var saved_time:float=obj.state.survey_times[1]
	obj.state.survey_times[1]=obj.state.survey_durations[1]
	player.global_position=points[2]+Vector2(180,180);obj.tick(0.0)
	check(obj.state.survey_pending==1 and obj.instruction().contains("ждут подтверждения"),"filled timer accurately says awaiting confirmation")
	obj.state.survey_times[1]=saved_time

	for i in [2,0,1]:
		for enemy in world.enemies():enemy.queue_free()
		await get_tree().process_frame
		player.global_position=points[i];obj.tick(float(obj.state.survey_durations[i])+.1)
		check(bool(obj.state.survey_confirmed[i]) and posts[i].texture.resource_path.ends_with("sector_post_checked.svg"),"checkpoint %d confirmed out of order" % i)
		var active_ring:=false
		for r in world._collect_objective_rings():
			if Vector2(r.x,r.y).distance_to(points[i])<.01 and is_equal_approx(r.z,78.0):active_ring=true
		check(not active_ring,"completed individual checkpoint no longer marked")
	check(obj.state.survey_count==3 and obj.stage==1 and not obj.done,"three confirmations open existing final task")
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	player.global_position=obj.zone+Vector2(350,0);obj.tick(5.0)
	check(float(obj.state.get("defense",0.0))==0.0,"final timer pauses outside actual sector")
	player.global_position=obj.zone;obj.tick(14.1)
	check(obj.done and not obj.failed and obj.progress_ratio()==1.0,"existing final virtual condition completes")
	print("CLEAR_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
