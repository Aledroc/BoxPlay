class_name StrikeEffect
extends Node2D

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

var strike_id: String = ""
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
var _napalm_mat: ShaderMaterial = null
var _napalm_embers: CPUParticles2D = null

var hits_enemies: int = 0
var hits_players: int = 0
var vegetation_removed: int = 0
var rises_scheduled: int = 0


func setup(id: String, origin: Vector2, target: Vector2,mods:Dictionary={}) -> void:
	strike_id = id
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

	match strike_id:
		"napalm_f4":
			_create_napalm_visual()
			if is_inside_tree():
				var room:=get_tree().get_first_node_in_group("environment_reactive_room")
				if room:
					for n in range(-5,6):
						room.call_deferred("react_vegetation",target_pos+strike_dir*float(n)*NAPALM_LENGTH/10.0,NAPALM_HALF_WIDTH+4.0,"fire")
		"flare":
			add_to_group("flares")
			_create_flare_light()
		"bird_dog":
			_trigger_bird_dog()
			is_finished = true
			completed.emit(strike_id)
			queue_free()
		"agent_orange":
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
		if strike_id=="napalm_f4":_sync_napalm_presentation()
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
			if elapsed >= (FLARE_DURATION*game_duration_mult):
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


func _sync_napalm_presentation()->void:
	if _napalm_mat != null:
		_napalm_mat.set_shader_parameter("sweep", clampf(elapsed / 0.45, 0.0, 1.0))
		_napalm_mat.set_shader_parameter("intensity", clampf(((NAPALM_DURATION*game_duration_mult) - elapsed) / 2.2, 0.0, 1.0))
	if _napalm_embers != null and elapsed >= (NAPALM_DURATION*game_duration_mult) - 1.5:
		_napalm_embers.emitting = false


func _tick_napalm(delta: float) -> void:
	_sync_napalm_presentation()

	_napalm_tick_acc += delta
	if _napalm_tick_acc >= NAPALM_DAMAGE_INTERVAL:
		var seg_start: Vector2 = target_pos - strike_dir * (NAPALM_LENGTH * 0.5)
		var seg_end: Vector2 = target_pos + strike_dir * (NAPALM_LENGTH * 0.5)
		var dmg: float = NAPALM_DPS * _napalm_tick_acc
		var half_w_sq: float = NAPALM_HALF_WIDTH * NAPALM_HALF_WIDTH
		_napalm_tick_acc = 0.0

		for c in _get_all_living_creatures():
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(c.global_position, seg_start, seg_end)
			if c.global_position.distance_squared_to(closest) <= half_w_sq:
				c.take_damage(dmg, self, Vector2.ZERO)
				_record_hit(c)

	if elapsed >= (NAPALM_DURATION*game_duration_mult):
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

	var rect_w: float = NAPALM_LENGTH + 90.0
	var rect_h: float = NAPALM_HALF_WIDTH * 3.8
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
	embers.amount = 28
	embers.lifetime = 0.9
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(NAPALM_LENGTH * 0.46, NAPALM_HALF_WIDTH * 0.65)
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
	var interval: float = B52_DURATION / float(B52_BLAST_COUNT)
	if _events_fired < B52_BLAST_COUNT and _event_timer <= 0.0:
		_event_timer = interval
		var ang: float = randf() * TAU
		var dist: float = sqrt(randf()) * B52_RADIUS
		var blast_pos: Vector2 = target_pos + Vector2.from_angle(ang) * dist
		_detonate_aoe(blast_pos, B52_BLAST_RADIUS, B52_BLAST_DAMAGE)
		_add_flash(blast_pos, B52_BLAST_RADIUS, Color(1.0, 0.55, 0.12, 0.75), 0.45)
		_events_fired += 1

	if _events_fired >= B52_BLAST_COUNT and _flashes.is_empty():
		_finish()


func _tick_spooky(delta: float) -> void:
	_event_timer -= delta
	if _event_timer <= 0.0 and elapsed < (SPOOKY_DURATION*game_duration_mult):
		_event_timer = SPOOKY_INTERVAL
		var target := _find_nearest_enemy(target_pos, SPOOKY_RADIUS)
		if target != null:
			target.take_damage(SPOOKY_DAMAGE, self, Vector2.ZERO)
			_record_hit(target)
			_add_flash(target.global_position, 18.0, Color(1.0, 0.92, 0.35, 0.9), 0.18)

	if elapsed >= (SPOOKY_DURATION*game_duration_mult):
		_finish()


func _tick_artillery(delta: float) -> void:
	_event_timer -= delta
	if _events_fired < (ARTY_SHELL_COUNT+game_event_bonus) and _event_timer <= 0.0:
		_event_timer = ARTY_INTERVAL
		var ang: float = randf() * TAU
		var dist: float = sqrt(randf()) * ARTY_RADIUS
		var blast_pos: Vector2 = target_pos + Vector2.from_angle(ang) * dist
		_detonate_aoe(blast_pos, ARTY_BLAST_RADIUS, ARTY_BLAST_DAMAGE)
		_add_flash(blast_pos, ARTY_BLAST_RADIUS, Color(1.0, 0.68, 0.2, 0.8), 0.4)
		# Same gameplay event and existing flash lifetime; separate cosmetic art.
		if is_inside_tree() and get_parent():
			GameArtilleryImpact.spawn(get_parent(),blast_pos,ARTY_BLAST_RADIUS)
		_events_fired += 1

	if _events_fired >= (ARTY_SHELL_COUNT+game_event_bonus) and _flashes.is_empty():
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
	var l:=LocalLight.attach(self,Color(1.0,.92,.55),FLARE_RADIUS*game_light_radius_mult,1.5)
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
			var alpha: float = clampf(1.0 - (elapsed / (AGENT_ORANGE_DURATION*game_duration_mult)) * 0.5, 0.15, 0.45)
			draw_circle(Vector2.ZERO, AGENT_ORANGE_RADIUS, Color(0.92, 0.55, 0.12, alpha))
		"flare":
			var pulse: float = 0.85 + 0.15 * sin(elapsed * 8.0)
			draw_circle(Vector2.ZERO, 14.0 * pulse, Color(1.0, 0.95, 0.6, 0.9))
			draw_arc(Vector2.ZERO, FLARE_RADIUS * game_light_radius_mult * 0.25, 0.0, TAU, 32, Color(1.0, 0.9, 0.45, 0.25), 2.0)
		"ac47_spooky":
			draw_arc(Vector2.ZERO, SPOOKY_RADIUS, 0.0, TAU, 48, Color(1.0, 0.85, 0.3, 0.25), 2.0)

	if strike_id=="artillery_105":return # the visual-only impact owns its art
	for f in _flashes:
		var ratio: float = clampf(float(f["life"]) / maxf(0.01, float(f["max_life"])), 0.0, 1.0)
		var col: Color = f["color"]
		draw_circle(f["local_pos"], float(f["radius"]) * ratio, Color(col.r, col.g, col.b, col.a * ratio))
