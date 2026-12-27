extends Node
## Only non-weapon fictional paper preservation and receipt. No final-device test.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("DEPOT_ARCHIVE ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [1,2,3,7,9,13,22,31,55,404,9876,777,4242]:
		var plan:=MissionGenerator.generate(seed,2)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="demolition":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"generated real archive preparation quest")
	if seed_value<0:get_tree().quit(1);return
	print("DEPOT_ARCHIVE_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2;world.field_terminals_enabled=false
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="demolition":obj=task;break
	check(obj!=null and is_instance_valid(obj.station_prop),"actual objective")
	if obj==null:get_tree().quit(1);return
	var folio:Sprite2D=obj._stage_props[1]
	check(is_instance_valid(folio) and not folio.visible and folio.texture.resource_path.ends_with("depot_archive_folio.svg"),"future harmless folio starts hidden")
	var p:=world._get_local_player();p.global_position=obj.zone;world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0,"archive preparation starts")
	var chest:Sprite2D=obj.checkpoint_prop
	check(chest.texture.resource_path.ends_with("depot_archive_closed.svg") and chest.has_node("ArchiveSealVisual"),"actual closed native archive scene")
	var visual:Node=chest.get_node("ArchiveSealVisual");var previous:float=visual.phase;visual._process(.5)
	check(visual.phase!=previous,"purely decorative acknowledgement animation")
	p.global_position=obj.checkpoint;obj.tick(5.0)
	p.global_position=obj.checkpoint+Vector2(120,120);obj.tick(4.0)
	check(is_equal_approx(obj.stage_time,5.0) and not folio.visible,"partial archive check retained, folio remains hidden")
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	p.global_position=obj.checkpoint;obj.tick(19.1)
	check(obj.stage==1 and obj.state.archive_secured and folio.visible and chest.texture.resource_path.ends_with("depot_archive_open.svg"),"confirmed archive reveals harmless paper")
	p.global_position=folio.global_position;obj.tick(.1)
	check(p.carrying_cargo and p.cargo_texture.resource_path.ends_with("depot_archive_folio.svg") and not folio.visible,"actual folio pickup")
	p.global_position=obj.dropoff;obj.tick(.1)
	check(obj.stage==2 and obj.state.archive_received and not p.carrying_cargo and folio.visible and folio.get_parent()==obj.station_prop,"archive received and shown separately")
	var desk:Sprite2D=obj.checkpoint_prop
	check(desk.texture.resource_path.ends_with("depot_receipt_idle.svg") and desk.has_node("ArchiveSealVisual"),"real receipt desk artwork")
	p.global_position=obj.checkpoint;obj.tick(5.0)
	p.global_position=obj.checkpoint+Vector2(120,120);obj.tick(4.0)
	check(is_equal_approx(obj.stage_time,5.0) and not obj.state.get("archive_verified",false),"receipt check pauses when away")
	p.global_position=obj.checkpoint;obj.tick(18.1)
	check(obj.stage==3 and obj.state.archive_verified and desk.texture.resource_path.ends_with("depot_receipt_checked.svg") and not obj.done,"verified receipt reaches existing final stage; stop before its actions")
	print("DEPOT_ARCHIVE_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
