class_name FlareLightEffect
extends Node2D
## Persistent fictional illumination reuses the game's existing flare art/light.
## Only an earned marked flare gives the team's in-game damage bonus.
const ART:Texture2D=preload("res://assets/effects/flare_glob.svg")
const ACTIVE_GROUP:=&"game_persistent_flare_lights"
const MARK_GROUP:=&"game_marked_flare_lights"
const MAX_ACTIVE:=8
var duration:=12.0
var radius:=160.0
var marks_enemies:=false
var visual_replica:=false
var elapsed:=0.0
var _light:LocalLight
var _art:Sprite2D

static func spawn(parent:Node,pos:Vector2,seconds:float,light_radius:float,marks:bool)->FlareLightEffect:
	var f:=FlareLightEffect.new()
	f.duration=seconds;f.radius=light_radius;f.marks_enemies=marks
	parent.add_child(f);f.global_position=pos
	return f

func _ready()->void:
	top_level=true
	add_to_group(ACTIVE_GROUP)
	if marks_enemies and not visual_replica:add_to_group(MARK_GROUP)
	var live:=0
	var lights:=get_tree().get_nodes_in_group(ACTIVE_GROUP)
	for node in lights:
		if not node.is_queued_for_deletion():live+=1
	for node in lights:
		if live<=MAX_ACTIVE:break
		if node!=self and not node.is_queued_for_deletion():node.queue_free();live-=1
	_art=Sprite2D.new();_art.texture=ART;_art.scale=Vector2.ONE*.23;add_child(_art)
	_light=LocalLight.attach(self,Color(1.0,.87,.48),radius,1.15)

func _update_visual()->void:
	var fade:=clampf((duration-elapsed)/.70,0.0,1.0)
	if is_instance_valid(_light):_light.energy=1.15*fade
	if is_instance_valid(_art):_art.modulate.a=fade

func _process(delta:float)->void:
	elapsed+=delta
	_update_visual()
	if elapsed>=duration:
		if visual_replica:set_process(false)
		else:queue_free()

func active_at(pos:Vector2)->bool:
	return not visual_replica and not is_queued_for_deletion() and elapsed<duration and global_position.distance_squared_to(pos)<=radius*radius

static func allied_hit_multiplier(target:Node2D,attacker:Node)->float:
	if not is_instance_valid(attacker) or not attacker.is_in_group("players") or not target.is_in_group("enemies") or not target.is_inside_tree() or bool(target.get_meta("network_visual_puppet",false)):return 1.0
	var tree:=target.get_tree()
	if tree.get_node_count_in_group(MARK_GROUP)==0:return 1.0
	for flare in tree.get_nodes_in_group(MARK_GROUP):
		if flare is FlareLightEffect and flare.marks_enemies and flare.active_at(target.global_position):return 1.30
	return 1.0

func network_visual_state()->PackedFloat32Array:
	return PackedFloat32Array([duration,radius,elapsed])

func apply_network_presentation(state:PackedFloat32Array)->void:
	if not visual_replica or state.size()!=3:return
	elapsed=clampf(state[2],0.0,duration)
	_update_visual()
	set_process(elapsed<duration)
