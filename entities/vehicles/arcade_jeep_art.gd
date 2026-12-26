extends Node2D
## Sixty-four inked transit poses from the existing eight-direction artwork,
## wheel ink sampled independently; the tires stay on the ground as the cabin leans.
signal draw_rider(slot:int,center:Vector2)
const SEATS:=[Vector2(-5,-11),Vector2(-5,11),Vector2(-35,-11),Vector2(-35,11)]
const SEAT:=preload("res://assets/vehicles/jeep_motion/seats.png")
const SEAT_LAYOUT:=preload("res://assets/vehicles/jeep_motion/seat_layout.gd")
const TIRE:=preload("res://assets/vehicles/jeep_motion/tires.png")
const PARTS:=preload("res://assets/vehicles/jeep_motion/part_layout.gd")
const PART_TEXTURES:={
"floor":preload("res://assets/vehicles/jeep_motion/part_floor.png"),
"cushions":preload("res://assets/vehicles/jeep_motion/part_cushions.png"),
"left_side":preload("res://assets/vehicles/jeep_motion/part_left_side.png"),
"right_side":preload("res://assets/vehicles/jeep_motion/part_right_side.png"),
"hood":preload("res://assets/vehicles/jeep_motion/part_hood.png"),
"bumper_front":preload("res://assets/vehicles/jeep_motion/part_bumper_front.png"),
"windscreen":preload("res://assets/vehicles/jeep_motion/part_windscreen.png"),
"screen_post":preload("res://assets/vehicles/jeep_motion/part_screen_post.png"),
"rear_body":preload("res://assets/vehicles/jeep_motion/part_rear_body.png"),
"fender_0":preload("res://assets/vehicles/jeep_motion/part_fender_0.png"),
"fender_1":preload("res://assets/vehicles/jeep_motion/part_fender_1.png"),
"fender_2":preload("res://assets/vehicles/jeep_motion/part_fender_2.png"),
"fender_3":preload("res://assets/vehicles/jeep_motion/part_fender_3.png"),
}
const WearPainter:=preload("res://entities/vehicles/jeep_wear_painter.gd")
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
var _part_nodes:Dictionary={}
var _wear_nodes:Dictionary={}
var _wear_source:JeepWearState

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
	for key in PART_TEXTURES:
		var part:Sprite2D=_base if key=="floor" else (_front if key=="hood" else (_arches if key=="fender_0" else Sprite2D.new()))
		_sprite(part,PART_TEXTURES[key],Vector2(-72,-91));part.name=key;_part_nodes[key]=part
		if key in ["hood","rear_body","left_side","right_side","fender_0","fender_1","fender_2","fender_3"]:
			var ink:=WearPainter.new();ink.name="Wear_"+key;add_child(ink);_wear_nodes[key]=ink
	cabin.name="Interior";cabin.draw.connect(_draw_cabin);add_child(cabin)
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
		for key in _part_nodes:
			var info:Dictionary=PARTS.PARTS[key]
			_body_tile(_part_nodes[key],info.size,info.origins)
		_reorder()
	wheel_cell=next_phase
	_paint()

func set_wear(wear:JeepWearState)->void:
	_wear_source=wear;refresh_wear()

func refresh_wear()->void:
	if not is_inside_tree() or not is_instance_valid(_wear_source) or turn_cell<0:return
	var a:=turn_cell*TAU/float(TURN_VIEWS)
	for key in _wear_nodes:_wear_nodes[key].set_state(_wear_source,a,key)
	var rubber_tint:=Color.WHITE.lerp(_wear_source.grime_color.lightened(.20),_wear_source.dirt*.39)
	for tire in _tires:tire.modulate=rubber_tint

var wheel_offsets := Vector4.ZERO

func set_body_pose(v:Vector4, offsets:Vector4=Vector4.ZERO)->void:
	if v==body_pose and offsets==wheel_offsets:return
	wheel_offsets=offsets
	body_pose=v
	if is_inside_tree() and _tires.size()==4:_paint()

func _paint()->void:
	var actual:=_dir.angle();var art_angle:=turn_cell*TAU/float(TURN_VIEWS)
	# Each resting hub is projected independently from the roadway.
	for i in 4:
		var p:Vector2=AXLES[i].rotated(art_angle)
		var contact:=Vector2(p.x,p.y*.5-12.12+wheel_offsets[i])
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
	for n in _part_nodes.values():
		n.position=lift;n.rotation=tilt;n.scale=squash*.5
	cabin.position=lift;cabin.rotation=tilt;cabin.scale=squash
	for n in _wear_nodes.values():
		n.position=lift;n.rotation=tilt;n.scale=squash
	refresh_wear()

func _append_part(order:Array,key:String)->void:
	order.append(_part_nodes[key])
	if _wear_nodes.has(key):order.append(_wear_nodes[key])

func _reorder()->void:
	var a:=turn_cell*TAU/float(TURN_VIEWS)
	# One camera for all four independent wheel/arch pairs. Split fore and
	# aft planes separately from the side panels; a rear wheel in a frontal
	# view no longer inherits its side's incorrect foreground arch.
	var by_depth:Array[Vector2]=[]
	for i in 4:
		var hub:Vector2=AXLES[i].rotated(a)
		by_depth.append(Vector2(hub.y+float(i)*.00001,i))
	by_depth.sort()
	_near.clear();var far:=[]
	for j in 4:
		var idx:=int(by_depth[j].y)
		# Side-side occlusion follows the actual flank, not the ranking of
		# four hub centers (which crossed during a diagonal turn). The exact
		# axial silhouette instead separates the two longitudinal axles.
		var near:bool=(idx>=2)==(sin(a)>0.) if absf(cos(a))<.01 else (idx%2==1)==(cos(a)>0.)
		if near:_near.append(idx)
		else:far.append(idx)
	var order:Array=[_ground]
	var nose_near:=sin(a)>=-.00001
	# The bumper is a real low end volume, not a graphic painted onto the
	# bonnet. From the rear its far face is covered by the tyres, floor,
	# bonnet and cabin; only the outer projected extremity may be visible.
	if not nose_near:_append_part(order,"bumper_front")
	for i in far:order.append(_tires[i])
	_append_part(order,"floor")
	for i in far:_append_part(order,"fender_%d"%i)
	var far_side:="left_side" if cos(a)>=0. else "right_side"
	var near_side:="right_side" if cos(a)>=0. else "left_side"
	# Closed rear/bonnet volume behind the open cabin, and the distant side
	# panel. On a rear camera the windshield is physically behind people.
	if nose_near:
		_append_part(order,"rear_body")
	else:
		_append_part(order,"hood");_append_part(order,"windscreen")
	_append_part(order,far_side)
	_append_part(order,"cushions")
	order.append(cabin)
	for i in _near:order.append(_tires[i])
	# The visible flank's arch is outside the bonnet side and must cover
	# it, not disappear behind the full-height side of the bonnet. Only
	# at the exact axial elevation does the end cap cover the inner slips.
	var axial:=absf(cos(a))<.01
	if not axial:
		if nose_near:
			_append_part(order,"windscreen");_append_part(order,"hood")
		else:_append_part(order,"rear_body")
	_append_part(order,near_side)
	for i in _near:_append_part(order,"fender_%d"%i)
	if axial:
		if nose_near:
			_append_part(order,"windscreen");_append_part(order,"hood")
		else:_append_part(order,"rear_body")
	if nose_near:_append_part(order,"bumper_front")
	_append_part(order,"screen_post")
	for j in order.size():move_child(order[j],j)
	_layers.clear()
	for i in 4:
		var seat:Vector2=SEATS[i]
		_layers.append(Vector2(Vector2(seat.x-11.,seat.y).rotated(a).y-.01,i+4))
		_layers.append(Vector2(seat.rotated(a).y,i))
	_layers.sort();cabin.queue_redraw();_ground.queue_redraw()

func project_art_point(point:Vector2,height:float)->Vector2:
	var a:=turn_cell*TAU/float(TURN_VIEWS)
	var q:=point.rotated(a)
	return Vector2(q.x,q.y*.5-height*.866)

func rider_anchor(slot:int)->Vector2:
	# Pelvis is seated just above the top face of the actual cushion, not
	# standing at a screen-space offset above the seat back.
	return project_art_point(SEATS[slot],30.)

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
			draw_rider.emit(slot,rider_anchor(slot))

func _draw_ground()->void:
	# Preserve the existing project's wheel contact treatment. This node is
	# not parented to the sprung body, so the ground does not heave with it.
	for p:Vector2 in AXLES:
		var hub:=p.rotated(turn_cell*TAU/float(TURN_VIEWS))
		hub.y*=.5
		_ground.draw_texture_rect(GameGroundShadow.CONTACT,Rect2(hub-Vector2(13,5),Vector2(26,10)),false)

func visual_phase()->int:return wheel_cell
