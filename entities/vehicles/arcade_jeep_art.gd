extends Node2D
## Sixty-four inked transit poses from the existing eight-direction artwork,
## wheel ink sampled independently; the tires stay on the ground as the cabin leans.
signal draw_rider(slot:int,center:Vector2)
const SEATS:=[Vector2(-5,-11),Vector2(-5,11),Vector2(-35,-11),Vector2(-35,11)]
const BASE:=preload("res://assets/vehicles/jeep_motion/body_base.png")
const FRONT:=preload("res://assets/vehicles/jeep_motion/body_front.png")
const ARCHES:=preload("res://assets/vehicles/jeep_motion/arches.png")
const SEAT:=preload("res://assets/vehicles/jeep_motion/seats.png")
const SEAT_LAYOUT:=preload("res://assets/vehicles/jeep_motion/seat_layout.gd")
const TIRE:=preload("res://assets/vehicles/jeep_motion/tires.png")
const BODY:=preload("res://assets/vehicles/jeep_motion/body_layout.gd")
const TURN_VIEWS:=64
const TIRE_VIEWS:=48
const TIRE_PHASES:=12
const STEP_DISTANCE:=TAU*14./72.
const AXLES:=[Vector2(-32,-24),Vector2(-32,24),Vector2(33,-24),Vector2(33,24)]
var cabin:=Node2D.new()
var _base:=Sprite2D.new()
var _front:=Sprite2D.new()
var _arches:=Sprite2D.new()
var _ground:=Node2D.new()
var _tires:Array[Sprite2D]=[]
var _layers:Array[Vector2]=[]
var heading:=6
var turn_cell:=-1
var wheel_cell:=0
var rolling_distance:=0.
var signed_odometer:=0.
var body_pose:=Vector4.ZERO # steering, longitudinal transfer, lateral transfer, springs
var _dir:=Vector2.UP
var _near:=[]
var _last_sort:=-1

func _ready()->void:
	z_index=2
	_ground.name="ChassisShadow";_ground.z_index=-2;_ground.draw.connect(_draw_ground);add_child(_ground)
	for i in 4:
		var tire:=Sprite2D.new();tire.name="ContactWheel%d"%(i+1)
		_sprite(tire,TIRE,Vector2(-18,-18));_tires.append(tire)
	_sprite(_base,BASE,Vector2(-72,-91));_base.name="AxleAndRearBody"
	cabin.name="Interior";cabin.draw.connect(_draw_cabin);add_child(cabin)
	_sprite(_front,FRONT,Vector2(-72,-91));_front.name="FrontBody"
	_sprite(_arches,ARCHES,Vector2(-72,-91));_arches.name="WheelArches"
	drive(Vector2.UP,0.)

func _sprite(node:Sprite2D,atlas:Texture2D,origin:Vector2)->void:
	node.texture=atlas;node.region_enabled=true;node.region_filter_clip_enabled=true
	node.centered=false;node.offset=origin*2.;node.scale=Vector2.ONE*.5;add_child(node)

func _cell(k:int,cols:int,u:int)->Rect2:
	return Rect2(float(k%cols)*u,float(floori(float(k)/cols))*u,u,u)

func _tile(node:Sprite2D,r:Rect2)->void:
	if node.region_rect!=r:node.region_rect=r

func _body_tile(node:Sprite2D,sz:Vector2,origins:Array)->void:
	var uv:=Vector2(turn_cell%8,floori(turn_cell/8.))*sz
	_tile(node,Rect2(uv,sz));node.offset=Vector2(-144,-182)+Vector2(origins[turn_cell])

func drive(dir:Vector2,distance:float)->void:
	_dir=dir.normalized()
	signed_odometer+=distance
	rolling_distance=fposmod(rolling_distance+distance,float(TIRE_PHASES)*STEP_DISTANCE)
	var new_cell:=posmod(roundi(_dir.angle()*float(TURN_VIEWS)/TAU),TURN_VIEWS)
	# All cabin parts use the same rendered angle, not a second quantizer.
	heading=posmod(roundi(float(new_cell)*8./float(TURN_VIEWS)),8)
	var next_phase:=posmod(floori(rolling_distance/STEP_DISTANCE),TIRE_PHASES)
	if not is_inside_tree() or _tires.size()!=4:return
	if turn_cell!=new_cell:
		turn_cell=new_cell
		_body_tile(_base,BODY.BODY_BASE_SIZE,BODY.BODY_BASE_ORIGINS)
		_body_tile(_front,BODY.BODY_FRONT_SIZE,BODY.BODY_FRONT_ORIGINS)
		_body_tile(_arches,BODY.ARCHES_SIZE,BODY.ARCHES_ORIGINS)
		_reorder()
	wheel_cell=next_phase
	_paint()

func set_body_pose(v:Vector4)->void:
	if v==body_pose:return
	body_pose=v
	if is_inside_tree() and _tires.size()==4:_paint()

func _paint()->void:
	var actual:=_dir.angle();var art_angle:=turn_cell*TAU/float(TURN_VIEWS)
	# Each resting hub is projected independently from the roadway.
	for i in 4:
		var p:Vector2=AXLES[i].rotated(art_angle)
		var contact:=Vector2(p.x,p.y*.5-12.12)
		var steer:=body_pose.x*.14 if i>=2 else 0.
		# Keep the visual turn inside the painted arch. Only the artwork is
		# constrained: the actual steering and drive state are untouched.
		var tire_dir:=art_angle+steer
		if absf(cos(art_angle))>.22 and absf(cos(tire_dir))<.20:
			tire_dir=art_angle
		var wheel_heading:=posmod(roundi(tire_dir*float(TIRE_VIEWS)/TAU),TIRE_VIEWS)
		var tire:=_tires[i]
		tire.position=contact
		_tile(tire,_cell(wheel_heading*TIRE_PHASES+wheel_cell,24,72))
	var relative:=angle_difference(art_angle,actual)
	var tilt:=relative*.38+body_pose.y*_dir.x*.043-body_pose.z*_dir.y*.052
	var lift:=Vector2(-body_pose.z*_dir.y*.82,body_pose.w+body_pose.y*_dir.y*.62)
	var squash:=Vector2(1.,1.+.014*body_pose.y*_dir.y)
	for n in [_base,_front,_arches]:
		n.position=lift;n.rotation=tilt;n.scale=squash*.5
	cabin.position=lift;cabin.rotation=tilt;cabin.scale=squash

func _reorder()->void:
	var a:=turn_cell*TAU/float(TURN_VIEWS)
	# Stable depth order of individual wheels. At the two equal-depth
	# transitions the pair swaps only when their projected hubs align.
	# Body, arches, seats and lenses share this exact art frame.
	var by_depth:Array[Vector2]=[]
	for i in 4:
		var hub:Vector2=AXLES[i].rotated(a)
		by_depth.append(Vector2(hub.y+float(i)*.00001,i))
	by_depth.sort()
	_near.clear();var far:=[]
	for j in 4:
		var idx:=int(by_depth[j].y)
		if j<2:far.append(idx)
		else:_near.append(idx)
	var order:Array=[_ground]
	for i in far:order.append(_tires[i])
	order.append(_base);order.append(cabin)
	for i in _near:order.append(_tires[i])
	order.append(_front)
	order.append(_arches)
	for j in order.size():move_child(order[j],j)
	_layers.clear()
	for i in 4:
		var seat:Vector2=SEATS[i]
		_layers.append(Vector2(Vector2(seat.x-11.,seat.y).rotated(a).y-.01,i+4))
		_layers.append(Vector2(seat.rotated(a).y,i))
	_layers.sort();cabin.queue_redraw();_ground.queue_redraw()

func _draw_cabin()->void:
	var a:=turn_cell*TAU/float(TURN_VIEWS)
	for layer:Vector2 in _layers:
		var slot:=int(layer.y)%4
		if layer.y>=4.:
			var i:=turn_cell*4+slot
			var sz:=SEAT_LAYOUT.SIZE
			var uv:=Vector2(i%8,floori(i/8.))*sz
			var xy:=Vector2(-72,-91)+Vector2(SEAT_LAYOUT.ORIGINS[i])*.5
			cabin.draw_texture_rect_region(SEAT,Rect2(xy,sz*.5),Rect2(uv,sz))
		else:
			var center:Vector2=SEATS[slot].rotated(a)
			center.y=center.y*.5-47.
			if slot>=2:center.y-=3.*smoothstep(.88,1.,-sin(a))
			draw_rider.emit(slot,center.round())

func _draw_ground()->void:
	# Preserve the existing project's wheel contact treatment. This node is
	# not parented to the sprung body, so the ground does not heave with it.
	for p:Vector2 in AXLES:
		var hub:=p.rotated(turn_cell*TAU/float(TURN_VIEWS))
		hub.y*=.5
		_ground.draw_texture_rect(GameGroundShadow.CONTACT,Rect2(hub-Vector2(13,5),Vector2(26,10)),false)

func visual_phase()->int:return wheel_cell
