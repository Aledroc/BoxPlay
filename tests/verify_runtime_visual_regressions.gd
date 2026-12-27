extends Node2D
var failures:=0
var world:MissionWorld
func check(ok:bool,label:String)->void:
	print("RUNTIME_REGRESSION ",label," ok=",ok)
	if not ok:failures+=1
func frames(n:int=1)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _ready()->void:_run.call_deferred()
func _run()->void:
	world=load("res://world/missions/mission_world.tscn").instantiate();world.mission_seed=777;world.difficulty_index=1
	add_child(world);await frames(12)
	world._end_intro();world.phase="station";world.set_process(false);world.set_physics_process(false)
	var player:=world._get_local_player();player.set_physics_process(false)
	var room:=world.current_room as MissionStripRoom
	var chosen:Node2D
	var stone:Sprite2D
	for child in room._rocky_root.get_children():
		for item in child.get_children():
			if item is Sprite2D and item.name!="ErodedRidgeSurface" and item.texture and item.global_position.length()>1500.:
				chosen=child;stone=item;break
		if chosen:break
	if not chosen:check(false,"real rock cluster found");get_tree().quit(1);return
	var bounds:Rect2=room._prop_vis_groups.get(chosen,Rect2())
	var rocks_ok:=bounds.has_point(stone.global_position)
	for offset in [Vector2(-550,0),Vector2.ZERO,Vector2(550,0),Vector2(0,450)]:
		world.camera.global_position=stone.global_position+offset;world.camera.reset_physics_interpolation();world.camera.force_update_scroll()
		room._update_prop_visibility(.5)
		rocks_ok=rocks_ok and chosen.visible and stone.is_visible_in_tree()
	# Moving away and back re-evaluates the group rather than its origin.
	world.camera.global_position=Vector2(0,0);world.camera.force_update_scroll();room._update_prop_visibility(.5)
	world.camera.global_position=stone.global_position;world.camera.force_update_scroll();room._update_prop_visibility(.5)
	rocks_ok=rocks_ok and stone.is_visible_in_tree()
	check(rocks_ok,"rock cluster remains visible on camera movements and return")
	# Place actor and ordinary infected on the genuine arrival area.
	var spawn:=world.landing_pos
	player.global_position=spawn;world.camera.global_position=spawn;world.camera.force_update_scroll()
	var enemy:=world.spawn_zombie(spawn+Vector2(85.,0),"normal")
	if not is_instance_valid(enemy):check(false,"ordinary infected spawned");get_tree().quit(1);return
	# Death path must not pause the actor's pose updates forever. Model the
	# legacy sprite animation finishing in an actual reference rig.
	var vis=player.visual_root;var rig=vis._body_rig
	player.die();vis._sync_visuals(.02);vis._on_animation_finished()
	var kept_processing:bool=vis.is_processing()
	var before:=enemy.global_position
	await frames(36)
	var roamed:bool=enemy.global_position.distance_to(before)>2. and not is_instance_valid(enemy.current_target)
	print("DETAIL roam=",roamed," pos_delta=",enemy.global_position.distance_to(before)," target=",enemy.current_target," emerging=",enemy.is_emerging," physics=",enemy.is_physics_processing()," alive=",world.get_alive_players().size())
	player.resurrect(100.,spawn);await frames(6)
	player.velocity=Vector2(70.,0.);player.facing_direction=Vector2.RIGHT
	await frames(14)
	var walking:bool=vis.is_processing() and rig._locomotion_mode=="walk" and rig._death_progress==0. and rig.get_part("foot_left").is_visible_in_tree() and rig.get_part("foot_right").is_visible_in_tree()
	# Fresh enemy's painted parts must never be shown at atlas-size scale.
	var reasonable:=true
	for sprite in enemy.visual_root._body_rig.illustration_sprites():
		if sprite.texture and sprite.is_visible_in_tree():
			var size:Vector2=(sprite.global_transform*sprite.get_rect()).size.abs()
			reasonable=reasonable and size.x<160. and size.y<160.
	print("DETAIL kept=",kept_processing," walk=",walking," mode=",rig._locomotion_mode," death=",rig._death_progress," reason=",reasonable," vis=",vis.is_processing()," velocity=",player.velocity," airlift=",player.airlift_active)
	check(kept_processing and roamed and walking and reasonable,"enemy roams after last death and real avatar resumes pose; live art bounded")
	# Verify the existing digital semi-auto control gate, no stats or
	# projectile trajectory changes; press during cooldown, wait, hold.
	var all_items:=true
	for item_id in ["shotgun","ithaca_37","tunnel_rat"]:
		player.configure_operation_slots([item_id,"pistol","grenade"],false)
		var w:WeaponBase=player.active_weapon
		w.cooldown_timer=.2;var before_ammo:int=w.mag_ammo
		var blocked:bool=not player.fire_active_weapon()
		var fired:=false
		for i in 25:
			await get_tree().physics_frame
			fired=player.fire_active_weapon() or fired
		var once:=w.mag_ammo==before_ammo-1
		for i in 65:
			await get_tree().physics_frame
			player.fire_active_weapon()
		var held_once:=w.mag_ammo==before_ammo-1
		await frames(3)
		var second:=player.fire_active_weapon()
		var ok:=blocked and fired and once and held_once and second and w.mag_ammo<=before_ammo-2
		print("DETAIL digital item=",item_id," ok=",ok)
		all_items=all_items and ok
	check(all_items,"three existing semi-auto items: press buffered once, second press works")
	print("RUNTIME_VISUAL_REGRESSION_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
