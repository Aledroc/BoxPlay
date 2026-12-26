extends Node2D
# Full-body captive animation derived from the two existing captive paintings.
# The host owns travel, health and rescue; this child affects images only.
const ART:=preload("res://assets/missions/rescue_walk_atlas.svg")
const CELL:=Vector2(144,192)
var variant:=0
var frame:=0
var facing:=Vector2.DOWN
var stride:=0.0
var last:=Vector2.ZERO
var initialized:=false
var replica:=false
var replica_target:=Vector2.ZERO
var portrait:Sprite2D
var moving:=false
var running:=false
var run_blend:=0.0

func _ready()->void:
	portrait=get_parent().get_node("Portrait") as Sprite2D
	portrait.texture=ART
	portrait.region_enabled=true
	portrait.region_filter_clip_enabled=true
	portrait.scale=Vector2.ONE*(32.0/CELL.x)
	portrait.position.y=-18.0
	last=(get_parent() as Node2D).global_position
	_apply()

func apply_network_position(pos:Vector2)->void:
	var actor:=get_parent() as Node2D
	if not replica or actor.global_position.distance_to(pos)>64.0:
		actor.global_position=pos
		last=pos
	replica=true
	replica_target=pos

func _process(delta:float)->void:
	var actor:=get_parent() as Node2D
	if replica:
		actor.global_position=actor.global_position.lerp(replica_target,clampf(delta*22.0,0.0,1.0))
	var shift:=actor.global_position-last
	last=actor.global_position
	if shift.length()>0.05 and shift.length()<100.0:
		facing=shift.normalized()
		running=bool(actor.get_meta("rescue_running",false))
		stride=fposmod(stride+shift.length()*(1.16 if running else 1.),32.0)
		moving=true
	else:
		moving=false;running=false
	run_blend=move_toward(run_blend,1. if running else 0.,delta*5.)
	frame=floori(stride/8.0)%4 if moving else 0
	_apply()

func _apply()->void:
	if not is_instance_valid(portrait):
		return
	var back:=1 if facing.y<-.3 else 0
	var row:=variant*2+back
	portrait.region_rect=Rect2(Vector2(frame,row)*CELL,CELL)
	portrait.flip_h=facing.x<-.2
	# Interim cadence on the existing approved artwork; the separately
	# authored full-body civilian rig is its own visual acceptance block.
	portrait.rotation=facing.x*.045*run_blend
	portrait.position.y=-18.-sin(stride*TAU/32.)*1.35*run_blend
