extends Node2D
const INDEX_PATH := "res://assets/characters/skeletons/index.json"
const ORDER: Array[String] = [
	"torso","pelvis","head","upper_arm_left","forearm_left","hand_left","upper_arm_right","forearm_right","hand_right",
	"thigh_left","shin_left","foot_left","thigh_right","shin_right","foot_right"]
const PARENTS := {"torso":"root","pelvis":"torso","head":"torso","upper_arm_left":"torso","forearm_left":"upper_arm_left","hand_left":"forearm_left","upper_arm_right":"torso","forearm_right":"upper_arm_right","hand_right":"forearm_right","thigh_left":"torso","shin_left":"thigh_left","foot_left":"shin_left","thigh_right":"torso","shin_right":"thigh_right","foot_right":"shin_right"}
const GAIT := preload("res://assets/characters/gait_motion.gd")
const HIT_ZONE := preload("res://entities/limb_hit_zone.gd")
const LOOSE_PART := preload("res://effects/detached_limb.gd")
const DAMAGEABLE := ["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]
static var _index: Dictionary = {}
static var _cache: Dictionary = {}
var _skin_data: Dictionary = {}
var _atlas: Texture2D
var _skeleton: Skeleton2D
var _bones: Dictionary = {}
var _parts: Dictionary = {}
var _bases: Dictionary = {}
var _hands: Dictionary = {}
var _zones: Dictionary = {}
var _marks: Array[Node2D] = []
var _sprite_scale := Vector2.ONE
var _sprite_offset := Vector2.ZERO
var _direction := -1
var _skin := ""
var _phase := 0.0
var _strength := 0.0
var _motion_speed := 0.0
var _gait_direction := Vector2.DOWN
var _crouch := 0.0
var _radio_pose := 0.0
var _throw_pose := 0.0
var _crawl := false
var _death_progress := 0.0
var _weapon_mode := ""
var _foot_contacts: Dictionary = {}
var _foot_swing: Dictionary = {}

func _vec(v:Array)->Vector2:
	return Vector2(float(v[0]),float(v[1]))

func _build_bones()->void:
	if _skeleton:
		return
	_skeleton=Skeleton2D.new()
	_skeleton.name="Skeleton2D"
	add_child(_skeleton)
	for name in ORDER:
		var bone:=Bone2D.new()
		bone.name=name.capitalize().replace(" ","")
		bone.rest=Transform2D.IDENTITY
		bone.set_autocalculate_length_and_angle(false)
		var parent_name:String=PARENTS[name]
		if parent_name=="root":
			_skeleton.add_child(bone)
		else:
			(_bones[parent_name] as Bone2D).add_child(bone)
		var art:=Sprite2D.new()
		art.name="Art"
		art.centered=false
		art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		bone.add_child(art)
		_bones[name]=bone
		_parts[name]=art

func configure(skin:String,sprite_scale:Vector2,sprite_offset:Vector2)->bool:
	_skin=skin
	_sprite_scale=sprite_scale
	_sprite_offset=sprite_offset
	if _index.is_empty():
		var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH))
		if parsed is Dictionary:
			_index=parsed.get("skins",{})
	if not _index.has(skin):
		visible=false
		_skin_data={}
		disable_hit_zones()
		return false
	_skin_data=_index[skin]
	_atlas=load(str(_skin_data["atlas"])) as Texture2D
	if not _atlas:
		return false
	_build_bones()
	_skeleton.scale=_sprite_scale
	_skeleton.position=_sprite_offset*_sprite_scale
	for part in ORDER:
		if _skin in DAMAGEABLE and not _zones.has(part):
			var zone:=HIT_ZONE.new()
			(_bones[part] as Bone2D).add_child(zone)
			zone.configure(get_parent().get_parent() as Node2D,part)
			_zones[part]=zone
	_direction=-1
	_set_direction(2)
	visible=true
	return true

func is_configured()->bool:
	return not _skin_data.is_empty() and _skeleton!=null and _atlas!=null
func part_count()->int:
	return _parts.size()
func get_part(part:String)->Sprite2D:
	return _parts.get(part) as Sprite2D
func set_weapon_mode(id:String)->void:
	_weapon_mode=id
func ground_anchor()->Vector2:
	return (_vec(_skin_data.get("ground",[0,0]))+_sprite_offset)*_sprite_scale
func shadow_width()->float:
	return float(_skin_data.get("body_width",80))*_sprite_scale.x*1.3
func _set_direction(direction:int)->void:
	if direction==_direction or not is_configured():
		return
	_direction=direction
	var pose:Dictionary=_skin_data["directions"].get(str(direction),{})
	for p in ORDER:
		var info:Dictionary=pose.get(p,{})
		if info.is_empty():
			continue
		var art:=_parts[p] as Sprite2D
		var b:=_bones[p] as Bone2D
		var r:Array=info["rect"]
		var key:="%s:%s:%s:%s:%s"%[_skin,r[0],r[1],r[2],r[3]]
		var tex:=_cache.get(key) as AtlasTexture
		if not tex:
			tex=AtlasTexture.new()
			tex.atlas=_atlas
			tex.region=Rect2(float(r[0]),float(r[1]),float(r[2]),float(r[3]))
			tex.filter_clip=true
			_cache[key]=tex
		art.texture=tex
		art.offset=-_vec(info["pivot"])
		b.position=_vec(info["joint"])
		b.rotation=0
		b.rest=Transform2D(0,b.position)
		_bases[p]=b.position
		_hands[p]=_vec(info["hand"])
		if _zones.has(p):
			_zones[p].update_rect(Vector2(float(r[2]),float(r[3])),_vec(info["pivot"]))
	_refresh_hit_zones()
func _pose_joint(p:String,angle:float,z:int,shift:Vector2=Vector2.ZERO)->void:
	if not _bases.has(p):
		return
	var b:=_bones[p] as Bone2D
	var art:=_parts[p] as Sprite2D
	b.position=Vector2(_bases[p])+shift
	b.rotation=angle
	art.z_index=z
	art.scale=Vector2.ONE
func _len(p:String)->float:
	return Vector2(_bases.get(p,Vector2(0,1))).length()
func set_call_pose(radio:bool,crouch:bool,throw_timer:float,delta:float)->void:
	_radio_pose=move_toward(_radio_pose,1.0 if radio else 0.0,delta*11)
	_crouch=move_toward(_crouch,1.0 if crouch else 0.0,delta*10)
	_throw_pose=clampf(throw_timer/.42,0,1)
func _solve_leg(limb:String,forward:Vector2,sample:Vector3,toe:float,near:bool)->void:
	var thigh:="thigh_"+limb
	var shin:="shin_"+limb
	var foot:="foot_"+limb
	var a:=_len(shin)
	var b:=_len(foot)
	var hip:Vector2=_bases[thigh]
	var torso:=_bones["torso"] as Bone2D
	var ground:=Vector2(_bases["torso"])+hip+Vector2(0,(a+b)*.93)
	ground+=Vector2(forward.x,forward.y*.19)*sample.x
	var ankle:=torso.transform.affine_inverse()*(ground-Vector2(0,sample.y))
	var bend:=-1.0 if forward.x>=-.02 else 1.0
	var sol:=GAIT.solve(ankle-hip,a,b,bend)
	var z:=1 if near else 0
	_pose_joint(thigh,sol.x,z)
	_pose_joint(shin,sol.y,z)
	_pose_joint(foot,-torso.rotation-sol.x-sol.y+toe,z)
	_foot_contacts[limb]=(_bones[foot] as Bone2D).global_position
	_foot_swing[limb]=sample.z>.5
func _solve_arm(limb:String,target:Vector2,bend:float,near:bool,wrist:float=0)->void:
	var upper:="upper_arm_"+limb
	var fore:="forearm_"+limb
	var hand:="hand_"+limb
	var a:=_len(fore)
	var b:=_len(hand)
	var shoulder:Vector2=_bases[upper]
	var sol:=GAIT.solve(target-shoulder,a,b,bend)
	var z:=4 if near else -1
	_pose_joint(upper,sol.x,z)
	_pose_joint(fore,sol.y,z)
	_pose_joint(hand,-sol.x-sol.y+wrist,z)
func update_pose(direction:int,facing:Vector2,velocity:Vector2,attacking:bool,armed:bool,delta:float,tint:Color)->void:
	if not is_configured():
		return
	visible=true
	modulate=tint
	_set_direction(direction)
	var dt:=minf(delta,.05)
	var speed:=velocity.length()
	var moving:=speed>5.0
	var forward:=facing.normalized() if facing.length_squared()>.01 else Vector2.DOWN
	if moving:
		_gait_direction=_gait_direction.lerp(velocity.normalized(),minf(1,dt*12)).normalized()
	_motion_speed=move_toward(_motion_speed,speed,dt*450)
	_strength=move_toward(_strength,1.0 if moving else 0.0,dt*9)
	var span:=_len("shin_left")+_len("foot_left")
	var body_w:=float(_skin_data.get("body_width",80))
	var torso_h:=float((_parts["torso"] as Sprite2D).texture.get_height())
	var running:=clampf((_motion_speed-105)/85,0,1)
	var duty:=lerpf(.60,.46,running)
	var max_stride:=span*lerpf(.43,.50,running)
	var stride_world:=maxf(max_stride*_sprite_scale.x,1)
	var rate:=clampf(_motion_speed*duty/(2*stride_world),.55,3.35)
	var amp:=minf(max_stride,_motion_speed*duty/maxf(2*rate*_sprite_scale.x,.01))*_strength
	if moving or _strength>.001:
		_phase=fposmod(_phase+dt*rate,1)
	var beat:=sin(_phase*TAU)
	var side:=1.0 if forward.x>=-.01 else -1.0
	var near:="right" if side>0 else "left"
	var far:="left" if near=="right" else "right"
	var support:=Vector2(beat*body_w*.022*_strength,-beat*beat*torso_h*.035*_strength)
	support.y+=torso_h*.25*_crouch
	if _crawl:
		_pose_joint("torso",-side*1.10+beat*.045,2,Vector2(side*torso_h*.10,torso_h*.63))
	else:
		_pose_joint("torso",beat*.023*_strength+_crouch*side*.07,2,support)
	_pose_joint("pelvis",0,2)
	_pose_joint("head",-beat*.026*_strength,5)
	var gait_forward:=_gait_direction if moving or _strength>.01 else forward
	var samples:Dictionary={}
	for l in ["left","right"]:
		var ph:=fposmod(_phase+(.5 if l=="right" else 0),1)
		var sample:=GAIT.sample(ph,amp,span*.22*_strength,duty)
		samples[l]=sample
		var toe:=0.0
		if ph>duty*.82 and ph<duty:
			toe=-side*sin((ph-duty*.82)/(duty*.18)*PI)*.18*_strength
		if _crawl:
			_pose_joint("thigh_"+l,side*(.25+beat*.08),0)
			_pose_joint("shin_"+l,side*-.45,0)
			_pose_joint("foot_"+l,.12*side,0)
		else:
			_solve_leg(l,gait_forward,sample,toe,l==near)
	for l in [near,far]:
		var shoulder:Vector2=_bases["upper_arm_"+l]
		var arm_len:=_len("forearm_"+l)+_len("hand_"+l)
		var sign:=-1.0 if l=="left" else 1.0
		var stride:Vector3=samples[l]
		var swing:=-stride.x/maxf(max_stride,.01)
		var target:=shoulder+Vector2(sign*body_w*.025,arm_len*.94)
		target+=Vector2(gait_forward.x,gait_forward.y*.20)*swing*arm_len*.31
		target.y-=absf(swing)*arm_len*.04
		var bend:=side
		var wrist:=0.0
		if _crawl:
			target=shoulder+Vector2(side*(.66+swing*.22)*arm_len,arm_len*.5)
			bend=-side
		elif l==near and _throw_pose>0:
			var progress:=1-_throw_pose
			target=shoulder+Vector2(side*lerpf(-.25,.82,progress),lerpf(-.40,.45,progress))*arm_len
		elif l==near and _radio_pose>.01:
			target=target.lerp(Vector2(sign*body_w*.23,-torso_h*.12),_radio_pose)
		elif armed and l==near:
			target=shoulder+Vector2(forward.x*.58,.42+forward.y*.15)*arm_len
			wrist=forward.angle()*.32
		elif armed and l==far and _weapon_mode not in ["pistol","m1911","sw_model_10","flare_gun","grenade","m26","m18_smoke","m34_wp","mine","claymore","dynamite","barrel","fake_wall",""]:
			var main_hand:=_bones["hand_"+near] as Bone2D
			var torso:=_bones["torso"] as Bone2D
			target=torso.to_local(main_hand.global_position+forward*body_w*_sprite_scale.x*.35)
			bend=-side
		elif attacking:
			target=shoulder+Vector2(forward.x*.82,.38+forward.y*.15)*arm_len
		_solve_arm(l,target,bend,l==near,wrist)
func hand_anchor(facing:Vector2)->Vector2:
	var key:="hand_right" if facing.x>=-.01 else "hand_left"
	if not _bones.has(key):
		return Vector2(0,-14)+facing*10
	return (get_parent() as Node2D).to_local((_bones[key] as Bone2D).to_global(Vector2(_hands[key])*.60))
func set_crawling(value:bool)->void:
	_crawl=value
func set_part_visible(part:String,show:bool)->void:
	var branch:=part
	if part.begins_with("arm_"):
		branch="upper_"+part
	elif part.begins_with("leg_"):
		branch="thigh_"+part.trim_prefix("leg_")
	if _bones.has(branch):
		(_bones[branch] as Bone2D).visible=show
	_refresh_hit_zones()
func _refresh_hit_zones()->void:
	var actor:=get_parent().get_parent() if get_parent() else null
	var live:=actor!=null and not bool(actor.get("is_dead")) and _skin in DAMAGEABLE
	for p in _zones:
		_zones[p].set_active(live and (_bones[p] as Bone2D).is_visible_in_tree())
func disable_hit_zones()->void:
	for p in _zones:
		_zones[p].set_active(false)
func part_at_world_point(p:Vector2)->String:
	var nearest:=INF
	var best:="torso"
	for name in _zones:
		var zone:=_zones[name] as LimbHitZone
		if zone.contains_world_point(p):
			var d:float=zone.shape_node.global_position.distance_squared_to(p)
			if d<nearest:
				nearest=d
				best=name
	return best
func limb_at_world_point(p:Vector2)->String:
	var part:=part_at_world_point(p)
	return str(_zones[part].limb_id) if _zones.has(part) else "torso"
func add_impact_mark(part:String,world_pos:Vector2)->void:
	var key:=part
	if key.begins_with("arm_"):
		key="forearm_"+key.trim_prefix("arm_")
	elif key.begins_with("leg_"):
		key="thigh_"+key.trim_prefix("leg_")
	if not _bones.has(key):
		key="torso"
	var mark:=Sprite2D.new()
	mark.texture=load("res://assets/enemies/damage/impact_mark.svg") as Texture2D
	if not mark.texture:
		mark.free()
		return
	var b:=_bones[key] as Bone2D
	b.add_child(mark)
	mark.position=b.to_local(world_pos)
	mark.scale=Vector2.ONE*(4.5/maxf(.05,_sprite_scale.x)/mark.texture.get_width())
	mark.z_index=7
	_marks.append(mark)
	while _marks.size()>5:
		var old:=_marks.pop_front() as Node2D
		if is_instance_valid(old):
			old.queue_free()
func detach_limb(limb:String,dir:Vector2)->void:
	var names:Array[String]=[]
	match limb:
		"head":names=["head"]
		"arm_left":names=["upper_arm_left","forearm_left","hand_left"]
		"arm_right":names=["upper_arm_right","forearm_right","hand_right"]
		"leg_left":names=["thigh_left","shin_left","foot_left"]
		"leg_right":names=["thigh_right","shin_right","foot_right"]
	if names.is_empty():
		return
	var actor:=get_parent().get_parent() as Node2D
	if not is_instance_valid(actor) or actor.get_parent()==null:
		set_part_visible(limb,false)
		return
	var loose:=LOOSE_PART.new()
	actor.get_parent().add_child(loose)
	loose.global_position=(_bones[names[0]] as Bone2D).global_position
	for name in names:
		var art:=_parts[name] as Sprite2D
		var copy:=Sprite2D.new()
		copy.texture=art.texture
		copy.centered=false
		copy.offset=art.offset
		loose.add_child(copy)
		copy.global_transform=art.global_transform
	loose.kick(dir)
	set_part_visible(limb,false)
func update_death_pose(delta:float,facing:Vector2)->void:
	if not is_configured():
		return
	visible=true
	disable_hit_zones()
	_death_progress=minf(1,_death_progress+delta*4)
	var side:=1.0 if facing.x>=0 else -1.0
	var h:=float((_parts["torso"] as Sprite2D).texture.get_height())
	_pose_joint("torso",-side*lerpf(0,1.48,_death_progress),2,Vector2(0,h*.6*_death_progress))
