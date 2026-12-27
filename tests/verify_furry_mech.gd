extends Node

## Проверяет новый скин «BOXHEAD», стратагему «Фурри-мех» и сам мех:
## два ствола (ЛКМ — пулемёт, ПКМ — гранатомёт), посадку игрока и вызов стратагемой.

const MISSION_WORLD_SCENE := preload("res://world/missions/mission_world.tscn")
const PLAYER_SCENE := preload("res://entities/player.tscn")

var _failed: Array[String] = []


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_skin()
	_test_stratagem()
	_test_input()
	await _test_mech()
	if _failed.is_empty():
		print("ALL FURRY MECH TESTS PASSED")
		get_tree().quit(0)
	else:
		for msg in _failed:
			push_error("FAIL: " + msg)
		get_tree().quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _test_skin() -> void:
	_check(Settings.VALID_SKINS.has("boxhead"), "Settings.VALID_SKINS must contain boxhead")
	_check(NetworkManager.VALID_SKINS.has("boxhead"), "NetworkManager.VALID_SKINS must contain boxhead")

	var in_lobby := false
	for opt in LobbyWorld.SKIN_OPTIONS:
		if str(opt.get("id", "")) == "boxhead":
			in_lobby = true
	_check(in_lobby, "Lobby skin list must contain boxhead")

	var frames_path := "res://assets/characters/boxhead_frames.tres"
	_check(ResourceLoader.exists(frames_path), "Missing boxhead frames: " + frames_path)
	var frames: SpriteFrames = load(frames_path)
	_check(frames != null, "boxhead_frames.tres must load")
	if frames != null:
		for anim in [
			"handgun_stand_0", "handgun_walk_3", "shotgun_stand_2", "shotgun_walk_5",
			"uzi_stand_0", "uzi_walk_7", "rocket_stand_2", "rocket_walk_4",
			"railgun_stand_6", "railgun_walk_1", "stand_0", "walk_3",
			"dying_0", "dying_3", "dead_0", "dead_3"
		]:
			_check(frames.has_animation(anim), "boxhead skin misses animation " + anim)
			_check(frames.get_frame_count(anim) > 0, "boxhead animation has no frames: " + anim)


func _test_stratagem() -> void:
	_check(StratagemData.STRATAGEMS.has("furry_mech"), "StratagemData must contain furry_mech")
	if StratagemData.STRATAGEMS.has("furry_mech"):
		var def := StratagemData.get_stratagem("furry_mech")
		_check(str(def.get("category", "")) == "equipment", "furry_mech must be an equipment stratagem")
		_check(int(def.get("max_uses", -1)) == 2, "furry_mech must be limited to two uses per operation")
		var combo: Array = def.get("combo", [])
		_check(combo.size() >= 3, "furry_mech needs a combo of directions")
		for id in StratagemData.STRATAGEMS.keys():
			if str(id) == "furry_mech":
				continue
			var other: Array = StratagemData.get_stratagem(str(id)).get("combo", [])
			_check(other != combo, "furry_mech combo collides with " + str(id))
	_check(StratagemData.get_equipment_ids().has("furry_mech"), "furry_mech must be in the equipment list")
	_check(ResourceLoader.exists("res://assets/stratagems/furry_mech.png"), "Missing furry_mech icon")

	var loadout := LoadoutScreen.new()
	_check(loadout._collect_available_stratagems().has("furry_mech"), "Loadout screen must offer furry_mech")
	loadout.free()


func _test_input() -> void:
	_check(InputMap.has_action("p1_fire_alt"), "InputMap must contain the p1_fire_alt action")
	if InputMap.has_action("p1_fire_alt"):
		var has_rmb := false
		for ev in InputMap.action_get_events("p1_fire_alt"):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT:
				has_rmb = true
		_check(has_rmb, "p1_fire_alt must be bound to the right mouse button")


func _test_mech() -> void:
	var mech := FurryMech.new()
	mech.position = Vector2(400.0, 400.0)
	add_child(mech)
	await get_tree().process_frame

	_check(mech._primary != null, "Mech must have the primary gun")
	_check(mech._secondary != null, "Mech must have the secondary gun")
	_check(mech._primary_hand != null and mech._secondary_hand != null and mech._primary_hand.texture!=mech._secondary_hand.texture,"Two separate visual hand mounts")
	_check(mech._muzzle_primary().distance_to(mech._muzzle_secondary())>15.,"Each visible hand has its own virtual muzzle")
	_check(mech._primary_hand.z_index>0 and mech._secondary_hand.z_index<0,"Near slot in front and far slot behind the cockpit")
	var original_pos:=mech.global_position
	var phases_seen:Dictionary={}
	for step in range(100):
		mech._update_ground_gait(.016,Vector2(1.6,0.))
		var near:Dictionary=mech._leg_pose(0,1.);var far:Dictionary=mech._leg_pose(1,1.)
		_check(float(near.lift)<.01 or float(far.lift)<.01,"At least one mech foot stays at ground height")
		if float(near.lift)>2.:phases_seen[0]=true
		if float(far.lift)>2.:phases_seen[1]=true
		for pose in [near,far]:
			_check(Vector2(pose.knee).distance_to(pose.hip)>7. and Vector2(pose.ankle).distance_to(pose.knee)>7.,"Rigid articulated leg joints stay separated")
	_check(phases_seen.size()==2,"Alternating planted and lifted feet")
	_check(mech.global_position==original_pos,"Visual pose leaves game movement unmodified")
	for step in range(40):mech._update_ground_gait(.016,Vector2.ZERO)
	_check(mech._gait_blend<.001 and mech._gait_body_shift.length()<.001,"Walk settles into the original stationary pose")

	if mech._primary != null and mech._secondary != null:
		_check(mech._primary.weapon_id != mech._secondary.weapon_id, "The two mech guns must be different")
		_check(mech._primary.weapon_id == "m60", "ЛКМ gun must be the M60 (got " + str(mech._primary.weapon_id) + ")")
		_check(mech._secondary.weapon_id == "m79", "ПКМ gun must be the M79 (got " + str(mech._secondary.weapon_id) + ")")

	# Игрок садится в мех и выходит из него
	var player := PLAYER_SCENE.instantiate() as PlayerEntity
	if player == null:
		_check(false, "Failed to instantiate the player")
		return
	player.player_index = 1
	add_child(player)
	await get_tree().process_frame
	player.global_position = mech.global_position

	_check(mech.enter(player), "Player must be able to enter the mech")
	_check(mech.driver == player, "Mech must remember its driver")
	_check(player.input_locked, "Driver input must be locked inside the mech")
	_check(not player.visible, "Driver must be hidden inside the mech")
	_check(player.has_meta("damage_taken_mult"), "The hull must soften the damage the driver takes")
	if mech._primary != null:
		_check(mech._primary.weapon_owner == player, "Mech bullets must count as the driver's shots")
	_check(mech.exit() == player, "Player must leave the mech")
	_check(not player.input_locked, "Driver input must be unlocked after leaving")
	_check(player.visible, "Driver must be visible again after leaving")
	_check(not player.has_meta("damage_taken_mult"), "Damage reduction must be removed after leaving")

	# Оба ствола стреляют
	mech.aim_direction = Vector2.RIGHT
	var before := _count_projectiles()
	_check(mech.fire_primary(), "ЛКМ must fire the machine gun")
	var after_primary := _count_projectiles()
	_check(after_primary > before, "ЛКМ must spawn a projectile")
	_check(mech._primary_recoil>0.0 and mech._secondary_recoil==0.0,"Only primary hand recoils when it fires")
	_check(mech.fire_secondary(), "ПКМ must fire the grenade launcher")
	var after_secondary := _count_projectiles()
	_check(after_secondary > after_primary, "ПКМ must spawn a projectile")
	_check(mech._secondary_recoil>mech._primary_recoil,"Independent secondary recoil")
	var primary_flash:=mech._primary_muzzle.get_child(0) as MuzzleFlashEffect if mech._primary_muzzle.get_child_count()>0 else null
	var secondary_flash:=mech._secondary_muzzle.get_child(0) as MuzzleFlashEffect if mech._secondary_muzzle.get_child_count()>0 else null
	_check(is_instance_valid(primary_flash) and is_instance_valid(secondary_flash),"Each actual flash is a child of its own animated game opening")
	if is_instance_valid(primary_flash) and is_instance_valid(secondary_flash):
		var original_flash_pos:=primary_flash.global_position
		for direction in [Vector2.RIGHT,Vector2(.6,-.8),Vector2(-1.,.1),Vector2(-.7,.7),Vector2.DOWN]:
			mech.global_position+=Vector2(7.,-4.)
			mech.aim_direction=direction.normalized();mech._update_mounts(.016)
			_check(primary_flash.global_position.distance_to(mech._muzzle_primary())<.05,"Primary flash follows exact socket through recoil and direction")
			_check(secondary_flash.global_position.distance_to(mech._muzzle_secondary())<.05,"Secondary flash follows exact socket through recoil and direction")
			_check(primary_flash.scale.length()>0.0 and not primary_flash.top_level,"Primary flash preserves its local attachment")
			_check(secondary_flash.scale.length()>0.0 and not secondary_flash.top_level,"Secondary flash preserves its local attachment")
		_check(primary_flash.global_position.distance_to(original_flash_pos)>1.,"The flash moves with the mech rather than staying at its original position")


	# Стратагема вызывает мех
	var mw := MISSION_WORLD_SCENE.instantiate() as MissionWorld
	if mw == null:
		_check(false, "Failed to instantiate the mission world")
		return
	mw.mission_seed = 424242
	add_child(mw)
	await get_tree().process_frame
	var spawned := mw.spawn_equipment_drop("furry_mech", Vector2(600.0, 600.0))
	_check(spawned is FurryMech, "The stratagem must spawn a furry mech")
	if spawned is FurryMech:
		_check(spawned.is_inside_tree(), "The spawned mech must be in the world")
	mw.queue_free()


func _count_projectiles(node: Node = null) -> int:
	var n := 0
	var root: Node = node if node != null else self
	for c in root.get_children():
		if c is BulletProjectile or c is GrenadeProjectile:
			n += 1
		n += _count_projectiles(c)
	return n
