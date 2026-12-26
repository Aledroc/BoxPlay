extends RefCounted
# Native visual-only seated rest pose reused by room NPCs and actual
# lobby operatives. No equipment, movement, damage, or combat changes.
const CHAIR_SEAT_HEIGHT:=11.952
static var _bottom_cache:Dictionary={}
static func iso(x:float,y:float)->Vector2:return Vector2(x-y,(x+y)*.5)
static func _art_bottom(part:Sprite2D)->Vector2:
	if not is_instance_valid(part) or not part.texture:return Vector2.ZERO
	var key:=part.texture.get_instance_id()
	if _bottom_cache.has(key):return Vector2(_bottom_cache[key])
	var img:=part.texture.get_image()
	var size:=part.texture.get_size()
	if img==null or img.is_empty():return Vector2(size.x*.5,size.y)
	if img.is_compressed():img.decompress()
	var area:=img.get_used_rect()
	# AtlasTexture normally returns its own region. Guard against the
	# importer returning an unrelated full image.
	if img.get_size()!=Vector2i(size) or area.size.y<=0:return Vector2(size.x*.5,size.y)
	var x_sum:=0.
	var count:=0
	var last:=area.end.y-1
	for xx in range(area.position.x,area.end.x):
		if img.get_pixel(xx,last).a>.16:x_sum+=float(xx)+.5;count+=1
	var point:=Vector2(x_sum/float(count) if count>0 else area.get_center().x,float(area.end.y))
	if _bottom_cache.size()>512:_bottom_cache.clear()
	_bottom_cache[key]=point
	return point

static func _art_drop(rig:Node2D,key:String)->float:
	var part:Sprite2D=rig.get_part(key)
	if not is_instance_valid(part) or not part.texture:return 0.
	return (_art_bottom(part).y+part.offset.y)*part.scale.y*rig._skeleton.scale.y

# Forward ground vectors use the *same* isometric projection as the
# chair art and the table layout. All five body chains use this facing,
# not separate screen-horizontal posing rules for the knees and hands.
static func facing_for(direction:int)->Vector2:
	match direction:
		1:return iso(1.,0.).normalized()
		3:return iso(0.,1.).normalized()
		5:return iso(-1.,0.).normalized()
		7:return iso(0.,-1.).normalized()
		_:return Vector2.from_angle(direction*PI/4.)

static func apply(rig:Node2D,npc:Node2D,direction:int,seat_height:float=CHAIR_SEAT_HEIGHT,foot_height:float=0.)->Dictionary:
	var facing:=facing_for(direction)
	var side:=signf(facing.x)
	var depth_side:=-signf(facing.x*facing.y)
	var rear:=facing.y<0.
	rig._pose_initialized=false
	var torso:Bone2D=rig._bones["torso"]
	var unit:=torso.global_transform.x.length()
	var pelvis:Bone2D=rig._bones["pelvis"]
	var pelvis_drop:=_art_drop(rig,"pelvis")
	var seat:=npc.global_position-Vector2(0.,seat_height)
	var desired_pelvis:=seat-Vector2(0.,pelvis_drop*.82)
	rig._skeleton.position+=desired_pelvis-pelvis.global_position
	var foot_residuals:Array[float]=[]
	var sole_contacts:Array[Vector2]=[]
	var knee_contacts:Array[Vector2]=[]
	var palm_contacts:Array[Vector2]=[]
	var hips:Array[Vector2]=[]
	for leg in ["left","right"]:
		var own_side:=-1. if leg=="left" else 1.
		# Each limb remains in its chair-relative plane. The lateral
		# isometric depth shift agrees with the near/far chair posts.
		var lane:=own_side*depth_side*1.12
		var near:=lane>0.
		var layer:=-2 if near else -5 # knees and thigh art never cover the torso
		var thigh:Bone2D=rig._bones["thigh_"+leg]
		var up:Vector2=rig._bases["shin_"+leg]
		var low:Vector2=rig._bases["foot_"+leg]
		var a:=up.length()*unit
		var b:=low.length()*unit
		var hip_shift:=Vector2(0.,lane/unit)
		var hip:=torso.to_global(Vector2(rig._bases["thigh_"+leg])+hip_shift)
		var boot_drop:=_art_drop(rig,"foot_"+leg)
		var floor_lane:=npc.global_position.y+lane-foot_height
		# Vertical thigh drop follows from seat height and upright shin;
		# its *ground* travel follows the chair's forward axis. The rear
		# knees now travel away from the camera rather than toward it.
		var thigh_drop:=floor_lane-boot_drop-b-hip.y
		var reach:=5.15
		var slope:=facing.y/absf(facing.x)
		while reach>.5 and Vector2(reach,thigh_drop+slope*reach).length()>a*.995:reach-=.05
		var delta:=Vector2(side*reach,thigh_drop+slope*reach)
		var thigh_angle:=delta.angle()-up.angle()
		var shin_global_angle:=PI*.5-low.angle()
		var shin_angle:=shin_global_angle-thigh_angle
		# Project depth by overlap of the rigid, original art, not by
		# stretching a thigh. Each knee is directly above its own ankle.
		var compressed_knee:=delta.rotated(-thigh_angle)/unit
		rig._pose_joint("thigh_"+leg,thigh_angle,layer+3,hip_shift)
		rig._pose_joint("shin_"+leg,shin_angle,layer+2,compressed_knee-up)
		rig._pose_joint("foot_"+leg,-shin_global_angle,layer+1)
		var knee:Bone2D=rig._bones["shin_"+leg]
		var boot:Sprite2D=rig.get_part("foot_"+leg)
		var sole:=boot.to_global(_art_bottom(boot)+boot.offset)
		var floor_sole:=floor_lane+slope*reach
		hips.append(thigh.global_position)
		knee_contacts.append(knee.global_position)
		sole_contacts.append(Vector2(sole.x,floor_sole))
		foot_residuals.append(absf(sole.y-floor_sole))
		# Same side shoulder, elbow dropped toward the same knee. A
		# palm rests on the thigh facing the table, not across the chest.
		var upper:String="upper_arm_"+str(leg)
		var fore:String="forearm_"+str(leg)
		var hand:String="hand_"+str(leg)
		var shoulder_shift:=Vector2(0.,lane*1.42/unit)
		var shoulder_local:=Vector2(rig._bases[upper])+shoulder_shift
		var palm_goal:=knee.global_position-Vector2(side*.72,1.05)
		var hand_roll:=-side*.18
		var palm_local:=torso.to_local(palm_goal)
		var wrist:=palm_local-(Vector2(rig._hands.get(hand,Vector2(0.,6.)))*.60).rotated(hand_roll)
		var first_len:float=rig._len(fore)
		var second_len:float=rig._len(hand)
		var displacement:=wrist-shoulder_local
		var chosen:=Vector2.ZERO;var score:=-INF
		for sign_value in [-1.,1.]:
			var trial:Vector2=rig.GAIT.solve(displacement,first_len,second_len,sign_value)
			var elbow:=Vector2.DOWN.rotated(trial.x)*first_len
			var value:=elbow.y*1.6+own_side*elbow.x*.48
			if value>score:score=value;chosen=trial
		var first_offset:=Vector2(rig._bases[fore]).angle()-PI*.5
		var second_offset:=Vector2(rig._bases[hand]).angle()-PI*.5
		var arm_angle:=chosen.x-first_offset
		var elbow_angle:=chosen.y+first_offset-second_offset
		var upper_layer:=4 if near else 0
		var fore_layer:=4 if near else 2
		var hand_layer:=5 if near else 3
		if rear:
			upper_layer=1 if near else -2
			fore_layer=0 if near else -3
			hand_layer=1 if near else -3
		rig._pose_joint(upper,arm_angle,upper_layer,shoulder_shift)
		rig._pose_joint(fore,elbow_angle,fore_layer)
		rig._pose_joint(hand,hand_roll-arm_angle-elbow_angle,hand_layer)
		palm_contacts.append(rig._palm_world(leg))
	var pelvis_contact:=pelvis.global_position+Vector2(0.,pelvis_drop*.82)
	return {"npc":npc.name,"direction":direction,"facing":facing,"seat":seat,"pelvis_contact":pelvis_contact,"pelvis_error":seat.distance_to(pelvis_contact),"sole_errors":foot_residuals,"sole_contacts":sole_contacts,"hips":hips,"knees":knee_contacts,"palms":palm_contacts}
