extends Node2D
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func shape_free(pos:Vector2)->bool:
	var shape:=CircleShape2D.new();shape.radius=12.5
	var q:=PhysicsShapeQueryParameters2D.new();q.shape=shape;q.transform=Transform2D(0.,pos)
	q.collision_mask=1;q.collide_with_bodies=true;q.collide_with_areas=false
	return get_world_2d().direct_space_state.intersect_shape(q,1).is_empty()
func gate_hit(pos:Vector2)->bool:
	var q:=PhysicsPointQueryParameters2D.new();q.position=pos;q.collision_mask=1;q.collide_with_bodies=true;q.collide_with_areas=false
	for hit in get_world_2d().direct_space_state.intersect_point(q,16):
		if hit.collider.is_in_group("jungle_brush_gate"):return true
	return false
func _ready()->void:
	var plan:Dictionary={}
	for seed_value in [777,103,431,424242,154,9931,12345,42]:
		var data:=MissionGenerator.generate(seed_value,1)
		if seed_value==777:plan=data
		var grid:PackedByteArray=data.noise_data.biome_grid
		var size:int=data.noise_data.mask_size
		check(absf(float(data.noise_data.dominant_fraction)-.70)<.001,"70 percent dominant terrain")
		for i in size:
			for idx in [i,(size-1)*size+i,i*size,i*size+size-1]:check(grid[idx]==data.noise_data.dominant,"all external edges follow dominant biome")
		var items:Array=data.jungle_massifs
		var border:=0;var edge_covered:=0;var samples:=0;var ids:Dictionary={}
		var segs:=JungleMassifs.corridors(data)
		for m in items:
			check(JungleMassifs.corridor_clear(m.poly,m.bounds,segs),"actual massif cannot cross reserved road/river")
			if m.border:
				border+=1;check(m.get("sections",[]).is_empty(),"outer perimeter is never removable")
			else:
				check(m.sections.size()>2,"whole interior grove has individually removable sections")
				for sec in m.sections:
					check(not ids.has(sec.id),"unique deterministic clearing ID");ids[sec.id]=true
		for i in range(30,4800,80):
			for p in [Vector2(i,45),Vector2(i,4755),Vector2(45,i),Vector2(4755,i)]:
				samples+=1
				if JungleMassifs.contains(items,p) or RiverGenerator.is_in_river_corridor(data.rivers,p,30.):edge_covered+=1
		check(float(edge_covered)/samples>=.94,"continuous actual perimeter")
		check(ids.size()>300 and border>=80,"subdivided forest with full boundary")
		var dense:Array=JungleMassifs.plants(items);var species:Dictionary={};var visible_cells:Dictionary={}
		for plant in dense:
			species[plant.kind]=true
			if plant.gate>=0:visible_cells[plant.gate]=true
		for kind in JungleMassifs.BUSHES+JungleMassifs.TREES+JungleMassifs.VINES:check(species.has(kind),"specific tropical species visible: "+kind)
		check(visible_cells.size()==ids.size(),"every physical interior section has visible foliage")
		check(dense.size()>2700 and dense.size()<6300,"dense instanced vegetation budget")
		check(items==JungleMassifs.generate(data),"deterministic entire collision plan")
		print("FOREST ",seed_value," biome=",data.noise_data.jungle_fraction," edge=",edge_covered,"/",samples," massifs=",items.size()," sections=",ids.size()," plants=",dense.size()," distinct=",species.size())
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	var started:=Time.get_ticks_msec();room.configure_from_plan(plan);add_child(room)
	print("ACTUAL_JUNGLE_ROOM_BUILD_MS=",Time.get_ticks_msec()-started," dense=",room.get_dense_foliage_count()," total=",room.get_foliage_count()," all clearable=",room._jungle_root.get_clearable_count())
	check(room.get_dense_foliage_count()>2700 and room.get_foliage_count()<8500,"actual batched forest size")
	check(room.nav_region.navigation_polygon!=null,"actual navigation bake")
	await frames(25)
	var nav:=room.nav_region.get_navigation_map()
	var path:=NavigationServer2D.map_get_path(nav,plan.landing_pos,plan.extract_pos,true)
	check(path.size()>1 and Vector2(path[-1]).distance_to(plan.extract_pos)<80.,"actual landing to extraction navigation")
	var actor:=load("res://entities/player.tscn").instantiate() as PlayerEntity
	actor.skin_id="boxhead";actor.use_mouse_aim=false;actor.position=plan.landing_pos;add_child(actor);await frames(4)
	var selected:Dictionary={};var approach:=Vector2.ZERO
	for m in plan.jungle_massifs:
		if m.border:continue
		for sec in m.sections:
			if not gate_hit(sec.center):continue
			var dir:Vector2=(Vector2(sec.center)-Vector2(m.center)).normalized()
			for offset in [36.,45.,53.]:
				var p:Vector2=Vector2(sec.center)+dir*offset
				if not shape_free(p):continue
				actor.global_position=p;actor.current_aim_direction=(Vector2(sec.center)-p).normalized();actor.facing_direction=actor.current_aim_direction
				var near:Dictionary=room._jungle_root._nearest_gate(actor,JungleThickets.CLEAR_REACH)
				if near.get("id",-1)==sec.id:
					selected=sec;approach=p;break
			if not selected.is_empty():break
		if not selected.is_empty():break
	check(not selected.is_empty(),"find actual reachable interior shrub section")
	if not selected.is_empty():
		actor.global_position=approach
		var aim:Vector2=(Vector2(selected.center)-approach).normalized();actor.current_aim_direction=aim;actor.facing_direction=aim
		var old_weapon:=actor.active_weapon;var old_ammo:=old_weapon.ammo
		var first_id:int=selected.id
		var heard:Array[String]=[]
		var sound=get_node("/root/SoundManager")
		sound.sound_active=true
		for cue in ["brush/swing.ogg","brush/leaves_0.ogg","brush/leaves_1.ogg","brush/leaves_2.ogg"]:
			check(sound.get_sound_stream(cue)!=null,"licensed recorded SFX imported: "+cue)
		sound.sound_played.connect(func(cue:String,_pos:Vector2):
			if cue.begins_with("brush/"):heard.append(cue))
		check(gate_hit(selected.center),"first solid section blocks")
		Input.action_press("p1_clear_brush");await frames(1);Input.action_release("p1_clear_brush");await frames(10)
		check(actor.brush_clear_timer>0. and room._jungle_root.get_gate_progress(first_id)==0,"animation starts before vegetation removal")
		var overlay=actor.visual_root._weapon_sprite
		check(overlay.visible and overlay.texture.resource_path.ends_with("machete.svg") and overlay.scale.x*overlay.texture.get_width()<35.,"independent hand-sized utility overlay")
		await frames(39)
		check(room._jungle_root.get_gate_progress(first_id)==1 and not gate_hit(selected.center),"arrival of stroke clears only selected collision cell")
		check(heard.size()>=2 and heard[0]=="brush/swing.ogg" and heard[1].begins_with("brush/leaves_"),"actual playback of recorded swing before contact rustle")
		var cleared:=0
		for id in room._jungle_root._gates:
			if room._jungle_root.get_gate_progress(id)>0:cleared+=1
		check(cleared==1,"one swing removes one local section, not all grove")
		var hidden:=0
		for kind in room._foliage_gate_indices.get(first_id,{}):
			var mm:MultiMesh=room._foliage_meshes[kind].art
			for index in room._foliage_gate_indices[first_id][kind]:
				if room.is_cleared_brush_plant(kind,index):
					hidden+=1
					if DisplayServer.get_name()!="headless":check(mm.get_instance_color(index).a<.01 or mm.get_instance_transform_2d(index).x.length_squared()<.0001,"physical GPU brush hidden")
		check(hidden>0,"first section visible plants removed")
		var old_position:=actor.global_position
		actor.is_remote_controlled=true;actor.set_remote_input(aim,aim,false);await frames(22);actor.set_remote_input(Vector2.ZERO,aim,false);actor.is_remote_controlled=false
		check(actor.global_position.distance_to(old_position)>8.,"actual player moves toward newly cleared cell")
		var next:Dictionary={};var distance:=INF
		for id in room._jungle_root._gates:
			var candidate:Dictionary=room._jungle_root._gates[id]
			var d:=actor.global_position.distance_to(candidate.center)
			if id!=first_id and candidate.solid and candidate.grove==selected.grove and candidate.progress==0 and d<distance and d<JungleThickets.CLEAR_REACH+12. and gate_hit(candidate.center):next=candidate;distance=d
		check(not next.is_empty(),"following adjacent brush remains blocked after first swing")
		if not next.is_empty():
			actor.current_aim_direction=(Vector2(next.center)-actor.global_position).normalized();actor.facing_direction=actor.current_aim_direction
			actor.begin_brush_action(actor.current_aim_direction,int(next.id));await frames(50)
			check(room._jungle_root.get_gate_progress(next.id)==1 and not gate_hit(next.center),"second local action opens next part of route")
		check(actor.active_weapon==old_weapon and actor.active_weapon.ammo==old_ammo,"utility preserves existing game equipment")
		var packet:=room.get_brush_packet();check(packet.size()<512,"compact bitset for many clearing sections")
		room.apply_brush_packet(packet);check(not gate_hit(selected.center),"repeat state idempotent")
		var host_world:=WorldScene.new();add_child(host_world);host_world.set_physics_process(false);host_world.set_process(false);host_world.current_room=room
		var snap:=host_world._build_world_snapshot();check(snap.get("brush",PackedByteArray())==packet,"actual world snapshot transmits individual clear state")
		var client_world:=WorldScene.new();add_child(client_world);client_world.set_physics_process(false);client_world.set_process(false);client_world.position=Vector2(6000,0)
		var client_room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
		client_room.configure_from_plan(plan);client_world.add_child(client_room);client_world.current_room=client_room;await frames(5)
		check(gate_hit(client_room.to_global(selected.center)),"independent client starts solid")
		client_world._apply_world_snapshot(snap);await frames(3)
		check(client_room._jungle_root.get_gate_progress(first_id)==1 and not gate_hit(client_room.to_global(selected.center)),"client opens same individual section")
		check(client_room._jungle_root._tree_bodies.size()==room._jungle_root._tree_bodies.size(),"clearing never destroys trees")
		# Every cosmetic skin gets the same tool action and correct overlay.
		for skin in ["boxhead","boykisser","gordon","mando","bambo","bond","leon","rambo","swat","gijoe","kratos","robocop","chief","deadpool"]:
			actor.skin_id=skin;actor.begin_brush_action(Vector2.RIGHT,-1);await frames(17)
			var sprite=actor.visual_root._weapon_sprite
			check(sprite.visible and sprite.texture.resource_path.ends_with("machete.svg") and sprite.scale.x*sprite.texture.get_width()<35.,"utility shared animation skin "+skin)
			actor.brush_clear_timer=0.;await frames(2)
	var loadout:=load("res://ui/loadout_screen.tscn").instantiate() as LoadoutScreen;add_child(loadout);loadout.open_loadout({},1)
	check(loadout.get_utility_loadout()==["machete"] and loadout.get_weapon_loadout().size()==4 and loadout.find_child("DefaultUtilityMachete",true,false)!=null,"visible default utility card")
	for fail in failures:push_error(fail)
	if failures.is_empty():print("PASS: rotating dominant biome, progressive individual physical clearing, stable trees and boundary, actual movement, fourteen skins, replicated clearing bitset.")
	get_tree().quit(0 if failures.is_empty() else 1)
