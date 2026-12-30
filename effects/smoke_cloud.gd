class_name SmokeCloudEffect
extends Node2D

const SMOKE_CLOUD_TEX: Texture2D = preload("res://assets/effects/smoke_cloud.png")
const MAX_SMOKE_CLOUDS := 24
const ACTIVE_CLOUDS_GROUP := "active_smoke_clouds"
const MEDICAL_COVER_GROUP:=&"game_medical_cover_clouds"
const COVER_META:=&"game_medical_cover_until_frame"

@export var duration: float = 0.48
@export var start_scale: float = 0.5
@export var end_scale: float = 1.1
var hold_fraction:float=0.0
var visual_replica:=false
# Only the persistent fictional mission mist affects infected.
var infected_disorientation:=false
var medical_healing:=false
var medical_cover:=false
var _medical_heal_time:=0.0
var _medical_cover_time:=0.0
var _mist_pulse:=0.0
var _elapsed: float = 0.0
var _sprite: Sprite2D = null
var _nm: Node = null


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 6
	_nm = get_node_or_null("/root/NetworkManager")
	_register_cloud()
	if medical_cover and not visual_replica:add_to_group(MEDICAL_COVER_GROUP)
	_sprite = Sprite2D.new()
	_sprite.texture = SMOKE_CLOUD_TEX
	_sprite.centered = true
	_sprite.scale = Vector2.ONE * start_scale
	_sprite.rotation = randf() * TAU
	add_child(_sprite)


func _exit_tree() -> void:
	pass


func _register_cloud() -> void:
	add_to_group(ACTIVE_CLOUDS_GROUP)
	if not is_inside_tree():
		return
	var clouds := get_tree().get_nodes_in_group(ACTIVE_CLOUDS_GROUP)
	var live_count := 0
	for c in clouds:
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			live_count += 1
	var to_evict := live_count - MAX_SMOKE_CLOUDS
	for c in clouds:
		if to_evict <= 0:
			break
		if c != self and is_instance_valid(c) and not c.is_queued_for_deletion():
			c.queue_free()
			to_evict -= 1


func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	if _sprite:
		_sprite.scale=Vector2.ONE*lerpf(start_scale,end_scale,minf(1.0,t*3.0) if hold_fraction>0.0 else t)
		_sprite.position.y=-12.0*t
		_sprite.modulate.a=1.0-smoothstep(hold_fraction,1.0,t) if hold_fraction>0.0 else 1.0-t
	if infected_disorientation and not visual_replica and t<.88:
		_mist_pulse-=delta
		if _mist_pulse<=0.0:
			_mist_pulse=.20
			_refresh_infected_mist(t)
	if not visual_replica and t<1.0 and (medical_healing or medical_cover):_tick_medical(delta)
	if t >= 1.0:
		if visual_replica:
			set_process(false)
		else:
			queue_free()


# A bounded gameplay aura for the game's mutated infected, not a physical
# smoke model. Short refresh expires automatically when a creature leaves.
func _refresh_infected_mist(t:float)->void:
	if _nm and _nm.is_client():return
	var radius:=67.0*lerpf(start_scale,end_scale,minf(1.0,t*3.0))
	var expires:=Engine.get_physics_frames()+ceili(.40*Engine.physics_ticks_per_second)
	for node in get_tree().get_nodes_in_group("enemies"):
		if not node is CreatureBase or node.is_dead or node.get_meta("network_visual_puppet",false):continue
		if global_position.distance_squared_to(node.global_position)<=radius*radius:
			node.mist_expiry_frame=maxi(node.mist_expiry_frame,expires)


func active_aura_radius()->float:
	var t:=clampf(_elapsed/maxf(duration,.001),0.,1.)
	return 67.0*lerpf(start_scale,end_scale,minf(1.0,t*3.0) if hold_fraction>0.0 else t)

func contains_actor(actor:Node2D)->bool:
	return not visual_replica and not is_queued_for_deletion() and _elapsed<duration and global_position.distance_squared_to(actor.global_position)<=pow(active_aura_radius(),2.0)

static func medical_reload_factor(actor:Variant)->float:
	if not actor is PlayerEntity or actor.is_dead or actor.is_network_puppet or not actor.is_inside_tree():return 1.0
	for cloud in actor.get_tree().get_nodes_in_group(MEDICAL_COVER_GROUP):
		if cloud is SmokeCloudEffect and cloud.medical_cover and cloud.contains_actor(actor):return .70
	return 1.0

static func is_medical_covered(actor:Node2D)->bool:
	return is_instance_valid(actor) and actor.is_in_group("players") and actor.is_inside_tree() and int(actor.get_meta(COVER_META,0))>Engine.get_physics_frames() and actor.get_tree().get_node_count_in_group(MEDICAL_COVER_GROUP)>0

func _tick_medical(delta:float)->void:
	if _nm and _nm.is_client():return
	_medical_heal_time+=delta
	_medical_cover_time-=delta
	var heal_ticks:=floori(_medical_heal_time/.5) if medical_healing else 0
	if heal_ticks>0:_medical_heal_time-=float(heal_ticks)*.5
	var cover_tick:=medical_cover and _medical_cover_time<=0.
	if cover_tick:_medical_cover_time=.2
	if heal_ticks<=0 and not cover_tick:return
	var expiry:=Engine.get_physics_frames()+ceili(.35*Engine.physics_ticks_per_second)
	for p in get_tree().get_nodes_in_group("players"):
		if not p is PlayerEntity or p.is_dead or p.is_network_puppet or not contains_actor(p):continue
		if heal_ticks>0:p.heal(4.0*float(heal_ticks))
		if cover_tick:p.set_meta(COVER_META,maxi(int(p.get_meta(COVER_META,0)),expiry))

func network_visual_state()->PackedFloat32Array:
	return PackedFloat32Array([duration,start_scale,end_scale,hold_fraction,_elapsed,_sprite.rotation if is_instance_valid(_sprite) else 0.,modulate.r,modulate.g,modulate.b,modulate.a])

func apply_network_presentation(state:PackedFloat32Array)->void:
	if not visual_replica or state.size() not in [6,10]:return
	if state.size()==10:modulate=Color(state[6],state[7],state[8],state[9])
	_elapsed=maxf(0.,state[4])
	if _elapsed < maxf(duration, 0.001):
		set_process(true)
	if is_instance_valid(_sprite):_sprite.rotation=state[5]
