extends Node2D
# One emitter per rig. Released smoke travels in world space.
const SOURCES:=["torso","upper_arm_left","shin_right","head","forearm_right","thigh_left"]
const MAX_CINDERS:=12
const ACTIVE_CINDERS_GROUP:="active_infected_cinders"
var left:=0.
var tick:=0.
var cursor:=0
var _last_heat:=-1.
var motes:Array[Dictionary]=[]

func _ready()->void:
	_register_cinder()

func _exit_tree()->void:
	# A budget eviction may arrive before the six-second fade reaches zero.
	# The permanent char stays, but the removed emitter must not leave its
	# animated heat uniform running on every limb forever.
	var rig:=get_parent()
	if not is_instance_valid(rig) or rig.is_queued_for_deletion():return
	if rig.get("_cinders")!=self:return
	for key in rig.ORDER:
		var art:Sprite2D=rig.get_part(key)
		if not is_instance_valid(art):continue
		var heat:Variant=art.get_instance_shader_parameter("heat")
		if heat!=null and float(heat)>0.:
			art.set_instance_shader_parameter("heat",0.)

func _register_cinder()->void:
	add_to_group(ACTIVE_CINDERS_GROUP)
	if not is_inside_tree():
		return
	var cinders:=get_tree().get_nodes_in_group(ACTIVE_CINDERS_GROUP)
	var live_count:=0
	for c in cinders:
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			live_count+=1
	var to_evict:=live_count-MAX_CINDERS
	for c in cinders:
		if to_evict<=0:
			break
		if c!=self and is_instance_valid(c) and not c.is_queued_for_deletion():
			c.queue_free()
			to_evict-=1

func restart()->void:
	_register_cinder()
	left=6.
	tick=0.
	z_index=12
	set_process(true)

func _process(delta:float)->void:
	var rig:=get_parent()
	left=maxf(0.,left-delta)
	tick-=delta
	var should_redraw:=false
	if tick<=0.:
		tick=.085
		should_redraw=true
		var strength:=minf(left/2.,1.)
		if strength!=_last_heat:
			_last_heat=strength
			for key in rig.ORDER:
				rig.get_part(key).set_instance_shader_parameter("heat",strength)
		var art:Sprite2D=rig.get_part(SOURCES[cursor%SOURCES.size()])
		cursor+=1
		if left>0. and art.is_visible_in_tree() and art.texture:
			var start:=art.to_global(art.get_rect().get_center())
			var unit:=maxf(.1,art.global_transform.y.length()*art.get_rect().size.y*.08)
			var smoke:=cursor%4==1 or cursor%4==2
			motes.append({"p":start,"u":unit,"age":0.,"smoke":smoke,"v":Vector2(randf_range(-6.,9.),-13. if smoke else -29.)*unit})
	for i in range(motes.size()-1,-1,-1):
		var m:=motes[i]
		m.age+=delta
		m.p+=m.v*delta
		if m.age>=1.:motes.remove_at(i)
	if should_redraw:
		queue_redraw()
	if left<=0. and motes.is_empty():queue_free()

func _draw()->void:
	for m in motes:
		var t:float=m.age
		var at:=to_local(m.p)
		var u:float=m.u/maxf(.001,global_transform.y.length())
		if m.smoke:
			var radius:=u*(1.2+2.6*t)
			at.x+=sin(t*5.)*u*2.
			for j in 4:
				var drift:=Vector2(sin(t*4.+j*.87)*.52,-j*.46)*radius
				draw_circle(at+drift,radius*(.62+.08*j),Color(.14+.055*j,.13+.055*j,.12+.055*j,.22*(1.-t)))
		else:
			draw_line(at,at+Vector2(.6,3.2)*u,Color(1.,.32,.035,1.-t),u*1.6)
			draw_circle(at,u*.89,Color(1.,.85,.32,1.-t))
