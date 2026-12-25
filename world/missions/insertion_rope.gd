extends Line2D
## Presentation only: one screen-space strand travels ahead of its rider.
## The paint/layer ordering includes *all* the nested pieces of each skin.
const CABIN_Z := 64
const ROTOR_Z := 152
# Above jacket/head (<=6), below both articulated forearms and palms (>=8).
const BODY_FRONT_Z := 7
const RIDER_Z := [96, 120, 32, 8]
const PAYOUT := 0.30
const TAKEUP := 0.52
var rider:PlayerEntity
var mount:=Vector2.ZERO
var floor_point:=Vector2.ZERO
var age:=0.0
var contact_age:=-1.0
var deployment:=0.0
var lane:=0
var edge:Line2D

func configure(actor:PlayerEntity,slot:int)->void:
	rider=actor
	lane=slot-1
	z_index=RIDER_Z[lane]+BODY_FRONT_Z
	width=2.65
	default_color=Color("#282a22")
	antialiased=true
	joint_mode=Line2D.LINE_JOINT_ROUND
	edge=Line2D.new()
	edge.width=.96
	edge.antialiased=true
	edge.joint_mode=Line2D.LINE_JOINT_ROUND
	edge.default_color=Color("#bdaa83")
	edge.position=Vector2(-.26,0)
	add_child(edge)
	hide()
	process_priority=40 # refresh after the animated hands, not last frame's hands

func local_grip(actor:PlayerEntity)->Vector2:
	if is_instance_valid(actor) and is_instance_valid(actor.visual_root):
		var rig=actor.visual_root.get("_body_rig")
		if is_instance_valid(rig) and rig.is_configured():
			return rig.hand_anchor(actor.facing_direction)
	return Vector2(0,-29)

func point_on_strand(a:Vector2,b:Vector2,u:float)->Vector2:
	# Sway tapers to zero at both contacts. No cable dives sideways
	# across its neighbours when a network frame lands between two ticks.
	return a.lerp(b,u)+Vector2(sin(u*PI)*sin(age*4.0+lane*.83+u*.58)*2.1,0)

func stage(a:Vector2,b:Vector2,time:float,payout:float,t:float,landed:bool)->void:
	mount=a
	floor_point=b
	age=time
	deployment=payout
	if landed and contact_age<0.0:contact_age=age
	if not landed:contact_age=-1.0
	if is_instance_valid(rider) and is_instance_valid(rider.visual_root):
		var rig=rider.visual_root.get("_body_rig")
		if is_instance_valid(rig) and rig.has_method("set_insertion_pose"):
			rig.set_insertion_pose(-1.0 if landed else t, age-contact_age if landed else -1.0)


func _process(_delta:float)->void:
	if deployment<=.001 or not is_instance_valid(rider):
		hide()
		return
	var retract:=smoothstep(0.,TAKEUP,age-contact_age) if contact_age>=0. else 0.
	if retract>=.999:
		hide()
		return
	show()
	var amount:=deployment*(1.-retract)
	var tip:=mount.lerp(floor_point,amount)
	var free:=1.-deployment+retract
	tip.x+=sin(age*8.+lane*.93)*4.0*free*amount
	var polygon:=PackedVector2Array()
	if rider.visible and rider.airlift_active and contact_age<0.:
		var high:=rider.visual_root.to_global(local_grip(rider))
		var low:=high+Vector2(0,6)
		var rig=rider.visual_root.get("_body_rig")
		if is_instance_valid(rig) and rig.is_configured() and rig.has_method("insertion_grips_world"):
			var grips:PackedVector2Array=rig.insertion_grips_world(rider.facing_direction)
			high=grips[0];low=grips[1]
		for j in 4:polygon.append(to_local(point_on_strand(mount,high,j/4.0)))
		polygon.append(to_local(high))
		polygon.append(to_local(low))
		for j in range(1,4):polygon.append(to_local(point_on_strand(low,tip,j/3.0)))
	else:
		for j in range(9):polygon.append(to_local(point_on_strand(mount,tip,j/8.0)))
	points=polygon
	edge.points=polygon


func _exit_tree()->void:
	if is_instance_valid(rider) and is_instance_valid(rider.visual_root):
		var rig=rider.visual_root.get("_body_rig")
		if is_instance_valid(rig) and rig.has_method("set_insertion_pose"):
			rig.set_insertion_pose(-1.0,-1.0)
