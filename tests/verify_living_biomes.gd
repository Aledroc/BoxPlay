extends Node
const Ecology:=preload("res://world/missions/field_ecology.gd")
func _ready()->void:run.call_deferred()
func fail(s:String)->void:
	push_error(s);get_tree().quit(1)
func run()->void:
	var dst:=OS.get_environment("ECOLOGY_OUTPUT")
	var mode:=OS.get_environment("ECOLOGY_MODE")
	if mode=="plan":
		for seed in [777,778,779,780]:
			var p:=MissionGenerator.generate(seed,5)
			var again:=Ecology.paths(p)
			if p.foot_trails!=again or again.is_empty():fail("unstable or absent trail for "+str(seed));return
			for pts in again:
				if not Ecology._path_safe(p,pts):fail("blocked footpath "+str(seed));return
			print("ECOLOGY_PLAN seed=",seed," paths=",again.size())
		print("ECOLOGY_PASS generation");get_tree().quit(0);return
	var seed:=int(mode) if mode.is_valid_int() else 777
	var plan:=MissionGenerator.generate(seed,5)
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan);add_child(room)
	await get_tree().process_frame
	var eco=room._wildlife
	var endpoints:Array[Vector2]=[Vector2(plan.landing_pos),Vector2(plan.extract_pos)]
	if not room.insertion_component_contains(endpoints):fail("landing and extraction disconnected");return
	if seed==777 and room._fringe_count<30:fail("jungle fringe insufficient "+str(room._fringe_count));return
	if room._groundcover_count<300 or not is_instance_valid(eco) or eco.animals.size()<5:fail("not enough dressing grass="+str(room._groundcover_count));return
	var meshes:=0
	var n:=0
	for key in room._foliage_meshes:
		if str(key).begins_with("groundcover_"):
			meshes+=1;n+=room._foliage_meshes[key].art.instance_count
	if n!=room._groundcover_count or meshes<2 or meshes>3:fail("ground cover not batched correctly");return
	for by_type in room._foliage_gate_indices.values():
		if by_type.has("groundcover_a") or by_type.has("groundcover_b") or by_type.has("groundcover_fern"):fail("decorative grass added collision gate");return
	if eco.get_child_count()!=0:fail("wildlife has individual actor nodes");return
	var best:Vector2=eco.animals[0].start
	var score_best:=-1.
	for a in eco.animals:
		var candidate:Vector2=a.start
		var score:=0.
		for e in eco.animals:
			if candidate.distance_squared_to(e.start)<250.*250.:score+=1.
		for pts in plan.foot_trails:
			for pt in pts:
				if candidate.distance_squared_to(pt)<170.*170.:score+=.4
		if score>score_best:score_best=score;best=candidate
	var cam:=Camera2D.new();cam.position=best;cam.zoom=Vector2.ONE*1.65;add_child(cam);cam.make_current();cam.force_update_scroll()
	for i in 12:await get_tree().process_frame
	if eco._visible.is_empty():fail("no visible fauna");return
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	if img.is_empty():fail("no rendered frame");return
	DirAccess.make_dir_recursive_absolute(dst)
	img.save_png(dst+"/ecology_"+str(seed)+".png")
	if seed==777:
		var forest_best:Vector2=best
		var forest_score:=-1.
		for a in eco.animals:
			var p:Vector2=a.start
			var score:=0.
			for record in room._tree_draw_records.values():
				var q:Vector2=record.xf.origin
				if Rect2(p-Vector2(350,175),Vector2(700,350)).has_point(q):score+=1.
			for pts in plan.foot_trails:
				for pt in pts:
					if p.distance_squared_to(pt)<240.*240.:score+=.4
			if score>forest_score:forest_score=score;forest_best=p
		cam.position=forest_best;cam.force_update_scroll()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dst+"/ecology_forest.png")
	print("ECOLOGY_PASS seed=",seed," paths=",plan.foot_trails.size()," grass=",n," batches=",meshes," fringe=",room._fringe_count," trees=",room._fringe_trees," animals=",eco.animals.size()," visible=",eco._visible.size())
	get_tree().quit(0)
