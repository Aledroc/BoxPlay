extends RefCounted
## Compact arcade motion in screen units. No new controls or gameplay authority.
const COAST := 112.
const AIR_DRAG := .73
const STOP_EPS := 2.4
const REVERSE_LIMIT := 125.
var speed:=0.
var steering:=0.
var yaw_rate:=0.
var throttle:=0.
var gate:=0.
var pitch:=0.
var roll:=0.
var lift:=0.
var _pitch_v:=0.
var _roll_v:=0.
var _lift_v:=0.
var contacts := Vector4.ZERO
const Relief := preload("res://world/missions/surface_relief.gd")
var _texture_gain := -1.
var _grade := 0.
var _bank := 0.

var rough:=.57
var terrain_drive:=.93

func reset()->void:
	speed=0.;yaw_rate=0.;steering=0.;throttle=0.;gate=0.

func set_surface(surface:String,rocky:bool=false)->void:
	match surface:
		"wood":rough=.32;terrain_drive=.985
		"gravel":rough=.86 if rocky else .23;terrain_drive=.91 if rocky else 1.
		"water","mud":rough=.72;terrain_drive=.72
		"sand":rough=.48;terrain_drive=.82
		_:rough=.57;terrain_drive=.93

func drive(control:Vector2,dt:float,top:float,power:float,yaw_limit:float,heading:float,last_velocity:Vector2)->Vector2:
	if dt<=0.:return last_velocity
	var pedal:=clampf(-control.y*1.42,-1.,1.)
	var wheel:=clampf(control.x*1.42,-1.,1.)
	if absf(pedal)<.065:pedal=0.
	if absf(wheel)<.065:wheel=0.
	var old:=speed
	var sr:=clampf(absf(speed)/maxf(1.,top),0.,1.)
	var braking:=pedal*speed<-.01
	var target_steer:=wheel
	steering=move_toward(steering,target_steer,dt*(4.9 if absf(wheel)<absf(steering) else lerpf(3.65,2.4,sr)))
	if braking:
		throttle=0.
		speed=move_toward(speed,0.,dt*(590.+absf(speed)*.52))
		if is_zero_approx(speed):gate=.095
	elif pedal==0.:
		throttle=move_toward(throttle,0.,dt*5.6)
		speed=move_toward(speed,0.,dt*(COAST+AIR_DRAG*absf(speed)+rough*17.))
		if absf(speed)<=STOP_EPS:speed=0.
	elif gate>0.:
		speed=0.
	else:
		throttle=move_toward(throttle,absf(pedal),dt*4.9)
		var cap:=top*terrain_drive if pedal>0. else REVERSE_LIMIT*terrain_drive
		var engine:=power*lerpf(1.63,.69,sr)*terrain_drive*(.20+.80*throttle)
		speed=move_toward(speed,signf(pedal)*absf(pedal)*cap,dt*engine)
	gate=maxf(0.,gate-dt)
	var wheel_angle:=steering*lerpf(.72,.33,sr)
	var turn:=clampf(speed*tan(wheel_angle)/64.,-yaw_limit,yaw_limit)
	yaw_rate=lerpf(yaw_rate,turn,1.-exp(-dt*(9.2 if absf(steering)>.04 else 14.)))
	if absf(speed)<.001:yaw_rate=0.
	var forward:=Vector2.from_angle(heading+yaw_rate*dt)
	# Retain a brief, firmly damped lateral response, not a drift mode.
	var lateral:=clampf(last_velocity.dot(forward.orthogonal())*exp(-dt*(14.+4.*terrain_drive)),-.105*absf(speed),.105*absf(speed))
	var accel_g:=clampf((speed-old)/(dt*430.),-1.6,1.)
	var side_g:=clampf(yaw_rate*speed/440.,-1.,1.)
	_suspension(accel_g,side_g,dt)
	return forward*speed+forward.orthogonal()*lateral

func sample_ground(center:Vector2, heading:float, axles:Array, scale:float, room:Node, dt:float)->void:
	var hills := is_instance_valid(room) and room.has_method("elevation_at")
	var heights := Vector4.ZERO
	_texture_gain = rough if _texture_gain < 0. else lerpf(_texture_gain,rough,1.-exp(-dt*12.))
	for i in 4:
		var point := center + (axles[i] as Vector2).rotated(heading)*scale
		if hills:
			heights[i] = float(room.call("elevation_at",point))
		contacts[i] = -Relief.height(point)*_texture_gain*3.6
	# Remove common altitude so a plateau doesn't lift the whole sprite off its shadow.
	var mean := heights.dot(Vector4.ONE)*.25
	for i in 4:
		contacts[i] = clampf(contacts[i]+(mean-heights[i])*6.,-3.,3.)
	_grade = (contacts.z+contacts.w-contacts.x-contacts.y)*.17
	_bank = (contacts.y+contacts.w-contacts.x-contacts.z)*.20
	_suspend_ground(dt)

func _suspend_ground(dt:float)->void:
	var target:=contacts.dot(Vector4.ONE)*.25
	_lift_v+=(target-lift)*140.*dt
	_lift_v*=exp(-dt*12.);lift+=_lift_v*dt

func _suspension(a:float,side:float,dt:float)->void:
	_pitch_v+=(clampf(a+_grade,-1.6,1.6)-pitch)*130.*dt;_pitch_v*=exp(-dt*11.);pitch+=_pitch_v*dt
	_roll_v+=(clampf(side+_bank,-1.4,1.4)-roll)*112.*dt;_roll_v*=exp(-dt*10.0);roll+=_roll_v*dt

func settle(dt:float)->void:
	_suspension(0.,0.,dt);_suspend_ground(dt)
	if contacts==Vector4.ZERO and absf(pitch)+absf(roll)+absf(lift)<.003:
		pitch=0.;roll=0.;lift=0.;_pitch_v=0.;_roll_v=0.;_lift_v=0.
