extends Node2D
var failures:Array[String]=[]
var cues:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _ready()->void:
	var plans:Array[Dictionary]=[]
	var total:=0
	for seed in [777,103,431,424242,154,9931]:
		var plan:=MissionGenerator.generate(seed,1)
		plans.append(plan)
		var d:Array=plan.rice_paddies
		check(d==RicePaddyFields.generate(plan),"repeatable paddy plan "+str(seed))
		total+=d.size()
		for district in d:
			check(RicePaddyFields._safe_route(plan,district.center,district.half,district.angle),"no required road/bridge overlap")
			check(absf(float(district.angle))<.12,"rows remain horizontal to game camera")
			check(RicePaddyFields._safe_solid(plan,district.center,district.half,district.angle),"no solid obstacle overlap")
			for st in plan.get("stations",[]):
				check(not RicePaddyFields.contains_district(district,st.pos,100.0),"station approach stays free")
		print("RICE seed=",seed," districts=",d.size())
	check(total>=10,"different mission seeds have agricultural districts")
	var selected:=plans[0]
	check(not selected.rice_paddies.is_empty(),"known rice seed")
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(selected);add_child(room)
	check(room._paddies_root.get_child_count()==selected.rice_paddies.size(),"actual room contains every paddy from plan")
	var patches:=get_tree().get_nodes_in_group("rice_paddy_water")
	check(patches.size()>=room._paddies_root.get_child_count()*2,"separate actual flooded terraces")
	var area:=patches[0] as Area2D
	var shape:=area.get_child(0) as CollisionPolygon2D
	var center:=Vector2.ZERO
	for point in shape.polygon:center+=point
	center=area.to_global(center/float(shape.polygon.size()))
	check(room.footstep_surface_at(center)=="water","remote surface lookup matches actual flooded polygon")
	var actor:=load("res://entities/player.tscn").instantiate() as PlayerEntity
	actor.position=center;actor.skin_id="boxhead";actor.use_mouse_aim=false;add_child(actor)
	var sm:=get_node("/root/SoundManager")
	sm.sound_active=true;sm.sfx_volume=.4
	sm.sound_played.connect(func(id:String,_p:Vector2):
		if id.begins_with("footsteps/"):cues.append(id))
	await frames(9)
	check(bool(actor.get_meta("in_rice_paddy",false)) and is_equal_approx(actor.terrain_mobility_mult(),.78),"actual player body enters flooded plot")
	Input.action_press("p1_move_right");await frames(16)
	check(is_equal_approx(actor.velocity.length(),actor.speed*.78),"actual walk is slower in water")
	Input.action_release("p1_move_right");await frames(17)
	check(cues.any(func(id):return str(id).begins_with("footsteps/water_")),"actual water step recording in flooded paddy")
	# Shared dry crossing has physical space for the actual player circle.
	var plot_holder:=area.get_parent() as Node2D
	var dry_pos:=plot_holder.to_global(Vector2(plot_holder.get_meta("dry_crossing")))
	actor.global_position=dry_pos
	await frames(9)
	check(not room._paddies_root.is_flooded_at(dry_pos) and not actor.has_meta("in_rice_paddy") and is_equal_approx(actor.terrain_mobility_mult(),1.),"actual shared berm stays dry and passable")
	# Enter two passable areas together and leave only one; independent
	# surface state must remain until the final body exit.
	var far:=Vector2(5600,1200)
	actor.global_position=far
	var zones:Array[Area2D]=[]
	for kind in ["swamp","river_ford"]:
		var z:=Area2D.new();z.position=far+Vector2(40,0) if kind=="river_ford" else far
		var cs:=CollisionShape2D.new();var sh:=RectangleShape2D.new();sh.size=Vector2(100,120);cs.shape=sh;z.add_child(cs)
		TerrainSurface.configure(z,kind,.55 if kind=="swamp" else .60);add_child(z);zones.append(z)
	await frames(8)
	check(not actor.has_meta("in_rice_paddy") and is_equal_approx(actor.terrain_mobility_mult(),.55),"leave rice, overlap swamp/ford minimum")
	actor.global_position=far+Vector2(76,0);await frames(8)
	check(not actor.has_meta("in_swamp") and bool(actor.get_meta("in_river_ford",false)) and is_equal_approx(actor.terrain_mobility_mult(),.60),"leave one terrain without clearing another")
	actor.global_position=far+Vector2(160,0);await frames(8)
	check(is_equal_approx(actor.terrain_mobility_mult(),1.0),"full speed outside all surface areas")
	var swamper:=load("res://entities/swamper.tscn").instantiate() as CreatureBase
	swamper.global_position=far-Vector2(30,0);add_child(swamper);swamper.set_physics_process(false)
	await frames(8)
	check(bool(swamper.get_meta("in_swamp",false)) and is_equal_approx(swamper.terrain_mobility_mult(),1.0),"aquatic mutant unaffected by swamp")
	for f in failures:push_error(f)
	if failures.is_empty():print("PASS: reproducible agricultural districts, required routes clear, actual flooded area physics, movement, real water steps, overlapping terrain, swamp adaptation.")
	get_tree().quit(0 if failures.is_empty() else 1)
