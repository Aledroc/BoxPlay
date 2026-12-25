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

func setup(id: String) -> void:
	var cfg: Dictionary = TURRET_CONFIGS.get(id, {})
	if cfg.is_empty():
		return
	turret_id = id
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
	queue_redraw()


func take_damage(amount: float, _attacker: Node = null, _knockback: Vector2 = Vector2.ZERO) -> void:
	if visual_replica or is_destroyed or amount <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0:
		is_destroyed = true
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

	_tick_shells(delta)
	_tick_burns(delta)

	if is_barricade or ammo == 0:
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
		_fire_at(target)

	queue_redraw()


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
	for i in mini(max_hits, hits.size()):
		var c: CreatureBase = hits[i]["creature"]
		c.take_damage(damage, self, dir * 60.0)
		_record_hit(c)


func _fire_flamer_cone() -> void:
	for c in _get_all_living_creatures():
		var to_c: Vector2 = c.global_position - global_position
		var d: float = to_c.length()
		if d > fire_range:
			continue
		if absf(angle_difference(aim_angle, to_c.angle())) <= cone_angle:
			c.take_damage(damage, self, to_c.normalized() * 20.0)
			_burn_targets[c.get_instance_id()] = {"node": c, "time": BURN_DURATION}
			_record_hit(c)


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
	if is_barricade:
		draw_texture_rect(GameGroundShadow.CONTACT,Rect2(-57,11,114,15),false)
		if _barricade_art:
			draw_texture_rect(_barricade_art,Rect2(-57,-20,114,39),false)
	else:
		draw_texture_rect(GameGroundShadow.CONTACT,Rect2(-25,13,50,15),false)
		if _base_art:
			draw_texture_rect(_base_art,Rect2(-26,-23,52,46),false,body_color.lightened(.65))
		draw_set_transform(Vector2(0,-8),aim_angle)
		if _head_art:
			draw_texture_rect(_head_art,Rect2(-18,-12,49,25),false)
		if _muzzle_flash>0.:
			var a:=clampf(_muzzle_flash/.08,0.,1.)
			var tip:=_head_visual_tip
			# Purely cosmetic, faceted flicker at the actual game image edge.
			draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(6,-4),tip+Vector2(17,0),tip+Vector2(8,3)]),Color(1.,.57,.20,a))
			draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(6,-2),tip+Vector2(12,0),tip+Vector2(5,2)]),Color(1.,.93,.67,a))
		draw_set_transform(Vector2.ZERO)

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
