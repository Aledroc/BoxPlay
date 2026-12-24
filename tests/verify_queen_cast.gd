extends Node2D
var errors:Array[String]=[]
func _check(ok:bool,msg:String)->void:
	if not ok: errors.append(msg)
func _ready()->void:
	var q:=load("res://entities/queen.tscn").instantiate() as QueenEntity
	add_child(q);q.position=Vector2(300,300);q.set_physics_process(false)
	var target:=Vector2(500,350)
	q.begin_acid_charge(target)
	_check(q.acid_charge_remaining>0,"Charge starts before damaging burst")
	var before:=get_child_count()
	q.tick_queen_abilities(.12)
	_check(get_child_count()==before,"No projectiles before visible telegraph")
	q.visual_root._sync_visuals(.05)
	q.visual_root._update_queen_motion(.033)
	var mouth:Vector2=q.visual_root.get_queen_mouth_world((target-q.position).normalized())
	_check(mouth.distance_to(q.position)>5.0,"Mouth must not be the body's origin")
	q.tick_queen_abilities(.20)
	var shots:=0
	for c in get_children():
		if c is AcidProjectile:
			shots+=1
			_check(c.global_position.distance_to(mouth)<28.0,"Acid must emerge close to mouth, not body centre")
	_check(shots==QueenEntity.ACID_BURST_COUNT,"Exactly three original projectiles")
	_check(q.acid_burst_timer==QueenEntity.ACID_BURST_COOLDOWN,"Original attack cooldown")
	_check(q.visual_root._queen_cast_release>.0,"Real fire event drives visible release pose")
	for e in errors:push_error(e)
	if errors.is_empty():print("PASS: queen telegraph, mouth origin, exactly three acid projectiles, release pose and cooldown")
	get_tree().quit(0 if errors.is_empty() else 1)
