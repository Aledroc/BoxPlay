class_name StrikeEffect
extends Node2D

const FieldArt = preload("res://assets/stratagems/visuals/field_art.gd")

## Active airstrike / artillery / support effect spawned by StratagemController.
## From DESIGN_HD1_VIETNAM.md §10.2. Always applies friendly fire where appropriate.

signal completed(strike_id: String)

const NAPALM_LENGTH := 600.0
const NAPALM_HALF_WIDTH := 30.0
const NAPALM_DURATION := 12.0
const NAPALM_DPS := 10.0
const NAPALM_DAMAGE_INTERVAL := 0.25
const NAPALM_SHADER := preload("res://entities/strikes/napalm_fire.gdshader")
static var _ember_texture: ImageTexture = null

const B52_RADIUS := 500.0
const B52_BLAST_RADIUS := 90.0
const B52_BLAST_DAMAGE := 200.0
const B52_BLAST_COUNT := 12
const B52_DURATION := 2.4

const SPOOKY_RADIUS := 400.0
const SPOOKY_DURATION := 15.0
const SPOOKY_INTERVAL := 0.3
const SPOOKY_DAMAGE := 25.0

const ARTY_RADIUS := 250.0
const ARTY_BLAST_RADIUS := 70.0
const ARTY_BLAST_DAMAGE := 150.0
const ARTY_SHELL_COUNT := 8
const ARTY_INTERVAL := 0.6

const FLARE_RADIUS := 800.0
const FLARE_DURATION := 60.0

const BIRD_DOG_RADIUS := 1500.0

const AGENT_ORANGE_RADIUS := 300.0
const AGENT_ORANGE_DURATION := 20.0
const AGENT_ORANGE_RISE_DELAY := 3.0
const AGENT_ORANGE_DPS := 8.0
const AGENT_ORANGE_DAMAGE_INTERVAL := 0.5

var strike_id: String = ""
var branch_id: String = ""
var branch_accent: Color = Color.WHITE
# Game-only host effect profile; network replicas merely display the result.
var visual_replica:=false
var game_duration_mult:=1.
var game_light_radius_mult:=1.
var game_reveal_mult:=1.
var game_event_bonus:=0
var _visual_flash_sequence:=0
var _last_replica_impact:=0
var origin_pos: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var strike_dir: Vector2 = Vector2.RIGHT

var elapsed: float = 0.0
var is_finished: bool = false
var _event_timer: float = 0.0
var _events_fired: int = 0
var _flashes: Array[Dictionary] = []
var _tracked_enemies: Dictionary = {}
var _pending_rises: Array[Dictionary] = []
var _napalm_tick_acc: float = 0.0
var _mist: ColorRect

func _create_mist() -> void:
	_mist=FieldArt.mist_layer(self,AGENT_ORANGE_DURATION*game_duration_mult)
	_mist.size=Vector2.ONE*AGENT_ORANGE_RADIUS*2.6
	_mist.position=-_mist.size*.5
	_mist.z_index=4
	(_mist.material as ShaderMaterial).set_shader_parameter("age",elapsed)

var _agent_orange_tick_acc: float = 0.0
var _napalm_mat: ShaderMaterial = null
var _napalm_embers: CPUParticles2D = null

var hits_enemies: int = 0
var hits_players: int = 0
var vegetation_removed: int = 0
var rises_scheduled: int = 0


func setup(id: String, origin: Vector2, target: Vector2,mods:Dictionary={}) -> void:
	strike_id = id
	branch_id = str(mods.get("branch_id", ""))
	var accent_raw = mods.get("accent_color", Color.WHITE)
	if accent_raw is Color:
		branch_accent = accent_raw
	elif accent_raw is String and not str(accent_raw).is_empty():
		branch_accent = Color(str(accent_raw))
	else:
		branch_accent = Color.WHITE
	game_duration_mult=clampf(float(mods.get("duration_mult",1.)),1.,2.)
	game_light_radius_mult=clampf(float(mods.get("light_radius_mult",1.)),1.,2.)
	game_reveal_mult=clampf(float(mods.get("reveal_mult",1.)),1.,2.)
	game_event_bonus=clampi(int(mods.get("event_bonus",0)),0,3)
	origin_pos = origin
	target_pos = target
	global_position = target
	var d: Vector2 = target - origin
	if d.length_squared() > 1.0:
		strike_dir = d.normalized()
	else:
		strike_dir = Vector2.RIGHT

	elapsed = 0.0
	is_finished = false
	_event_timer = 0.0
	_events_fired = 0
	_flashes.clear();_visual_flash_sequence=0
	_tracked_enemies.clear()
	_pending_rises.clear()
	_napalm_tick_acc = 0.0
	_agent_orange_tick_acc = 0.0

	match strike_id:
		"napalm_f4":
			_create_napalm_visual()
			var veg_half_w: float = _napalm_half_width() + 4.0
			if is_inside_tree():
				var room:=get_tree().get_first_node_in_group("environment_reactive_room")
				if room:
					for n in range(-5,6):
						room.call_deferred("react_vegetation",target_pos+strike_dir*float(n)*NAPALM_LENGTH/10.0,veg_half_w,"fire")
			if branch_id == "b":
				# Fast Intercept: immediate high-damage shockwave burst on arrival.
				_detonate_aoe(target_pos, 145.0, 150.0)
				_add_flash(target_pos, 150.0, Color(1.0, 0.88, 0.38, 0.95), 0.45)
				_add_flash(target_pos - strike_dir * 110.0, 85.0, Color(1.0, 0.72, 0.22, 0.8), 0.35)
				_add_flash(target_pos + strike_dir * 110.0, 85.0, Color(1.0, 0.72, 0.22, 0.8), 0.35)
		"ac47_spooky":
			if branch_id == "a":
				var l := LocalLight.attach(self, Color(1.0, 0.86, 0.48), SPOOKY_RADIUS * 1.15, 1.25)
				if l:
					l.name = "SpookySectorLight"
		"flare":
			add_to_group("flares")
			_create_flare_light()
			if branch_id == "b":
				_trigger_flare_strobe()
		"bird_dog":
			_trigger_bird_dog()
			is_finished = true
			completed.emit(strike_id)
			queue_free()
		"agent_orange":
			_create_mist()
			_remove_vegetation_in_radius(target_pos, AGENT_ORANGE_RADIUS)
			if is_inside_tree():
				var room:=get_tree().get_first_node_in_group("environment_reactive_room")
				if room:
					room.call_deferred("react_vegetation",target_pos,AGENT_ORANGE_RADIUS,"poison")

	if strike_id != "napalm_f4" or not _flashes.is_empty():
		queue_redraw()


func _physics_process(delta: float) -> void:
	tick_strike(delta)


func tick_strike(delta: float) -> void:
	if visual_replica:
		elapsed+=delta;_tick_flashes(delta)
		if strike_id=="napalm_f4":_tick_napalm(delta)
		queue_redraw()
		return
	if is_finished:
		return

	elapsed += delta
	_tick_flashes(delta)

	match strike_id:
		"napalm_f4":
			_tick_napalm(delta)
		"b52":
			_tick_b52(delta)
		"ac47_spooky":
			_tick_spooky(delta)
		"artillery_105":
			_tick_artillery(delta)
		"flare":
			if elapsed >= _flare_duration():
				_finish()
		"agent_orange":
			_tick_agent_orange(delta)
		_:
			_finish()

	if strike_id != "napalm_f4" or not _flashes.is_empty():
		queue_redraw()


func _finish() -> void:
	if is_finished:
		return
	is_finished = true
	completed.emit(strike_id)
	queue_free()


func _tick_flashes(delta: float) -> void:
	var i := _flashes.size() - 1
	while i >= 0:
		var f: Dictionary = _flashes[i]
		f["life"] = float(f.get("life", 0.0)) - delta
		if float(f["life"]) <= 0.0:
			_flashes.remove_at(i)
		i -= 1


func _add_flash(world_pos: Vector2, radius: float, color: Color, life: float = 0.35) -> void:
	_visual_flash_sequence+=1
	_flashes.append({
		"seq":_visual_flash_sequence,
		"local_pos": world_pos - global_position,
		"radius": radius,
		"color": color,
		"life": life,
		"max_life": life
	})


func _napalm_half_width() -> float:
	return NAPALM_HALF_WIDTH * (1.6 if branch_id == "a" else 1.0)


func _napalm_duration() -> float:
	return NAPALM_DURATION * game_duration_mult * (1.35 if branch_id == "a" else 1.0)


func _flare_light_radius() -> float:
	return FLARE_RADIUS * game_light_radius_mult * (1.6 if branch_id == "a" else 1.0)


func _flare_duration() -> float:
	return FLARE_DURATION * game_duration_mult * (1.6 if branch_id == "a" else 1.0)


func _spooky_duration() -> float:
	return SPOOKY_DURATION * game_duration_mult * (1.5 if branch_id == "a" else 1.0)


func _trigger_flare_strobe() -> void:
	const STROBE_RADIUS := 260.0
	_add_flash(target_pos, STROBE_RADIUS, Color(0.92, 0.98, 1.0, 0.95), 0.55)
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is CreatureBase):
			continue
		var c := node as CreatureBase
		if c.is_dead:
			continue
		if c.global_position.distance_to(target_pos) <= STROBE_RADIUS:
			c.apply_stun(2.5)
			c.apply_status(DamageSystem.STATUS_SLOW, 4.0, self)


func _sync_napalm_presentation()->void:
	var dur: float = _napalm_duration()
	if _napalm_mat != null:
		_napalm_mat.set_shader_parameter("sweep", clampf(elapsed / 0.45, 0.0, 1.0))
		_napalm_mat.set_shader_parameter("intensity", clampf((dur - elapsed) / 2.2, 0.0, 1.0))
	if _napalm_embers != null and elapsed >= dur - 1.5:
		_napalm_embers.emitting = false


func _tick_napalm(delta: float) -> void:
	_sync_napalm_presentation()

	_napalm_tick_acc += delta
	if _napalm_tick_acc >= NAPALM_DAMAGE_INTERVAL:
		var seg_start: Vector2 = target_pos - strike_dir * (NAPALM_LENGTH * 0.5)
		var seg_end := seg_start + strike_dir * NAPALM_LENGTH * clampf(elapsed/.45,0.,1.)
		var dmg: float = NAPALM_DPS * _napalm_tick_acc
		var half_w: float = _napalm_half_width()
		var half_w_sq: float = half_w * half_w
		_napalm_tick_acc = 0.0

		for c in _get_all_living_creatures():
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(c.global_position, seg_start, seg_end)
			if c.global_position.distance_squared_to(closest) <= half_w_sq:
				if visual_replica:
					if c.is_in_group("enemies"):
						preload("res://effects/actor_burn.gd").attach(c,DamageSystem.BURN_DURATION)
					continue
				c.take_damage(dmg, self, Vector2.ZERO)
				if c.is_in_group("enemies") and not c.is_dead:
					c.apply_status(DamageSystem.STATUS_BURN,DamageSystem.BURN_DURATION,self)
				_record_hit(c)

	if not visual_replica and elapsed >= _napalm_duration():
		_finish()


func _create_napalm_visual() -> void:
	var old_vis := get_node_or_null("NapalmVisual")
	if old_vis != null:
		old_vis.queue_free()

	var vis := Node2D.new()
	vis.name = "NapalmVisual"
	vis.rotation = strike_dir.angle()
	vis.z_index = -1
	add_child(vis)

	var half_w: float = _napalm_half_width()
	var rect_w: float = NAPALM_LENGTH + 90.0
	var rect_h: float = half_w * 3.8
	var fire_rect := ColorRect.new()
	fire_rect.size = Vector2(rect_w, rect_h)
	fire_rect.position = Vector2(-rect_w * 0.5, -rect_h * 0.5)
	fire_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_napalm_mat = ShaderMaterial.new()
	_napalm_mat.shader = NAPALM_SHADER
	_napalm_mat.set_shader_parameter("intensity", 1.0)
	_napalm_mat.set_shader_parameter("sweep", 0.0)
	_napalm_mat.set_shader_parameter("seed_offset", randf() * 100.0)
	fire_rect.material = _napalm_mat
	vis.add_child(fire_rect)

	if _ember_texture == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var d: float = Vector2(x - 7.5, y - 7.5).length() / 7.5
				var a: float = clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 0.85, 0.4, a * a))
		_ember_texture = ImageTexture.create_from_image(img)

	var embers := CPUParticles2D.new()
	embers.texture = _ember_texture
	embers.amount = 42 if branch_id == "a" else 28
	embers.lifetime = 0.9
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(NAPALM_LENGTH * 0.46, half_w * 0.65)
	embers.direction = Vector2(0.0, -1.0)
	embers.spread = 45.0
	embers.gravity = Vector2(0.0, -45.0)
	embers.initial_velocity_min = 12.0
	embers.initial_velocity_max = 42.0
	embers.scale_amount_min = 0.35
	embers.scale_amount_max = 0.85
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.92, 0.45, 0.95))
	grad.set_color(1, Color(0.95, 0.25, 0.04, 0.0))
	embers.color_ramp = grad
	vis.add_child(embers)
	_napalm_embers = embers


func _tick_b52(delta: float) -> void:
	_event_timer -= delta
	var total_blasts: int = B52_BLAST_COUNT + (4 if branch_id == "a" else 0)
	var total_dur: float = B52_DURATION * (1.25 if branch_id == "a" else 1.0)
	var interval: float = total_dur / float(total_blasts)
	if _events_fired < total_blasts and _event_timer <= 0.0:
		_event_timer = interval
		var blast_pos: Vector2
		if branch_id == "a":
			# Rolling Thunder: extended carpet strip along strike_dir.
			var progress: float = (float(_events_fired) / maxf(1.0, float(total_blasts - 1))) - 0.5
			var strip_len: float = B52_RADIUS * 1.65
			var perp := strike_dir.orthogonal()
			blast_pos = target_pos + strike_dir * (progress * strip_len) + perp * randf_range(-B52_RADIUS * 0.42, B52_RADIUS * 0.42)
		else:
			var ang: float = randf() * TAU
			var dist: float = sqrt(randf()) * B52_RADIUS
			blast_pos = target_pos + Vector2.from_angle(ang) * dist
		var blast_dmg: float = B52_BLAST_DAMAGE * (1.6 if branch_id == "b" else 1.0)
		_detonate_aoe(blast_pos, B52_BLAST_RADIUS, blast_dmg)
		if branch_id == "b":
			_add_flash(blast_pos, B52_BLAST_RADIUS * 1.15, Color(1.0, 0.96, 0.72, 0.92), 0.5)
		else:
			_add_flash(blast_pos, B52_BLAST_RADIUS, Color(1.0, 0.55, 0.12, 0.75), 0.45)
		_events_fired += 1

	if _events_fired >= total_blasts and _flashes.is_empty():
		_finish()


func _tick_spooky(delta: float) -> void:
	_event_timer -= delta
	var spooky_dur: float = _spooky_duration()
	if _event_timer <= 0.0 and elapsed < spooky_dur:
		_event_timer = SPOOKY_INTERVAL
		var target := _find_nearest_enemy(target_pos, SPOOKY_RADIUS)
		if target != null:
			_events_fired += 1
			if branch_id == "b" and (_events_fired % 5) == 0:
				# AC-130: every 5th shot fires an explosive AoE shell with gold-orange flash.
				_detonate_aoe(target.global_position, 78.0, SPOOKY_DAMAGE * 2.8)
				_add_flash(target.global_position, 78.0, Color(1.0, 0.72, 0.16, 0.92), 0.38)
				_add_flash(target.global_position, 34.0, Color(1.0, 0.95, 0.65, 0.95), 0.24)
			else:
				target.take_damage(SPOOKY_DAMAGE, self, Vector2.ZERO)
				_record_hit(target)
				_add_flash(target.global_position, 18.0, Color(1.0, 0.92, 0.35, 0.9), 0.18)

	if elapsed >= spooky_dur:
		_finish()


func _tick_artillery(delta: float) -> void:
	_event_timer -= delta
	var total_shells: int = ARTY_SHELL_COUNT + game_event_bonus + (4 if branch_id == "a" else 0)
	if _events_fired < total_shells and _event_timer <= 0.0:
		_event_timer = ARTY_INTERVAL
		var blast_pos: Vector2
		if branch_id == "a":
			# Creeping Barrage: walks impacts forward along strike_dir.
			var creep_offset: float = float(_events_fired) * 55.0 - 110.0
			var perp := strike_dir.orthogonal()
			blast_pos = target_pos + strike_dir * (creep_offset + randf_range(-28.0, 28.0)) + perp * randf_range(-ARTY_RADIUS * 0.48, ARTY_RADIUS * 0.48)
		else:
			var scatter_rad: float = ARTY_RADIUS * (0.65 if branch_id == "b" else 1.0)
			var ang: float = randf() * TAU
			var dist: float = sqrt(randf()) * scatter_rad
			blast_pos = target_pos + Vector2.from_angle(ang) * dist
		var shell_dmg: float = ARTY_BLAST_DAMAGE * (1.35 if branch_id == "b" else 1.0)
		_detonate_aoe(blast_pos, ARTY_BLAST_RADIUS, shell_dmg)
		_add_flash(blast_pos, ARTY_BLAST_RADIUS, Color(1.0, 0.68, 0.2, 0.8), 0.4)
		# Same gameplay event and existing flash lifetime; separate cosmetic art.
		if is_inside_tree() and get_parent():
			GameArtilleryImpact.spawn(get_parent(),blast_pos,ARTY_BLAST_RADIUS)
		_events_fired += 1

	if _events_fired >= total_shells and _flashes.is_empty():
		_finish()


func _tick_agent_orange(delta: float) -> void:
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or not (node is CreatureBase):
				continue
			var c := node as CreatureBase
			var nid: int = c.get_instance_id()
			var inside: bool = c.global_position.distance_to(target_pos) <= AGENT_ORANGE_RADIUS
			if inside and not c.is_dead:
				_tracked_enemies[nid] = {"node": c, "pos": c.global_position}
			elif _tracked_enemies.has(nid) and c.is_dead:
				var death_pos: Vector2 = c.global_position
				_tracked_enemies.erase(nid)
				c.set_meta("rise_again", true)
				_pending_rises.append({"pos": death_pos, "timer": AGENT_ORANGE_RISE_DELAY})
				rises_scheduled += 1

		if branch_id == "a" or branch_id == "b":
			_agent_orange_tick_acc += delta
			if _agent_orange_tick_acc >= AGENT_ORANGE_DAMAGE_INTERVAL:
				var tick_dt: float = _agent_orange_tick_acc
				_agent_orange_tick_acc = 0.0
				var dps: float = AGENT_ORANGE_DPS * (1.35 if branch_id == "a" else 1.0)
				for c in _get_all_living_creatures():
					if c.global_position.distance_to(target_pos) > AGENT_ORANGE_RADIUS:
						continue
					if c.is_in_group("players"):
						var ff_mult: float = 0.2 if branch_id == "b" else 1.0
						c.take_damage(dps * tick_dt * ff_mult, self, Vector2.ZERO)
						_record_hit(c)
					else:
						c.take_damage(dps * tick_dt, self, Vector2.ZERO)
						_record_hit(c)
						if branch_id == "b":
							c.apply_status(DamageSystem.STATUS_SLOW, 1.5, self)
							c.mist_expiry_frame = Engine.get_physics_frames() + 60

	var i := _pending_rises.size() - 1
	while i >= 0:
		var r: Dictionary = _pending_rises[i]
		var t: float = float(r.get("timer", 0.0)) - delta
		r["timer"] = t
		if t <= 0.0:
			_pending_rises.remove_at(i)
			# TODO: spawn zombie via mission_world spawner API if available.
		i -= 1

	if elapsed >= (AGENT_ORANGE_DURATION*game_duration_mult) and _pending_rises.is_empty():
		_finish()


func _create_flare_light() -> void:
	var light_col := Color(1.0, 0.98, 0.78) if branch_id == "a" else Color(1.0, 0.92, 0.55)
	var light_energy := 1.85 if branch_id == "a" else 1.5
	var l:=LocalLight.attach(self,light_col,_flare_light_radius(),light_energy)
	if l:
		l.name="FlareLight"


func _trigger_bird_dog() -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	for node in tree.get_nodes_in_group("enemies"):
		if is_instance_valid(node) and node is Node2D:
			if (node as Node2D).global_position.distance_to(target_pos) <= (BIRD_DOG_RADIUS*game_reveal_mult):
				node.set_meta("revealed", true)
	var parent_world := get_parent()
	if parent_world != null:
		if parent_world.has_method("reveal_area"):
			parent_world.reveal_area(target_pos, (BIRD_DOG_RADIUS*game_reveal_mult))
		elif parent_world.get_parent() != null and parent_world.get_parent().has_method("reveal_area"):
			parent_world.get_parent().reveal_area(target_pos, (BIRD_DOG_RADIUS*game_reveal_mult))


func _remove_vegetation_in_radius(pos: Vector2, rad: float) -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	for group_name in ["vegetation", "trees"]:
		for node in tree.get_nodes_in_group(group_name):
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			if (node as Node2D).global_position.distance_to(pos) <= rad:
				node.remove_from_group(group_name)
				node.queue_free()
				vegetation_removed += 1


func _find_nearest_enemy(pos: Vector2, rad: float) -> CreatureBase:
	if not is_inside_tree():
		return null
	var best: CreatureBase = null
	var best_dist: float = rad
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is CreatureBase):
			continue
		var c := node as CreatureBase
		if c.is_dead:
			continue
		var d: float = c.global_position.distance_to(pos)
		if d <= best_dist:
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


func _detonate_aoe(pos: Vector2, rad: float, dmg: float) -> void:
	for c in _get_all_living_creatures():
		if c.global_position.distance_to(pos) <= rad:
			var push_dir: Vector2 = (c.global_position - pos).normalized()
			c.take_damage(dmg, self, push_dir * 160.0)
			_record_hit(c)


func _record_hit(c: CreatureBase) -> void:
	if c.is_in_group("players"):
		hits_players += 1
	elif c.is_in_group("enemies"):
		hits_enemies += 1


func network_visual_state()->Array:
	var head:=PackedFloat32Array([origin_pos.x,origin_pos.y,elapsed,game_duration_mult,game_light_radius_mult])
	var flash:=PackedInt32Array()
	for f in _flashes:
		var point:Vector2=f.local_pos
		var rgba:int=Color(f.color).to_rgba32()
		if rgba>2147483647:rgba-=4294967296
		flash.append_array(PackedInt32Array([int(f.seq),roundi(point.x*10.),roundi(point.y*10.),roundi(float(f.radius)*10.),roundi(float(f.life)*1000.),roundi(float(f.max_life)*1000.),rgba]))
	return [head,flash]


func setup_network_visual(id:String,target:Vector2,packet:Array)->void:
	visual_replica=true
	strike_id=id;target_pos=target;global_position=target
	var head:PackedFloat32Array=packet[0]
	origin_pos=Vector2(head[0],head[1])
	var direction:=target-origin_pos
	strike_dir=direction.normalized() if direction.length_squared()>1. else Vector2.RIGHT
	game_duration_mult=clampf(head[3],1.,2.);game_light_radius_mult=clampf(head[4],1.,2.)
	elapsed=maxf(0.,head[2])
	match id:
		"agent_orange":_create_mist()
		"napalm_f4":_create_napalm_visual()
		"flare":_create_flare_light()
	apply_network_visual(target,packet)


func apply_network_visual(pos:Vector2,packet:Array)->void:
	if not visual_replica or packet.size()!=2:return
	if not packet[0] is PackedFloat32Array or not packet[1] is PackedInt32Array:return
	var head:PackedFloat32Array=packet[0]
	var flash:PackedInt32Array=packet[1]
	if head.size()!=5 or flash.size()%7!=0 or flash.size()>32*7:return
	global_position=pos;target_pos=pos;elapsed=maxf(0.,head[2])
	_flashes.clear()
	for i in range(0,flash.size(),7):
		var seq:=flash[i]
		var point:=Vector2(float(flash[i+1]),float(flash[i+2]))*.1
		var radius:=float(flash[i+3])*.1
		_flashes.append({"seq":seq,"local_pos":point,"radius":radius,"life":float(flash[i+4])*.001,"max_life":float(flash[i+5])*.001,"color":Color.hex(int(flash[i+6])&0xffffffff)})
		if strike_id=="artillery_105" and seq>_last_replica_impact and is_instance_valid(get_parent()):
			# Existing art and light only; no second blast/damage is simulated.
			GameArtilleryImpact.spawn(get_parent(),to_global(point),radius)
			_last_replica_impact=seq
	if strike_id=="napalm_f4":_sync_napalm_presentation()
	queue_redraw()


func _draw() -> void:
	match strike_id:
		"agent_orange":
			if _mist:(_mist.material as ShaderMaterial).set_shader_parameter("age",elapsed)
		"flare":
			var pulse: float = 0.85 + 0.15 * sin(elapsed * 8.0)
			var core_col := Color(1.0, 0.99, 0.82, 0.95) if branch_id == "a" else (Color(0.88, 0.96, 1.0, 0.95) if branch_id == "b" else Color(1.0, 0.95, 0.6, 0.9))
			draw_circle(Vector2.ZERO, (18.0 if branch_id == "a" else 14.0) * pulse, core_col)
			draw_arc(Vector2.ZERO, _flare_light_radius() * 0.25, 0.0, TAU, 32, Color(core_col.r, core_col.g, core_col.b, 0.32 if branch_id == "a" else 0.25), 2.5 if branch_id == "a" else 2.0)
		"ac47_spooky":
			if branch_id == "a":
				draw_circle(Vector2.ZERO, SPOOKY_RADIUS, Color(1.0, 0.85, 0.38, 0.09))
				draw_arc(Vector2.ZERO, SPOOKY_RADIUS, 0.0, TAU, 48, Color(1.0, 0.9, 0.45, 0.45), 3.0)
			elif branch_id == "b":
				draw_arc(Vector2.ZERO, SPOOKY_RADIUS, 0.0, TAU, 48, Color(1.0, 0.78, 0.22, 0.38), 2.5)
			else:
				draw_arc(Vector2.ZERO, SPOOKY_RADIUS, 0.0, TAU, 48, Color(1.0, 0.85, 0.3, 0.25), 2.0)

	if strike_id=="artillery_105":return # the visual-only impact owns its art
	for f in _flashes:
		var ratio: float = clampf(float(f["life"]) / maxf(0.01, float(f["max_life"])), 0.0, 1.0)
		var col: Color = f["color"]
		if strike_id=="b52":
			var frames := FieldArt.explosion_frames()
			var extent := Vector2.ONE*float(f["radius"])*2.
			draw_texture_rect(frames[mini(17,int((1.-ratio)*18))],Rect2(Vector2(f["local_pos"])-extent*.5,extent),false)
			continue
		if strike_id=="ac47_spooky":
			var source := Vector2(184*(elapsed+.16),-89)*2.1
			draw_line(source.limit_length(750.),f["local_pos"],Color(1.,.84,.5,ratio),1.6,true)
		draw_circle(f["local_pos"], float(f["radius"]) * ratio, Color(col.r, col.g, col.b, col.a * ratio))
