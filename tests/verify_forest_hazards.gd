extends Node2D
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _ready()->void:
	var plan:=MissionGenerator.generate(777,1)
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom;room.configure_from_plan(plan);add_child(room)
	var hazards:=room._forest_hazards;hazards.set_physics_process(false)
	check(hazards.traps.size()>=5 and hazards.traps.size()<=11,"seeded forest-only game hazards")
	for trap in hazards.traps:
		check(room.get_biome_at(room.to_global(trap.pos))=="jungle" and room.footstep_surface_at(room.to_global(trap.pos))=="grass","traps only away from road/bridge")
	var player:=load("res://entities/player.tscn").instantiate() as PlayerEntity;player.position=plan.landing_pos;player.use_mouse_aim=false;add_child(player);await frames(5)
	check(not hazards.eligible(player),"landing and safe mission approach are not snake terrain")
	if not hazards.traps.is_empty():
		var pos:Vector2=hazards.traps[0].pos
		player.global_position=pos+Vector2(12.,0.);player.velocity=Vector2(70.,0.)
		check(hazards.eligible(player),"real interior nearby live foliage permits a rare bite")
		var count:=0;var trial:=0
		while trial<400:
			trial+=1
			if hazards.consider_bite(player,ForestHazards.BITE_CHECK_DISTANCE,0.):count+=1;break
		check(count==1,"seeded mover eventually receives a real poison status")
		check(player.is_poisoned() and player.has_node("ForestHazardNotice"),"visible game bite notice and poison")
		var initial_hp:=player.health
		await frames(95)
		check(player.health<initial_hp-1.,"poison ticks actual game HP")
		var state:Dictionary=hazards._state(player)
		check(float(state.cooldown)>0.,"bite cooldown limits repeat events")
		player.clear_status(DamageSystem.STATUS_POISON)
		player.velocity=Vector2(70.,0.)
		check(not hazards.consider_bite(player,500.,0.),"cooldown blocks repeat bite even after poison expires")
		# Walk/stand on the actual placed abstract hazard to trigger it,
		# without a test-only call to the trigger function.
		player.global_position=pos;player.velocity=Vector2.ZERO
		var hp_before:=player.health;hazards.set_physics_process(true);await frames(30)
		check(hazards.traps[0].triggered and player.has_status(DamageSystem.STATUS_SLOW),"real hazard collision/proximity applies short slow")
		check(player.health<hp_before and hazards.progress_packet().size()>0,"actual trap damage and compact state")
		var snap:=hazards.progress_packet();hazards.apply_packet(snap);check(hazards.traps[0].triggered,"repeated network state remains spent")
		var other:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom;other.position=Vector2(6000,0);other.configure_from_plan(plan);add_child(other);other._forest_hazards.set_physics_process(false)
		check(other._forest_hazards.traps.size()==hazards.traps.size() and other._forest_hazards.traps[0].pos==hazards.traps[0].pos,"reproducible trap positions")
		var host_world:=WorldScene.new();add_child(host_world);host_world.set_physics_process(false);host_world.current_room=room
		var wire:=host_world._build_world_snapshot();check(wire.get("fh",PackedByteArray())==snap,"real world packet contains hazard state")
		var client_world:=WorldScene.new()
		# Use the actual snapshot decoder on separately positioned room.
		add_child(client_world);client_world.set_physics_process(false);client_world.current_room=other;client_world._apply_world_snapshot(wire)
		check(other._forest_hazards.traps[0].triggered,"independent client applies exact spent hazard")
		print("HAZARD forest traps=",hazards.traps.size()," seeded first bite trial=",trial," poison hp delta=",initial_hp-player.health," replicated bytes=",snap.size())
	for f in failures:push_error(f)
	if failures.is_empty():print("PASS: forest-only traps, real seeded poison and HP ticks, cooldown, actual trigger, reproducible placements and network hazard state.")
	get_tree().quit(0 if failures.is_empty() else 1)
