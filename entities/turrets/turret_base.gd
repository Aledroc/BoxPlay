class_name TurretBase
extends StaticBody2D

## Unified defensive stratagem entity (5 combat turrets + sandbag barricade)
## from DESIGN_HD1_VIETNAM.md §10.2. Always applies friendly fire.

signal fired(turret_id: String, target_pos: Vector2)
signal destroyed(turret_id: String)
signal ammo_depleted(turret_id: String)

const HIT_RADIUS := 22.0
const BURN_DPS := 8.0
const BURN_DURATION := 3.0

const TURRET_CONFIGS: Dictionary = {
	"turret_m60": {
		"name": "Пулемётная турель M60",
		"hp": 180.0,
		"ammo": 300,
		"range": 440.0,
		"min_range": 0.0,
		"interval": 0.12,
		"damage": 16.0,
		"aoe_radius": 0.0,
		"cone_angle": 0.0,
		"turn_speed": 6.0,
		"is_barricade": false,
		"armor_piercing": false,
		"applies_burn": false,
		"prioritize_heavy": false,
		"projectile_delay": 0.0,
		"color": Color(0.32, 0.42, 0.28)
	},
	"turret_m2": {
		"name": "Тяжёлая турель M2 «Ма Дьюс»",
		"hp": 260.0,
		"ammo": 140,
		"range": 520.0,
		"min_range": 0.0,
		"interval": 0.35,
		"damage": 48.0,
		"aoe_radius": 0.0,
		"cone_angle": 0.0,
		"turn_speed": 3.5,
		"is_barricade": false,
		"armor_piercing": true,
		"applies_burn": false,
		"prioritize_heavy": false,
		"projectile_delay": 0.0,
		"color": Color(0.24, 0.34, 0.24)
	},
	"turret_flamer": {
		"name": "Огнемётная турель",
		"hp": 200.0,
		"ammo": 180,
		"range": 190.0,
		"min_range": 0.0,
		"interval": 0.14,
		"damage": 12.0,
		"aoe_radius": 0.0,
		"cone_angle": 0.5,
		"turn_speed": 5.0,
		"is_barricade": false,
		"armor_piercing": false,
		"applies_burn": true,
		"prioritize_heavy": false,
		"projectile_delay": 0.0,
		"color": Color(0.55, 0.32, 0.18)
	},
	"turret_mortar": {
		"name": "Миномётная позиция M29",
		"hp": 160.0,
		"ammo": 36,
		"range": 680.0,
		"min_range": 120.0,
		"interval": 2.2,
		"damage": 65.0,
		"aoe_radius": 115.0,
		"cone_angle": 0.0,
		"turn_speed": 4.0,
		"is_barricade": false,
		"armor_piercing": false,
		"applies_burn": false,
		"prioritize_heavy": false,
		"projectile_delay": 1.0,
		"color": Color(0.42, 0.40, 0.25)
	},
	"turret_rocket": {
		"name": "Ракетная турель M72 LAW",
		"hp": 220.0,
		"ammo": 16,
		"range": 560.0,
		"min_range": 0.0,
		"interval": 1.8,
		"damage": 115.0,
		"aoe_radius": 95.0,
		"cone_angle": 0.0,
		"turn_speed": 3.2,
		"is_barricade": false,
		"armor_piercing": false,
		"applies_burn": false,
		"prioritize_heavy": true,
		"projectile_delay": 0.35,
		"color": Color(0.45, 0.28, 0.24)
	},
	"barricade_sandbags": {
		"name": "Сторожевой мешок-заграждение",
		"hp": 450.0,
		"ammo": -1,
		"range": 0.0,
		"min_range": 0.0,
		"interval": 0.0,
		"damage": 0.0,
		"aoe_radius": 0.0,
		"cone_angle": 0.0,
		"turn_speed": 0.0,
		"is_barricade": true,
		"armor_piercing": false,
		"applies_burn": false,
		"prioritize_heavy": false,
		"projectile_delay": 0.0,
		"color": Color(0.62, 0.54, 0.36)
	}
}

var turret_id: String = ""
var branch_id: String = ""
var branch_accent: Color = Color.WHITE
var _base_art:Texture2D
var _head_art:Texture2D
var _barricade_art:Texture2D
var turret_name: String = ""
var max_hp: float = 100.0
var hp: float = 100.0
var max_ammo: int = 0
var ammo: int = 0
var fire_range: float = 0.0
var min_range: float = 0.0
var fire_interval: float = 0.2
var damage: float = 10.0
var aoe_radius: float = 0.0
var cone_angle: float = 0.0
var turn_speed: float = 5.0
var is_barricade: bool = false
var armor_piercing: bool = false
var applies_burn: bool = false
var prioritize_heavy: bool = false
var projectile_delay: float = 0.0
var body_color: Color = Color(0.32, 0.42, 0.28)

var aim_angle: float = 0.0
var _fire_cd: float = 0.0
var _pending_shells: Array[Dictionary] = []
var _burn_targets: Dictionary = {}
var _muzzle_flash: float = 0.0
var _tracer_timer: float = 0.0
var _tracer_end_local: Vector2 = Vector2.ZERO
var _tracer_color: Color = Color(1.0, 0.88, 0.22, 0.9)
var _barbed_wire_acc: float = 0.0
var _self_destruct_triggered: bool = false
var _last_attacker_pos: Vector2 = Vector2.INF
var shots_fired: int = 0
var friendly_hits: int = 0
var enemy_hits: int = 0
var is_destroyed: bool = false
# The client draws a host-owned object and keeps its physical obstacle for
# local movement prediction; it must never execute digital damage or fire.
var visual_replica:=false
var _head_visual_tip:=Vector2(30.,0.)


var _volume_sky_shadow:Polygon2D
var _volume_light_occluder:LightOccluder2D

func setup(id: String, mods: Dictionary = {}) -> void:
	var cfg: Dictionary = TURRET_CONFIGS.get(id, {})
	if cfg.is_empty():
		return
	turret_id = id
	branch_id = ""
	branch_accent = Color.WHITE
	_self_destruct_triggered = false
	_barbed_wire_acc = 0.0
	_tracer_timer = 0.0
	_last_attacker_pos = Vector2.INF
	_base_art=load("res://assets/stratagems/visuals/turret_base.svg") as Texture2D
	_barricade_art=load("res://assets/stratagems/visuals/sandbag_wall.svg") as Texture2D
	var art_id:String={"turret_m60":"m60","turret_m2":"m14","turret_mortar":"m79","turret_flamer":"flamethrower_m2a1","turret_rocket":"m72_law"}.get(id,"m60")
	_head_art=load("res://assets/weapons/held_hd/"+art_id+".png") as Texture2D
	if _head_art:
		var img:=_head_art.get_image()
		if img and not img.is_empty():
			if img.is_compressed():img.decompress()
			var used:=img.get_used_rect()
			if used.size.x>0:
				var edge:=used.end.x
				var begin:=maxi(used.position.x,edge-maxi(2,roundi(used.size.x*.02)))
				var total_y:=0.
				var n:=0
				for x in range(begin,edge):
					for y in range(used.position.y,used.end.y):
						if img.get_pixel(x,y).a>=.45:total_y+=float(y)+.5;n+=1
				var uv:=Vector2(float(edge)/float(img.get_width()),(total_y/float(n) if n>0 else float(used.get_center().y))/float(img.get_height()))
				_head_visual_tip=Vector2(-18,-12)+Vector2(49,25)*uv
	turret_name = str(cfg.get("name", id))
	max_hp = float(cfg.get("hp", 100.0))
	hp = max_hp
	max_ammo = int(cfg.get("ammo", 0))
	ammo = max_ammo
	fire_range = float(cfg.get("range", 0.0))
	min_range = float(cfg.get("min_range", 0.0))
	fire_interval = float(cfg.get("interval", 0.2))
	damage = float(cfg.get("damage", 10.0))
	aoe_radius = float(cfg.get("aoe_radius", 0.0))
	cone_angle = float(cfg.get("cone_angle", 0.0))
	turn_speed = float(cfg.get("turn_speed", 5.0))
	is_barricade = bool(cfg.get("is_barricade", false))
	armor_piercing = bool(cfg.get("armor_piercing", false))
	applies_burn = bool(cfg.get("applies_burn", false))
	prioritize_heavy = bool(cfg.get("prioritize_heavy", false))
	projectile_delay = float(cfg.get("projectile_delay", 0.0))
	body_color = cfg.get("color", Color(0.32, 0.42, 0.28))

	add_to_group("turrets")
	if is_barricade:
		add_to_group("barricades")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		if is_barricade:
			var rect := RectangleShape2D.new()
			rect.size = Vector2(110.0, 26.0)
			col.shape = rect
		else:
			var circle := CircleShape2D.new()
			circle.radius = 18.0
			col.shape = circle
		add_child(col)

	if not is_instance_valid(_volume_sky_shadow):
		var width:=105. if is_barricade else 46.
		var height:=20. if is_barricade else 37.
		_volume_sky_shadow=GameGroundShadow.volume_cast(self,"barricade" if is_barricade else "equipment",Vector2(0,17),width,height)
		_volume_light_occluder=GameGroundShadow.body_occluder(self)
		GameGroundShadow.update_body_occluder(_volume_light_occluder,Vector2(0,17),width,maxf(9.,width*.25),GameGroundShadow.FLASHLIGHT_MASK,true)
	if not mods.is_empty():
		apply_branch_mods(mods)
	queue_redraw()


func apply_branch_mods(mods: Dictionary) -> void:
	branch_id = str(mods.get("branch_id", ""))
	var accent_raw = mods.get("accent_color", Color.WHITE)
	if accent_raw is Color:
		branch_accent = accent_raw
	elif accent_raw is String and not str(accent_raw).is_empty():
		branch_accent = Color(str(accent_raw))
	else:
		branch_accent = Color.WHITE

	if branch_id.is_empty():
		queue_redraw()
		return

	match turret_id:
		"turret_flamer":
			if branch_id == "a":
				turn_speed *= 1.8
			elif branch_id == "b":
				fire_range *= 1.4
		"turret_m2":
			if branch_id == "a":
				prioritize_heavy = true
			elif branch_id == "b":
				max_hp *= 1.8
				hp = max_hp
		"barricade_sandbags":
			if branch_id == "a":
				max_hp *= 2.0
				hp = max_hp

	queue_redraw()


func _spawn_blast_visual(world_pos: Vector2, rad: float) -> void:
	if not is_inside_tree():
		return
	var fx_scene = load("res://effects/explosion_fx.tscn")
	if not fx_scene:
		return
	var fx := fx_scene.instantiate() as Node2D
	if not fx:
		return
	fx.global_position = world_pos
	fx.set("max_radius", rad)
	var parent_node: Node = get_parent() if get_parent() else get_tree().current_scene
	if parent_node and is_instance_valid(parent_node):
		parent_node.add_child(fx)


func _trigger_self_destruct(radius: float, blast_dmg: float, apply_burn: bool = false) -> void:
	if _self_destruct_triggered:
		return
	_self_destruct_triggered = true
	_detonate_aoe(global_position, radius, blast_dmg)
	if apply_burn:
		for c in _get_all_living_creatures():
			if c.global_position.distance_to(global_position) <= radius:
				c.apply_status(DamageSystem.STATUS_BURN, BURN_DURATION, self)
	_spawn_blast_visual(global_position, radius)


func _trigger_claymore_blast() -> void:
	if _self_destruct_triggered:
		return
	_self_destruct_triggered = true
	var blast_dir: Vector2 = Vector2.from_angle(aim_angle)
	if _last_attacker_pos != Vector2.INF and _last_attacker_pos.distance_squared_to(global_position) > 1.0:
		blast_dir = (_last_attacker_pos - global_position).normalized()
	var claymore_range: float = 175.0
	var half_cone: float = 0.85
	var claymore_dmg: float = 140.0
	for c in _get_all_living_creatures():
		var to_c: Vector2 = c.global_position - global_position
		var dist: float = to_c.length()
		if dist > claymore_range:
			continue
		if dist <= 32.0 or absf(angle_difference(blast_dir.angle(), to_c.angle())) <= half_cone:
			var push_dir: Vector2 = to_c.normalized() if dist > 0.01 else blast_dir
			c.take_damage(claymore_dmg, self, push_dir * 220.0)
			_record_hit(c)
	_spawn_blast_visual(global_position + blast_dir * 55.0, 110.0)


func take_damage(amount: float, attacker: Node = null, _knockback: Vector2 = Vector2.ZERO) -> void:
	if visual_replica or is_destroyed or amount <= 0.0:
		return
	if is_instance_valid(attacker) and attacker is Node2D:
		_last_attacker_pos = (attacker as Node2D).global_position
	if turret_id == "barricade_sandbags" and branch_id == "b":
		if is_instance_valid(attacker) and attacker is CreatureBase and attacker.is_in_group("enemies") and not (attacker as CreatureBase).is_dead:
			var enemy := attacker as CreatureBase
			enemy.take_damage(12.0, self, (enemy.global_position - global_position).normalized() * 40.0)
			enemy.apply_status(DamageSystem.STATUS_SLOW, 1.2, self)
			_record_hit(enemy)
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0:
		is_destroyed = true
		if turret_id == "turret_m60" and branch_id == "b":
			_trigger_self_destruct(150.0, 125.0, false)
		elif turret_id == "turret_flamer" and branch_id == "a":
			_trigger_self_destruct(140.0, 110.0, true)
		elif turret_id == "barricade_sandbags" and branch_id == "b":
			_trigger_claymore_blast()
		destroyed.emit(turret_id)
		queue_free()
	else:
		queue_redraw()


func _physics_process(delta: float) -> void:
	tick_turret(delta)


func tick_turret(delta: float) -> void:
	if visual_replica:
		_muzzle_flash=maxf(0.,_muzzle_flash-delta)
		queue_redraw()
		return
	if is_destroyed:
		return

	if _fire_cd > 0.0:
		_fire_cd = maxf(0.0, _fire_cd - delta)
	if _muzzle_flash > 0.0:
		_muzzle_flash = maxf(0.0, _muzzle_flash - delta)
	if _tracer_timer > 0.0:
		_tracer_timer = maxf(0.0, _tracer_timer - delta)

	_tick_shells(delta)
	_tick_burns(delta)

	if is_barricade:
		if turret_id == "barricade_sandbags" and branch_id == "b":
			_tick_barbed_wire(delta)
		queue_redraw()
		return

	if ammo == 0:
		queue_redraw()
		return

	var target := _find_target()
	if target == null:
		queue_redraw()
		return

	var to_target: Vector2 = target.global_position - global_position
	var desired_angle: float = to_target.angle()
	var diff: float = angle_difference(aim_angle, desired_angle)
	var step: float = turn_speed * delta
	if absf(diff) <= step:
		aim_angle = desired_angle
	else:
		aim_angle += signf(diff) * step

	if absf(angle_difference(aim_angle, desired_angle)) <= 0.35 and _fire_cd <= 0.0:
		if turret_id == "turret_m60" and branch_id == "a" and _has_player_on_aim_line():
			queue_redraw()
			return
		_fire_at(target)

	queue_redraw()


func _has_player_on_aim_line() -> bool:
	if not is_inside_tree():
		return false
	var dir: Vector2 = Vector2.from_angle(aim_angle)
	var ray_end: Vector2 = global_position + dir * fire_range
	for node in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(node) or not (node is CreatureBase):
			continue
		var p := node as CreatureBase
		if p.is_dead:
			continue
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(p.global_position, global_position, ray_end)
		if p.global_position.distance_to(closest) <= HIT_RADIUS + 8.0:
			return true
	return false


func _tick_barbed_wire(delta: float) -> void:
	if not is_inside_tree():
		return
	_barbed_wire_acc += delta
	if _barbed_wire_acc < 0.4:
		return
	_barbed_wire_acc = 0.0
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is CreatureBase):
			continue
		var c := node as CreatureBase
		if c.is_dead:
			continue
		if c.global_position.distance_to(global_position) <= 72.0:
			var push_dir: Vector2 = (c.global_position - global_position).normalized()
			c.take_damage(10.0, self, push_dir * 30.0)
			c.apply_status(DamageSystem.STATUS_SLOW, 1.0, self)
			_record_hit(c)


func _tick_shells(delta: float) -> void:
	var i := _pending_shells.size() - 1
	while i >= 0:
		var shell: Dictionary = _pending_shells[i]
		var t: float = float(shell.get("timer", 0.0)) - delta
		shell["timer"] = t
		if t <= 0.0:
			var pos: Vector2 = shell.get("pos", global_position)
			var rad: float = float(shell.get("radius", aoe_radius))
			var dmg: float = float(shell.get("damage", damage))
			_pending_shells.remove_at(i)
			_detonate_aoe(pos, rad, dmg)
		i -= 1


func _tick_burns(delta: float) -> void:
	if _burn_targets.is_empty():
		return
	var to_remove: Array = []
	for key in _burn_targets.keys():
		var entry: Dictionary = _burn_targets[key]
		var node = entry.get("node", null)
		var rem: float = float(entry.get("time", 0.0)) - delta
		if not is_instance_valid(node) or not (node is CreatureBase) or (node as CreatureBase).is_dead or rem <= 0.0:
			to_remove.append(key)
			continue
		entry["time"] = rem
		(node as CreatureBase).take_damage(BURN_DPS * delta, self, Vector2.ZERO)
	for key in to_remove:
		_burn_targets.erase(key)


func _find_target() -> CreatureBase:
	if not is_inside_tree():
		return null
	var enemies := get_tree().get_nodes_in_group("enemies")
	var best: CreatureBase = null
	var best_dist: float = INF
	var best_hp: float = -1.0

	for node in enemies:
		if not is_instance_valid(node) or not (node is CreatureBase):
			continue
		var c := node as CreatureBase
		if c.is_dead:
			continue
		var d: float = global_position.distance_to(c.global_position)
		if d < min_range or d > fire_range:
			continue
		if prioritize_heavy:
			if c.max_health > best_hp or (is_equal_approx(c.max_health, best_hp) and d < best_dist):
				best = c
				best_hp = c.max_health
				best_dist = d
		else:
			if d < best_dist:
				best = c
				best_dist = d
	return best


func _get_all_living_creatures() -> Array[CreatureBase]:
	var result: Array[CreatureBase] = []
	if not is_inside_tree():
		return result
	var tree := get_tree()
	var seen: Dictionary = {}
	for group_name in ["enemies", "players"]:
		for node in tree.get_nodes_in_group(group_name):
			if not is_instance_valid(node) or not (node is CreatureBase):
				continue
			var nid: int = node.get_instance_id()
			if seen.has(nid):
				continue
			seen[nid] = true
			var c := node as CreatureBase
			if not c.is_dead:
				result.append(c)
	return result


func _fire_at(target: CreatureBase) -> void:
	_fire_cd = fire_interval
	_muzzle_flash = 0.08
	shots_fired += 1

	if ammo > 0:
		ammo -= 1
		if ammo == 0:
			ammo_depleted.emit(turret_id)
			if turret_id == "turret_m60" and branch_id == "b":
				_trigger_self_destruct(150.0, 125.0, false)

	var target_pos: Vector2 = target.global_position

	if aoe_radius > 0.0 and projectile_delay > 0.0:
		_pending_shells.append({
			"pos": target_pos,
			"timer": projectile_delay,
			"radius": aoe_radius,
			"damage": damage
		})
	elif applies_burn and cone_angle > 0.0:
		_fire_flamer_cone()
	else:
		_fire_bullet_ray()

	fired.emit(turret_id, target_pos)


func _fire_bullet_ray() -> void:
	var dir: Vector2 = Vector2.from_angle(aim_angle)
	var ray_end: Vector2 = global_position + dir * fire_range
	var hits: Array[Dictionary] = []

	for c in _get_all_living_creatures():
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(c.global_position, global_position, ray_end)
		var dist_to_ray: float = c.global_position.distance_to(closest)
		if dist_to_ray <= HIT_RADIUS:
			hits.append({
				"creature": c,
				"dist": global_position.distance_to(c.global_position)
			})

	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) < float(b["dist"])
	)

	var max_hits: int = 2 if armor_piercing else 1
	var furthest_end: Vector2 = ray_end
	for i in mini(max_hits, hits.size()):
		var c: CreatureBase = hits[i]["creature"]
		c.take_damage(damage, self, dir * 60.0)
		_record_hit(c)
		furthest_end = c.global_position
	if turret_id == "turret_m2" and branch_id == "a":
		_tracer_end_local = furthest_end - global_position
		_tracer_color = Color(1.0, 0.9, 0.22, 0.92)
		_tracer_timer = 0.14


func _fire_flamer_cone() -> void:
	for c in _get_all_living_creatures():
		if turret_id == "turret_flamer" and branch_id == "b" and c.is_in_group("players"):
			continue
		var to_c: Vector2 = c.global_position - global_position
		var d: float = to_c.length()
		if d > fire_range:
			continue
		if absf(angle_difference(aim_angle, to_c.angle())) <= cone_angle:
			c.take_damage(damage, self, to_c.normalized() * 20.0)
			c.apply_status(DamageSystem.STATUS_BURN, BURN_DURATION, self)
			_burn_targets[c.get_instance_id()] = {"node": c, "time": BURN_DURATION}
			_record_hit(c)
	var nm := get_node_or_null("/root/NetworkManager")
	if not (nm and nm.is_client()) and is_inside_tree():
		var room := get_tree().get_first_node_in_group("environment_reactive_room")
		if is_instance_valid(room) and room.has_method("react_vegetation"):
			room.react_vegetation(global_position + Vector2.from_angle(aim_angle) * (fire_range * 0.55), 54.0, "fire", true)


func _detonate_aoe(pos: Vector2, rad: float, dmg: float) -> void:
	for c in _get_all_living_creatures():
		var d: float = c.global_position.distance_to(pos)
		if d <= rad:
			var push_dir: Vector2 = (c.global_position - pos).normalized()
			c.take_damage(dmg, self, push_dir * 120.0)
			_record_hit(c)


func _record_hit(c: CreatureBase) -> void:
	if c.is_in_group("players"):
		friendly_hits += 1
	elif c.is_in_group("enemies"):
		enemy_hits += 1


func network_visual_state()->PackedFloat32Array:
	return PackedFloat32Array([hp,max_hp,float(ammo),float(max_ammo),aim_angle,float(shots_fired),_muzzle_flash])

func apply_network_visual(state:PackedFloat32Array)->void:
	if not visual_replica or state.size()!=7:return
	hp=maxf(0.,state[0]);max_hp=maxf(1.,state[1])
	ammo=int(state[2]);max_ammo=int(state[3]);aim_angle=state[4]
	var count:=int(state[5])
	if count>shots_fired:_muzzle_flash=maxf(.08,state[6])
	shots_fired=count
	queue_redraw()


func _draw() -> void:
	var has_branch := not branch_id.is_empty()
	var accent := branch_accent if branch_accent != Color.WHITE else (Color(0.35, 0.95, 0.45) if branch_id == "a" else Color(1.0, 0.4, 0.25))
	if is_barricade:
		draw_texture_rect(GameGroundShadow.CONTACT,Rect2(-57,11,114,15),false)
		if _barricade_art:
			draw_texture_rect(_barricade_art,Rect2(-57,-20,114,39),false)
		if has_branch:
			draw_rect(Rect2(-50, 13, 100, 3.0), Color(accent.r, accent.g, accent.b, 0.78))
		if turret_id == "barricade_sandbags" and branch_id == "b":
			# Barbed wire coils and spikes along the barricade front/top.
			var wire_col := Color(0.75, 0.78, 0.82, 0.92)
			var pts := PackedVector2Array()
			for i in range(11):
				var wx: float = -50.0 + float(i) * 10.0
				var wy: float = -18.0 + (-5.0 if i % 2 == 0 else 2.0)
				pts.append(Vector2(wx, wy))
				draw_line(Vector2(wx, wy), Vector2(wx - 2.5, wy - 5.5), wire_col, 1.5, true)
				draw_line(Vector2(wx, wy), Vector2(wx + 2.5, wy - 5.5), wire_col, 1.5, true)
			draw_polyline(pts, Color(0.55, 0.58, 0.62, 0.9), 1.8, true)
			# Claymore mine box on front face.
			draw_rect(Rect2(-7, -2, 14, 8), Color(0.22, 0.32, 0.18, 0.95))
			draw_circle(Vector2(0, 2), 2.2, Color(0.95, 0.2, 0.15, 0.95))
	else:
		draw_texture_rect(GameGroundShadow.CONTACT,Rect2(-25,13,50,15),false)
		if has_branch:
			draw_arc(Vector2(0, 6), 24.0, 0.0, TAU, 28, Color(accent.r, accent.g, accent.b, 0.72), 2.4, true)
		if _base_art:
			draw_texture_rect(_base_art,Rect2(-26,-23,52,46),false,body_color.lightened(.65))
		if _tracer_timer > 0.0:
			var ta := clampf(_tracer_timer / 0.14, 0.0, 1.0)
			var t_col := Color(_tracer_color.r, _tracer_color.g, _tracer_color.b, _tracer_color.a * ta)
			draw_line(Vector2(0, -8), _tracer_end_local, t_col, 2.4, true)
		draw_set_transform(Vector2(0,-8),aim_angle)
		# Laser sight line for IFF / sniper branches.
		if (turret_id == "turret_m60" and branch_id == "a") or (turret_id == "turret_rocket" and branch_id == "b"):
			var laser_col := Color(0.25, 1.0, 0.35, 0.55) if turret_id == "turret_m60" else Color(1.0, 0.22, 0.22, 0.6)
			draw_line(_head_visual_tip, _head_visual_tip + Vector2(minf(fire_range * 0.65, 240.0), 0.0), laser_col, 1.6, true)
		if _head_art:
			draw_texture_rect(_head_art,Rect2(-18,-12,49,25),false)
		# Front steel shield arc for turret_m2 branch "b".
		if turret_id == "turret_m2" and branch_id == "b":
			draw_arc(Vector2.ZERO, 24.0, -0.85, 0.85, 14, Color(0.18, 0.22, 0.24, 0.95), 6.5, true)
			draw_arc(Vector2.ZERO, 24.0, -0.82, 0.82, 14, Color(0.72, 0.78, 0.82, 0.95), 3.6, true)
		if _muzzle_flash>0.:
			var a:=clampf(_muzzle_flash/.08,0.,1.)
			var tip:=_head_visual_tip
			if turret_id == "turret_flamer" and branch_id == "b":
				# Blue flame cone for flamer branch "b".
				var cone_len: float = minf(fire_range * 0.65, 165.0)
				var spread_y: float = cone_len * tan(cone_angle * 0.65)
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(cone_len, -spread_y), tip + Vector2(cone_len * 1.08, 0.0), tip + Vector2(cone_len, spread_y)]), Color(0.18, 0.62, 1.0, 0.52 * a))
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(cone_len * 0.6, -spread_y * 0.45), tip + Vector2(cone_len * 0.72, 0.0), tip + Vector2(cone_len * 0.6, spread_y * 0.45)]), Color(0.78, 0.96, 1.0, 0.85 * a))
			else:
				# Purely cosmetic, faceted flicker at the actual game image edge.
				draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(6,-4),tip+Vector2(17,0),tip+Vector2(8,3)]),Color(1.,.57,.20,a))
				draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(6,-2),tip+Vector2(12,0),tip+Vector2(5,2)]),Color(1.,.93,.67,a))
		draw_set_transform(Vector2.ZERO)
		# Red self-destruct beacon dot for turret_m60 branch "b".
		if turret_id == "turret_m60" and branch_id == "b":
			draw_circle(Vector2(0, -14), 5.5, Color(1.0, 0.15, 0.12, 0.35))
			draw_circle(Vector2(0, -14), 3.0, Color(1.0, 0.2, 0.16, 0.98))

	# HP bar
	if max_hp > 0.0:
		var hp_ratio: float = clampf(hp / max_hp, 0.0, 1.0)
		var bar_w := 40.0 if not is_barricade else 70.0
		var bar_y := -26.0
		draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w, 4.0), Color(0.1, 0.1, 0.1, 0.8))
		draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * hp_ratio, 4.0), Color(0.3, 0.9, 0.35))

	# Ammo bar
	if not is_barricade and max_ammo > 0:
		var am_ratio: float = clampf(float(ammo) / float(max_ammo), 0.0, 1.0)
		var bar_w := 40.0
		var bar_y := -20.0
		draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w, 3.0), Color(0.1, 0.1, 0.1, 0.8))
		draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * am_ratio, 3.0), Color(0.95, 0.82, 0.25))
