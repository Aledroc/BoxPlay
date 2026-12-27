class_name SmokeCloudEffect
extends Node2D

const SMOKE_CLOUD_TEX: Texture2D = preload("res://assets/effects/smoke_cloud.png")
const MAX_SMOKE_CLOUDS := 24
const ACTIVE_CLOUDS_GROUP := "active_smoke_clouds"

@export var duration: float = 0.48
@export var start_scale: float = 0.5
@export var end_scale: float = 1.1
var hold_fraction:float=0.0
var visual_replica:=false
# Only the persistent fictional mission mist affects infected.
var infected_disorientation:=false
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


func network_visual_state()->PackedFloat32Array:
	return PackedFloat32Array([duration,start_scale,end_scale,hold_fraction,_elapsed,_sprite.rotation if is_instance_valid(_sprite) else 0.])

func apply_network_presentation(state:PackedFloat32Array)->void:
	if not visual_replica or state.size()!=6:return
	_elapsed=maxf(0.,state[4])
	if _elapsed < maxf(duration, 0.001):
		set_process(true)
	if is_instance_valid(_sprite):_sprite.rotation=state[5]
