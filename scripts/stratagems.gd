class_name StratagemController
extends Node

const FieldArt = preload("res://assets/stratagems/visuals/field_art.gd")

## Manages stratagem combo input (Ctrl + arrows/WASD), beacon throwing,
## cooldowns, modifier blocks and execution of general stratagems.

signal state_changed
signal combo_failed
signal stratagem_armed(id: String)
signal beacon_thrown(id: String, target_pos: Vector2)
signal stratagem_executed(id: String, pos: Vector2)

const DROP_DAMAGE := 120.0
const DROP_DAMAGE_RADIUS := 36.0

var slots: Array[String] = []
var cooldowns: Dictionary = {}
var uses_left: Dictionary = {}
var cooldown_multiplier: float = 1.0

var menu_open: bool = false
var input_buffer: Array[String] = []
var armed_stratagem_id: String = ""
var active_beacons: Array[Dictionary] = []


class BeaconVisual extends Node2D:
	var smoke_color: Color = Color(0.25, 0.92, 0.45)
	var category_color: Color = Color("dfc37f")
	var launch_offset: Vector2 = Vector2.ZERO
	var time_elapsed: float = 0.0
	var flight_duration: float = 0.35
	var origin:Vector2
	var destination:Vector2
	var countdown:float=3.0
	var remaining:float=3.0
	var icon:Texture2D
	var beacon_art:Texture2D
	var delivery_id: String
	var payload: Texture2D
	var departing := false

	func arrive() -> void:
		if delivery_id in FieldArt.AIR:
			departing = true
			remaining = 0.
		else:
			queue_free()


	func _ready()->void:
		payload=FieldArt.cargo_texture(delivery_id)
		beacon_art=load("res://assets/stratagems/visuals/beacon.svg") as Texture2D
		var mat:=CanvasItemMaterial.new()
		mat.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material=mat

	func _process(delta:float)->void:
		time_elapsed+=delta
		if departing:
			remaining -= delta
			if remaining < -2.5:
				queue_free()
		var t:=clampf(time_elapsed/flight_duration,0,1)
		global_position=origin.lerp(destination,t)
		queue_redraw()

	func _draw()->void:
		if departing:
			FieldArt.fly(self,delivery_id,Vector2.ZERO,-remaining,2.1)
			return
		var t:=clampf(time_elapsed/flight_duration,0,1)
		if t<1:
			draw_set_transform(Vector2.ZERO,0,Vector2(1,.55))
			draw_circle(Vector2.ZERO,3.8,Color(0,0,0,.32))
			draw_set_transform(launch_offset*(1-t)+Vector2(0,-sin(t*PI)*clampf(origin.distance_to(destination)*.24,8.,48.)),t*TAU)
			if beacon_art:
				draw_texture_rect(beacon_art,Rect2(-6,-6,12,12),false)
			draw_set_transform(Vector2.ZERO)
			return
		var col:=category_color
		var ink:=Color("151b15")
		var progress:=clampf(remaining/maxf(countdown,.01),0,1)
		# Ground-aligned projected marker, not a floating screen-facing circle.
		draw_set_transform(Vector2.ZERO,0,Vector2(1,.63))
		draw_circle(Vector2.ZERO,25,Color(col.r,col.g,col.b,.10))
		draw_arc(Vector2.ZERO,25,0,TAU,48,Color(ink,.88),4.5,true)
		for k in range(8):
			var a:=TAU*k/8.0
			draw_arc(Vector2.ZERO,25,a+.075,a+.64,7,Color(col,.86),2,true)
		draw_arc(Vector2.ZERO,19,0,TAU,40,Color(ink,.66),3,true)
		if progress>.001:
			draw_arc(Vector2.ZERO,19,-PI*.5,-PI*.5+TAU*progress,40,col,2,true)
		for k in range(4):
			var n:=Vector2.from_angle(TAU*k/4.0)
			var perp:=n.orthogonal()
			var a:=n*29.;var b:=n*25.+perp*2.7;var c:=n*25.-perp*2.7
			draw_colored_polygon(PackedVector2Array([a,b,c]),col)
		draw_set_transform(Vector2.ZERO)
		if beacon_art:
			draw_texture_rect(beacon_art,Rect2(-7,-12,14,14),false)
		# Large flat UI badge remains legible over vegetation and after dark.
		if icon:
			draw_texture_rect(icon,Rect2(-13,-43,26,26),false)
		if delivery_id in FieldArt.AIR:
			if remaining<2.6:
				FieldArt.fly(self,delivery_id,Vector2.ZERO,-remaining,2.1)
		elif delivery_id not in ["flare","extraction"] and remaining<1.85:
			var u := clampf(remaining/1.85,0.,1.)
			var heavy := delivery_id in ["jeep_m151","furry_mech","transport_evacuator"]
			var w := 120. if heavy else (114. if delivery_id=="barricade_sandbags" else (82. if delivery_id=="reinforce" else 48.))
			var cargo := Vector2(sin(u*6.)*16.,-u*330.-w*.26)
			if delivery_id=="barricade_sandbags":
				cargo=FieldArt.barricade_drop_offset(u)
				FieldArt.rig(self,cargo+Vector2(0,FieldArt.WALL_RECT.position.y+7.),w*1.35,u)
				draw_texture_rect(FieldArt.WALL,FieldArt.barricade_rect(cargo),false)
			elif FieldArt.HEADS.has(delivery_id):
				FieldArt.rig(self,cargo-Vector2(0,w*(.04 if heavy else .15)),w*1.35,u)
				draw_texture_rect(FieldArt.BASE,Rect2(cargo-Vector2(26,23),Vector2(52,46)),false)
				draw_texture_rect(FieldArt.HEADS[delivery_id],Rect2(cargo-Vector2(18,20),Vector2(49,25)),false)
			else:
				FieldArt.rig(self,cargo-Vector2(0,w*(.04 if heavy else .15)),w*1.35,u)
				var dims := payload.get_size()*w/payload.get_width()
				draw_texture_rect(payload,Rect2(cargo-dims*.5,dims),false)
		var seconds:=str(ceili(maxf(remaining,0.0)))+"с"
		draw_rect(Rect2(-13,-17,26,13),Color(ink,.94))
		draw_line(Vector2(-12,-17),Vector2(12,-17),col,1,true)
		draw_string(VietnamTheme.FONT_BOLD,Vector2(-13,-7),seconds,HORIZONTAL_ALIGNMENT_CENTER,26,10,Color("f1e2bb"))


var operation_upgrade_levels:Dictionary={}
var use_operation_upgrade_levels:=false
var operation_pack_branches:Dictionary={}

func _armory_modifiers(id:String)->Dictionary:
	return UpgradeManager.get_stratagem_modifiers(id,UpgradeManager.level_from_profile(operation_upgrade_levels,id,"stratagem") if use_operation_upgrade_levels else -1,str(operation_pack_branches.get(id,"a")) if use_operation_upgrade_levels and id in ["pack_supply","pack_medical","pack_repair","pack_survey","pack_courier","pack_screen","field_lantern","field_lure","field_lotus","field_stasis","field_stretcher","field_relay","field_crossing","support_smoke","transport_evacuator"] else "")

func configure(extra_slots:Array[String]=[],upgrade_levels:Dictionary={},use_profile:bool=false,pack_branches:Dictionary={})->void:
	operation_upgrade_levels=upgrade_levels.duplicate(true);use_operation_upgrade_levels=use_profile;operation_pack_branches=pack_branches.duplicate(true)
	slots.clear()
	for id in StratagemData.get_general_ids():
		slots.append(id)
	for id in extra_slots:
		if not slots.has(id) and StratagemData.STRATAGEMS.has(id):
			slots.append(id)

	cooldowns.clear()
	uses_left.clear()
	for id in slots:
		var def := StratagemData.get_stratagem(id)
		var mods := _armory_modifiers(id)
		cooldowns[id] = 0.0
		var base_uses := int(def.get("max_uses", -1))
		if base_uses > 0:
			uses_left[id] = base_uses + int(mods.get("extra_uses", 0))
		else:
			uses_left[id] = base_uses

	menu_open = false
	input_buffer.clear()
	armed_stratagem_id = ""
	state_changed.emit()


func is_stratagem_available(id: String, world: Node = null) -> Dictionary:
	if not StratagemData.STRATAGEMS.has(id):
		return {"ok": false, "reason": "НЕИЗВЕСТНО"}
	var def := StratagemData.get_stratagem(id)
	if float(cooldowns.get(id, 0.0)) > 0.0:
		return {"ok": false, "reason": "КД %dС" % ceili(float(cooldowns.get(id, 0.0)))}
	if int(uses_left.get(id, -1)) == 0:
		return {"ok": false, "reason": "НЕТ ЗАРЯДОВ"}

	if world != null:
		if id=="reinforce" and world.has_method("has_fallen_operatives"):
			if world.has_method("reinforcement_in_flight") and world.reinforcement_in_flight():return {"ok":false,"reason":"В ПУТИ"}
			if world.has_method("reinforcement_request_pending") and world.reinforcement_request_pending():return {"ok":false,"reason":"В ПУТИ"}
			if int(world.get("reinforcements_left"))<=0:
				var wait:=ceili(float(world.get("reinforcements_regen_remaining"))) if "reinforcements_regen_remaining" in world else 0
				return {"ok":false,"reason":"РЕЗЕРВ +1 %d:%02d"%[wait/60,wait%60] if wait>0 else "НЕТ РЕЗЕРВА"}
			if not world.has_fallen_operatives():return {"ok":false,"reason":"НЕТ ПОГИБШИХ"}
		if world.has_method("is_stratagems_blocked") and bool(world.is_stratagems_blocked()):
			return {"ok": false, "reason": "ГЛУШИЛКА"}
		if bool(def.get("is_air_support", false)):
			if world.has_method("is_air_support_blocked") and bool(world.is_air_support_blocked()):
				return {"ok": false, "reason": "НЕТ АВИАЦИИ"}
		if bool(def.get("requires_extraction", false)):
			var ph: String = str(world.get("phase")) if "phase" in world else ""
			var ex_state: String = str(world.get("extraction_state")) if "extraction_state" in world else ""
			if ph != "extraction" or ex_state != "idle":
				return {"ok": false, "reason": "НЕДОСТУПНО"}

	return {"ok": true, "reason": ""}


func set_menu_open(open: bool, world: Node = null) -> void:
	if menu_open == open:
		return
	menu_open = open
	if open and is_inside_tree() and has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound("Stratagem.Radio.wav",.75,.04)
	if not open:
		if not input_buffer.is_empty():
			for id in slots:
				var avail := is_stratagem_available(id, world)
				if not bool(avail.get("ok", false)):
					continue
				var combo: Array = StratagemData.get_stratagem(id).get("combo", [])
				if _arrays_equal(input_buffer, combo):
					armed_stratagem_id = id
					input_buffer.clear()
					_input_cue("Stratagem.InputReady.wav")
					stratagem_armed.emit(id)
					state_changed.emit()
					return
		input_buffer.clear()
	state_changed.emit()


func push_direction(dir: String, world: Node = null) -> String:
	if not StratagemData.DIR_ARROWS.has(dir):
		return "invalid"
	input_buffer.append(dir)

	var exact_id := ""
	var has_longer_prefix := false
	var any_prefix := false

	for id in slots:
		var avail := is_stratagem_available(id, world)
		if not bool(avail.get("ok", false)):
			continue
		var combo: Array = StratagemData.get_stratagem(id).get("combo", [])
		if not _is_prefix(input_buffer, combo):
			continue
		any_prefix = true
		if input_buffer.size() == combo.size():
			exact_id = id
		elif input_buffer.size() < combo.size():
			has_longer_prefix = true

	if not any_prefix:
		input_buffer.clear()
		_input_cue("Stratagem.InputError.wav")
		combo_failed.emit()
		state_changed.emit()
		return "mismatch"

	if exact_id != "" and not has_longer_prefix:
		armed_stratagem_id = exact_id
		input_buffer.clear()
		menu_open = false
		_input_cue("Stratagem.InputReady.wav")
		stratagem_armed.emit(exact_id)
		state_changed.emit()
		return "armed"

	_input_cue("Stratagem.Input.wav",float({"U":1.10,"D":0.87,"L":0.96,"R":1.03}.get(dir,1.0)))
	state_changed.emit()
	return "prefix"


# Local radio switch feedback; never replicated as a world sound.
func _input_cue(cue:String,pitch:float=1.0)->void:
	if not is_inside_tree():return
	var sm:=get_node_or_null("/root/SoundManager")
	if sm!=null:sm.play_sound(cue,.69,0.,pitch)


func cancel_armed() -> void:
	if armed_stratagem_id == "":
		return
	armed_stratagem_id = ""
	state_changed.emit()


func throw_beacon(world_pos: Vector2, owner_node: Node = null, world: Node = null) -> bool:
	if armed_stratagem_id == "":
		return false
	var id := armed_stratagem_id
	var avail := is_stratagem_available(id, world)
	if not bool(avail.get("ok", false)):
		armed_stratagem_id = ""
		state_changed.emit()
		return false

	var def := StratagemData.get_stratagem(id)
	var mods := _armory_modifiers(id)
	var cur_uses := int(uses_left.get(id, -1))
	if cur_uses > 0:
		uses_left[id] = cur_uses - 1
	cooldowns[id] = float(def.get("cooldown", 0.0)) * cooldown_multiplier * float(mods.get("cooldown_mult", 1.0))

	var delay := float(def.get("delay", 3.0)) * float(mods.get("delay_mult", 1.0))
	var smoke_col: Color = def.get("smoke_color", Color(0.25, 0.92, 0.45))
	var tint_val = mods.get("smoke_color", mods.get("accent_color", null))
	if tint_val is Color:
		smoke_col = tint_val
	elif tint_val is String and not str(tint_val).is_empty():
		smoke_col = Color(str(tint_val))

	var vis: BeaconVisual = null
	if is_instance_valid(world) and world.is_inside_tree() and world is Node2D:
		vis = BeaconVisual.new()
		vis.smoke_color = smoke_col
		vis.category_color = StratagemData.category_color(id)
		vis.origin=owner_node.global_position if is_instance_valid(owner_node) and owner_node is Node2D else world_pos
		vis.destination=world_pos
		if is_instance_valid(owner_node) and "visual_root" in owner_node and is_instance_valid(owner_node.visual_root) and owner_node.visual_root.has_method("stratagem_hand_world"):
			vis.launch_offset=owner_node.visual_root.stratagem_hand_world()-vis.origin
		vis.countdown=delay
		vis.remaining=delay
		vis.delivery_id=id;vis.icon=StratagemData.load_icon(id)
		vis.flight_duration=minf(.35,maxf(.05,delay*.8))
		world.add_child(vis)
		vis.global_position=vis.origin
	if is_instance_valid(owner_node) and owner_node.has_method("play_stratagem_throw"):
		owner_node.play_stratagem_throw()

	var owner_id := owner_node.get_instance_id() if is_instance_valid(owner_node) else 0
	var caller_pos: Vector2 = owner_node.global_position if is_instance_valid(owner_node) and owner_node is Node2D else world_pos
	active_beacons.append({
		"id": id,
		"pos": world_pos,
		"caller_pos": caller_pos,
		"timer": delay,
		"max_timer": delay,
		"smoke_color": smoke_col,
		"owner_id": owner_id,
		"visual": vis
	})

	armed_stratagem_id = ""
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm:=get_node("/root/SoundManager")
		var listener:PlayerEntity=world._get_local_player() if world is WorldScene else null
		if is_instance_valid(listener):sm.play_sound_positional("Stratagem.Beacon.wav",listener.global_position,caller_pos,550.,.8)
		else:sm.play_sound("Stratagem.Beacon.wav",.8,.07)
	beacon_thrown.emit(id, world_pos)
	state_changed.emit()
	return true


# Clients display exactly the host-approved beacon; never execute its world
# effect in another scene. The caller's local cooldown mirrors the host.
func receive_confirmed_beacon(id:String,origin:Vector2,pos:Vector2,delay:float,owner:PlayerEntity,local_owner:bool,world:Node2D)->void:
	if not is_instance_valid(world) or not world.is_inside_tree() or not StratagemData.STRATAGEMS.has(id):return
	if not origin.is_finite() or not pos.is_finite() or not is_finite(delay):return
	delay = clampf(delay, 0.0, 60.0)
	var def:=StratagemData.get_stratagem(id)
	var mods := _armory_modifiers(id)
	if local_owner:
		cooldowns[id]=float(def.get("cooldown",0.0))*cooldown_multiplier*float(mods.get("cooldown_mult",1.0))
		var uses:=int(uses_left.get(id,-1))
		if uses>0:uses_left[id]=uses-1
		armed_stratagem_id=""
	var smoke_col: Color = def.get("smoke_color", Color.WHITE)
	var tint_val = mods.get("smoke_color", mods.get("accent_color", null))
	if tint_val is Color:
		smoke_col = tint_val
	elif tint_val is String and not str(tint_val).is_empty():
		smoke_col = Color(str(tint_val))
	var vis:=BeaconVisual.new()
	vis.smoke_color=smoke_col;vis.category_color=StratagemData.category_color(id)
	vis.origin=origin;vis.destination=pos;vis.countdown=delay;vis.remaining=delay
	vis.delivery_id=id;vis.icon=StratagemData.load_icon(id);vis.flight_duration=minf(.35,maxf(.05,delay*.8))
	if is_instance_valid(owner) and is_instance_valid(owner.visual_root) and owner.visual_root.has_method("stratagem_hand_world"):
		vis.launch_offset=owner.visual_root.stratagem_hand_world()-origin
	world.add_child(vis);vis.global_position=origin
	if is_instance_valid(owner):owner.play_stratagem_throw()
	active_beacons.append({"id":id,"pos":pos,"caller_pos":origin,"timer":delay,"max_timer":delay,"visual":vis,"visual_only":true})
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm:=get_node("/root/SoundManager")
		var listener:PlayerEntity=world._get_local_player() if is_instance_valid(world) and world is WorldScene else null
		if is_instance_valid(listener):sm.play_sound_positional("Stratagem.Beacon.wav",listener.global_position,origin,550.,.8)
		else:sm.play_sound("Stratagem.Beacon.wav",.8,.07)
	state_changed.emit()


func tick(delta: float, world: Node = null) -> void:
	for id in cooldowns.keys():
		var cd := float(cooldowns[id])
		if cd > 0.0:
			cooldowns[id] = maxf(0.0, cd - delta)

	var i := active_beacons.size() - 1
	while i >= 0:
		var beacon: Dictionary = active_beacons[i]
		var t := float(beacon.get("timer", 0.0)) - delta
		beacon["timer"] = t
		var v=beacon.get("visual",null)
		if is_instance_valid(v):
			v.remaining=t
		if t <= 0.0:
			var vis = beacon.get("visual", null)
			if is_instance_valid(vis):
				vis.arrive()
			active_beacons.remove_at(i)
			if not bool(beacon.get("visual_only",false)):_execute_stratagem(beacon, world)
		i -= 1


func _execute_stratagem(beacon: Dictionary, world: Node) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var id := str(beacon.get("id", ""))
	var pos: Vector2 = beacon.get("pos", Vector2.ZERO)
	var caller_pos: Vector2 = beacon.get("caller_pos", pos)
	var def := StratagemData.get_stratagem(id)
	var category := str(def.get("category", ""))
	var is_turret := category == "turret"
	var is_strike := category == "strike"
	var is_equipment := category == "equipment"

	if world != null and id not in ["support_smoke","transport_evacuator"] and (id == "resupply" or id == "reinforce" or is_turret or is_equipment):
		_apply_drop_damage(pos, world)

	if world!=null and world.has_method("execute_operation_stratagem"):
		world.execute_operation_stratagem(id,caller_pos,pos,_armory_modifiers(id),self)
	elif world != null:
		if is_turret:
			if world.has_method("spawn_turret_stratagem"):
				world.spawn_turret_stratagem(id, pos)
		elif is_strike:
			if world.has_method("spawn_strike"):
				world.spawn_strike(id, caller_pos, pos)
		elif is_equipment:
			if world.has_method("spawn_equipment_drop"):
				world.spawn_equipment_drop(id, pos)
		else:
			match id:
				"reinforce":
					if world.has_method("revive_dead_players_at"):
						world.revive_dead_players_at(pos)
				"resupply":
					if world.has_method("spawn_resupply_crate"):
						world.spawn_resupply_crate(pos)
				"extraction":
					if world.has_method("call_extraction_from_stratagem"):
						world.call_extraction_from_stratagem(pos)

	if is_strike and world != null and world.has_method("report_noise"):
		world.report_noise(pos, 30.0, 1200.0)

	if is_inside_tree() and has_node("/root/SoundManager"):
		var cue:="Stratagem.Drop.Air.wav" if is_strike else "Stratagem.Drop.Heavy.wav"
		var listener:PlayerEntity=world._get_local_player() if world is WorldScene else null
		get_node("/root/SoundManager").play_sound_positional(cue,listener.global_position if is_instance_valid(listener) else caller_pos,pos,1000.0)
	if is_instance_valid(world) and world is WorldScene and world._is_lan_host():
		# The client hears the actual confirmed arrival, not a local countdown
		# guessing when the game effect might execute. Reuse authorized WAVs.
		var nm := world.get_node_or_null("/root/NetworkManager")
		if nm != null and nm.has_method("send_world_event"):
			nm.send_world_event("stratagem_arrived",{"id":id,"pos":pos})
	stratagem_executed.emit(id, pos)
	state_changed.emit()


func _apply_drop_damage(pos: Vector2, world: Node) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var nm := world.get_node_or_null("/root/NetworkManager")
	if nm != null and nm.is_client():
		return
	var tree := world.get_tree()
	var candidates: Array = []
	if tree != null:
		candidates.append_array(tree.get_nodes_in_group("players"))
		candidates.append_array(tree.get_nodes_in_group("enemies"))
	elif "players" in world and world.players is Array:
		candidates.append_array(world.players)

	var seen: Dictionary = {}
	for node in candidates:
		if not is_instance_valid(node):
			continue
		var nid: int = node.get_instance_id()
		if seen.has(nid):
			continue
		seen[nid] = true
		if not (node is CreatureBase):
			continue
		var c := node as CreatureBase
		if c.is_dead or bool(c.get_meta("network_visual_puppet", false)):
			continue
		if c.global_position.distance_to(pos) <= DROP_DAMAGE_RADIUS:
			c.take_damage(DROP_DAMAGE, null, Vector2.ZERO)


static func _is_prefix(prefix: Array, full: Array) -> bool:
	if prefix.size() > full.size():
		return false
	for i in prefix.size():
		if str(prefix[i]) != str(full[i]):
			return false
	return true


static func _arrays_equal(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if str(a[i]) != str(b[i]):
			return false
	return true
