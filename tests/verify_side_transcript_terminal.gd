extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func key(world:MissionWorld,k:int)->void:
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true
	if k==KEY_E:world._input(e)
	else:world._unhandled_input(e)
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		if "side_jammer" in MissionGenerator.generate_summary(seed,2).side_types:seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	await get_tree().create_timer(.25).timeout
	await get_tree().physics_frame;await get_tree().physics_frame
	var job:RefCounted
	for j in world.side_jobs:
		if j.id=="side_jammer":job=j;break
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	var attempts:=0
	while not job.ready and attempts<30:
		job.tick(.5);attempts+=1;await get_tree().physics_frame
	if not job.ready:get_tree().quit(1);return
	p.global_position=job.zone;job.tick(3.1)
	var gate:bool=is_zero_approx(job.elapsed) and not job.markers[0].visible and job.field_terminal_offer().is_empty()
	key(world,KEY_E)
	var started:bool=bool(job.state.get("transcript_terminal_started",false)) and not p.input_locked
	p.global_position+=Vector2(120,120);job.tick(2.1)
	var a:bool=gate and started and job.stage==1 and job.note.visible and job.markers[0].visible
	# Take record #3 first, drop it using the actual G cargo input, then
	# retrieve it; the other two remain independently available.
	p.global_position=job.points[2];job.tick(4.)
	var passive:bool=job.ownership==[0,0,0] and not p.carrying_cargo
	key(world,KEY_E)
	var picked:bool=job.ownership[2]==p.player_index and p.carrying_cargo and p.cargo_texture==job.record_art(2) and not job.markers[2].visible and job.cursor==0
	var old_pos:Vector2=p.global_position
	key(world,KEY_G)
	var dropped:bool=job.ownership[2]==0 and not p.carrying_cargo and job.markers[2].visible and job.points[2].distance_to(old_pos)<50.
	p.global_position=job.points[2];key(world,KEY_E)
	p.global_position=job.zone;job.tick(.1)
	var delivered:bool=job.ownership[2]==job.DELIVERED and not p.carrying_cargo and job.markers[2].visible and job.cursor==1
	for i in [0,1]:
		p.global_position=job.points[i];key(world,KEY_E)
		p.global_position=job.zone;job.tick(.1)
	var b:bool=passive and picked and dropped and delivered and job.stage==2 and job.cursor==3 and world._side_bonus()==0
	if not b:print("SIDE_TRANSCRIPT physical state=",job.ownership," passive=",passive," picked=",picked," dropped=",dropped," delivered=",delivered);get_tree().quit(1);return
	p.global_position=job.zone;job.tick(3.1)
	var pending:bool=job.stage==2 and is_zero_approx(job.elapsed)
	key(world,KEY_E)
	var panel:Control=world._field_terminal
	if not is_instance_valid(panel) or not panel.visible:get_tree().quit(1);return
	var arcade:bool=panel.puzzle.kind=="arcade"
	var first:int=panel.puzzle.target[0]
	panel.puzzle.lane=(first+1)%3;panel._process(2.6)
	var rejected:bool=panel.puzzle.values[0]==-1
	while int(panel.puzzle.lane)<first:panel.command("down")
	while int(panel.puzzle.lane)>first:panel.command("up")
	panel._process(2.6)
	var automatic:bool=panel.puzzle.values[0]==first
	panel.command("left")
	for v in panel.puzzle.target.slice(1):
		while int(panel.puzzle.lane)<int(v):panel.command("down")
		while int(panel.puzzle.lane)>int(v):panel.command("up")
		panel.command("confirm")
	p.global_position+=Vector2(120,120);world._tick_side_objectives(3.1)
	var c:bool=arcade and rejected and automatic and pending and job.done and world._side_bonus()>=job.bonus_xp and not p.input_locked and not world._finished
	print("SIDE_TRANSCRIPT_TERMINAL physical_entry=",a," independent_carry_drop=",b," receipt_process=",c)
	world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
