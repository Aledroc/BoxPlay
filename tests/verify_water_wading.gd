extends Node
var failures:=0
func check(ok:bool,label:String)->void:
	print("WADING ",label," ok=",ok)
	if not ok:failures+=1
func frames(n:int=5)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _ready()->void:_run.call_deferred()
func _run()->void:
	var plan:=MissionGenerator.generate(777,1)
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan);add_child(room);await frames(6)
	var actor:=load("res://entities/player.tscn").instantiate() as PlayerEntity;actor.position=plan.landing_pos;add_child(actor);actor.set_physics_process(false);await frames()
	var dry:=is_equal_approx(actor.terrain_mobility_mult(),1.)
	var blockers:=get_tree().get_nodes_in_group("wade_water_blocker")
	var exceptions:=actor.get_collision_exceptions();var all_exempt:=not blockers.is_empty()
	for blocker in blockers:all_exempt=all_exempt and blocker in exceptions
	var solid:=room.get_node("Rivers/RiverColliders") as StaticBody2D
	# Find an actual unobstructed water approach and prove the body can cross
	# its formerly solid channel; vehicle collision remains present.
	var found:=false;var rpos:=Vector2.ZERO;var axis:=Vector2.ZERO;var width:=0.
	for river in plan.rivers:
		var pts:PackedVector2Array=river.points
		for i in range(2,pts.size()-2):
			var center:=pts[i];var w:=RiverGenerator.width_at(river,i)
			if w<60. or RiverGenerator.is_in_ford(plan.rivers,center) or not Rect2(200,200,4400,4400).has_point(center):continue
			var side:Vector2=(pts[i+1]-pts[i-1]).normalized().orthogonal()
			var at:=center+side*(w*.7+26.)
			actor.global_position=at;await frames(2)
			if actor.test_move(actor.global_transform,-side*(w*.7+26.)):continue
			rpos=center;axis=side;width=w;found=true;break
		if found:break
	if not found:check(false,"walkable river approach");get_tree().quit(1);return
	actor.global_position=rpos+axis*(width*.7+26.);await frames()
	var was_dry:=is_equal_approx(actor.terrain_mobility_mult(),1.)
	var hit:=actor.move_and_collide(-axis*(width*.7+26.))
	await frames()
	var deep:=actor.terrain_mobility_mult();var in_deep:=bool(actor.get_meta("in_deep_water",false))
	var vehicle:=CharacterBody2D.new();vehicle.collision_mask=1;vehicle.collision_layer=1;var shape:=CollisionShape2D.new();var circle:=CircleShape2D.new();circle.radius=12.;shape.shape=circle;vehicle.add_child(shape);vehicle.position=rpos+axis*(width*.7+26.);add_child(vehicle);await frames()
	var vehicle_blocked:=vehicle.test_move(vehicle.global_transform,-axis*(width*.7+26.));vehicle.queue_free()
	check(dry and was_dry and all_exempt and hit==null and actor.global_position.distance_to(rpos)<2. and in_deep and is_equal_approx(deep,.25) and vehicle_blocked and is_instance_valid(solid),"river crossed by infantry at 25 percent speed, vehicle remains blocked")
	# Holding sprint while wading must neither spend stamina nor play a run
	# pose; normal sprint eligibility returns on land.
	actor.player_index=1;actor.stamina=60.;actor.stamina_regen_delay_timer=0.
	Input.action_press("p1_move_right");Input.action_press("p1_sprint")
	actor._update_stamina_and_dive(.1)
	var wade_sprint_ok:=not actor.is_sprinting and actor.stamina>=60.
	actor.global_position=plan.landing_pos;await frames()
	actor._update_stamina_and_dive(.1)
	var land_sprint_ok:=actor.is_sprinting
	Input.action_release("p1_move_right");Input.action_release("p1_sprint")
	check(wade_sprint_ok and land_sprint_ok,"sprint reserve not wasted in deep water; resumes on dry land")
	var returned:=is_equal_approx(actor.terrain_mobility_mult(),1.) and not actor.has_meta("in_deep_water")
	var ford_ok:=false
	for river in plan.rivers:
		for ford in river.fords:
			if not bool(ford.get("is_bridge",false)):continue
			actor.global_position=Vector2(ford.get("bridge_center",ford.pos));await frames()
			ford_ok=not bool(actor.get_meta("in_deep_water",false));break
		if ford_ok:break
	check(returned and ford_ok,"dry land restores speed, bridge center not slowed as deep water")
	var pond_ok:=false
	for pond in plan.ponds:
		if not bool(pond.get("is_deep",false)):continue
		actor.global_position=pond.pos;await frames();pond_ok=is_equal_approx(actor.terrain_mobility_mult(),.25) and bool(actor.get_meta("in_deep_water",false));break
	check(pond_ok,"deep pond uses same slow water zone")
	print("WADING_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
