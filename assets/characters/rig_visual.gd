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
const LIMB_SIDES: Array[String] = ["left","right"]
const LEG_PARTS: Array[String] = ["thigh_","shin_","foot_"]
const ARM_PARTS: Array[String] = ["upper_arm_","forearm_","hand_"]
const SINGLE_HAND_WEAPONS: Dictionary = {"pistol":true,"m1911":true,"sw_model_10":true,"flare_gun":true,"grenade":true,"m26":true,"m18_smoke":true,"m34_wp":true,"mine":true,"claymore":true,"dynamite":true,"barrel":true,"fake_wall":true,"":true}
const LONG_REACH_SKINS: Dictionary = {"tank":true,"devil":true,"runner":true}
const HIGH_DRAW_SKINS: Dictionary = {"devil":true,"screamer":true,"spitter":true}
const CRAWL_LOW_ANGLE_SKINS: Dictionary = {"tank":true,"swamper":true,"devil":true}
static var EMPTY_PACKED_VEC2 := PackedVector2Array()
static var _index: Dictionary = {}
static var _cache: Dictionary = {}
static var _contact_hull_cache: Dictionary = {}
static var _independent_skin_cache:Dictionary={}
# Immutable per-skin/direction inputs from native art, not animated state.
static var _compact_direction_cache:Dictionary={}
var _skin_data: Dictionary = {}
var _atlas: Texture2D
var _limb_atlas:Texture2D
var _skeleton: Node2D
var _bones: Dictionary = {}
var _parts: Dictionary = {}
var _hidden_parts: Dictionary = {}
var _joint_sockets:Dictionary={}
var _bases: Dictionary = {}
var _hands: Dictionary = {}
var _zones: Dictionary = {}
var _contact_points:Dictionary={}
var _marks: Array[Node2D] = []
var _sprite_scale := Vector2.ONE
var _sprite_offset := Vector2.ZERO
var _direction := -1
var _skin := ""
var _art_density:=1.0
var _cape:Sprite2D
var _phase := 0.0
var _brush_pose:float=-1.
var _strength := 0.0
var _motion_speed := 0.0
var _was_moving:=false
var _settling:=false
var _settle_elapsed:=0.0
var _settle_duration:=.30
var _settle_phase_from:=0.0
var _settle_phase_to:=0.0
var _settle_strength:=0.0
var _settle_speed:=0.0
var _gait_direction := Vector2.DOWN
var _crouch := 0.0
var _sprint_requested:=false
var _run_blend:=0.0
var _locomotion_mode:="idle"
var _radio_pose := 0.0
var _throw_pose := 0.0
var _crawl := false
var _crawl_blend:=0.0
var _crawl_shadow_offset:=Vector2.ZERO
var _crawl_phase:=0.0
# Derived from the same authoritative/replicated limb visibility as damage.
var _crawl_support_mode:="both"
var _single_crawl_blend:=0.0
var _body_crawl_blend:=0.0
var _crawl_support_phase:=0.0
var _crawl_support_planted:=false
var _attack_elapsed:=0.0
var _attack_blend:=0.0
var _attack_stage:=""
var _previous_attack_stage:=""
var _attack_charge:=0.0
var _attack_was_active:=false
var _death_progress := 0.0
var _weapon_mode := ""
var _art_pose_active:=false
var _idle_posed:=false
var _foot_contacts: Dictionary = {}
var _foot_swing: Dictionary = {}
var _full_limb_parts:Dictionary={}
var _display_forward:=Vector2.DOWN
var _is_damageable:bool=false
var _compact_pose_art:bool=false
var _inv_art_density:Vector2=Vector2.ONE
var _body_width:float=80.0
var _ground_vec:Vector2=Vector2.ZERO
var _torso_h:float=0.0
var _bone_lengths:Dictionary={}
# The illustration list only changes when the rig is built/reconfigured.
var _illustration_nodes:Array=[]
# Presentation-only locomotion signature. Human and resident rigs keep
# neutral defaults; infected rigs set authored profiles once per actor.
var _visual_gait:=Vector4(1.,1.,1.,0.) # cadence, stride, transfer lift, lean
var _visual_pose:=Vector4.ZERO # sway, arm reach, elbow width, head tilt
var _visual_crawl:=Vector4(1.,0.,1.,1.) # cadence, contact duty, lift, reach
var _visual_asymmetry:=0.


func _vec(v:Array)->Vector2:
	return Vector2(float(v[0]),float(v[1]))

func _build_bones()->void:
	if _skeleton:
		return
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var plain_joints:=not _needs_legacy_layers()
	# Independently painted sprite limbs are rigid children, not a skinned mesh.
	# Do not build a GPU skeleton when no mesh consumes its bone transforms.
	_skeleton=Node2D.new() if plain_joints else Skeleton2D.new()
	_skeleton.name="Skeleton2D"
	add_child(_skeleton)
	for name in ORDER:
		var bone:Node2D=Node2D.new() if plain_joints else Bone2D.new()
		bone.name=name.capitalize().replace(" ","")
		var skinned:=bone as Bone2D
		if skinned:
			skinned.rest=Transform2D.IDENTITY
			skinned.set_autocalculate_length_and_angle(false)
		var parent_name:String=PARENTS[name]
		if parent_name=="root":
			_skeleton.add_child(bone)
		else:
			(_bones[parent_name] as Node2D).add_child(bone)
		var art:=Sprite2D.new()
		art.name="Art"
		art.centered=false
		art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		bone.add_child(art)
		_bones[name]=bone
		_parts[name]=art

# Independently painted infected have complete anatomical segments in
# every direction. Their legacy seams and hidden patch sprites are never
# visible, so avoid allocating those nodes in the first place.
func _needs_legacy_layers()->bool:
	if not _is_damageable:return true
	if not _independent_skin_cache.has(_skin):
		var independent:=true
		var directions:Dictionary=_skin_data.get("directions",{})
		for direction in range(8):
			var pose:Dictionary=directions.get(str(direction),{})
			for name in ORDER:
				var info:Dictionary=pose.get(name,{})
				if not info.has("independent_rect"):
					independent=false
					break
			if not independent:break
		_independent_skin_cache[_skin]=independent
	return not bool(_independent_skin_cache[_skin])

# For old skins and a runtime change from complete to legacy art,
# create the original layers in exactly their old child order.
func _ensure_legacy_layers()->void:
	for name in ORDER:
		var bone:=_bones[name] as Node2D
		var art:=_parts[name] as Sprite2D
		if name not in ["torso","pelvis","head"] and not _joint_sockets.has(name):
			var socket:=Sprite2D.new()
			socket.name="JointSocket"
			socket.texture=load("res://assets/characters/skeletons/joint_socket.svg") as Texture2D
			socket.visible=false
			socket.material=art.material
			bone.add_child(socket)
			bone.move_child(socket,0)
			_joint_sockets[name]=socket
		if not _hidden_parts.has(name):
			var buried:=Sprite2D.new()
			buried.name="HiddenSurface"
			buried.centered=false
			buried.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			buried.visible=false
			buried.material=art.material
			bone.add_child(buried)
			bone.move_child(buried,1 if _joint_sockets.has(name) else 0)
			_hidden_parts[name]=buried

# Current painted layers only, explicitly excluding colliders and joints
# which do not have a visible illustration.
func illustration_sprites()->Array:
	return illustration_sprites_cached().duplicate()

func illustration_sprites_cached()->Array:
	# Internal read-only view for the hot rendering path.
	if _illustration_nodes.is_empty():
		_illustration_nodes=_parts.values()+_hidden_parts.values()+_joint_sockets.values()
		if is_instance_valid(_cape):_illustration_nodes.append(_cape)
	return _illustration_nodes

func configure(skin:String,sprite_scale:Vector2,sprite_offset:Vector2)->bool:
	_illustration_nodes=[]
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
	_is_damageable=_skin in DAMAGEABLE
	_art_density=float(_skin_data.get("pixel_scale",1.0))
	_inv_art_density=Vector2.ONE/_art_density
	_body_width=float(_skin_data.get("body_width",80))
	_ground_vec=_vec(_skin_data.get("ground",[0,0]))
	_atlas=load(str(_skin_data["atlas"])) as Texture2D
	_limb_atlas=load(str(_skin_data["limb_atlas"])) as Texture2D if _skin_data.has("limb_atlas") else null
	if not _atlas:
		return false
	_build_bones()
	if _needs_legacy_layers():_ensure_legacy_layers()
	_compact_pose_art=_is_damageable and _hidden_parts.is_empty() and _joint_sockets.is_empty()
	if not _cape:
		_cape=Sprite2D.new()
		_cape.texture=load("res://assets/characters/skeletons/gijoe_cape.svg") as Texture2D
		_cape.centered=false
		_cape.z_index=-3
		(_bones["torso"] as Node2D).add_child(_cape)
	_cape.visible=skin=="gijoe" and not bool(_skin_data.get("approved_ref",false))
	_skeleton.scale=_sprite_scale
	_skeleton.position=_sprite_offset*_sprite_scale
	for part in ORDER:
		if _is_damageable and not _zones.has(part):
			var zone:=HIT_ZONE.new()
			(_bones[part] as Node2D).add_child(zone)
			zone.configure(get_parent().get_parent() as Node2D,part)
			_zones[part]=zone
	_direction=-1
	_set_direction(2)
	visible=true
	reset_physics_interpolation()
	return true

func is_configured()->bool:
	return not _skin_data.is_empty() and _skeleton!=null and _atlas!=null
func part_count()->int:
	return _parts.size()
func get_part(part:String)->Sprite2D:
	return _parts.get(part) as Sprite2D
func set_weapon_mode(id:String)->void:
	_weapon_mode=id

func set_brush_pose(phase:float)->void:
	_brush_pose=phase

func _brush_hand_target(shoulder:Vector2,rest:Vector2,arm_len:float,near:bool,side:float)->Vector2:
	# A brief stylized three-part utility animation: reveal, broad
	# silhouette change, return. Skeleton segment lengths remain fixed.
	var p:=clampf(_brush_pose,0.,1.)
	var envelope:=smoothstep(0.,.24,p)*(1.-smoothstep(.72,1.,p))
	if not near:
		return rest.lerp(shoulder+Vector2(-side*.16,.82)*arm_len,envelope*.35)
	var sweep:=smoothstep(.27,.64,p)
	var target:=shoulder+Vector2(side*lerpf(-.23,.73,sweep),lerpf(-.25,.36,sweep))*arm_len
	return rest.lerp(target,envelope)

func ground_anchor()->Vector2:
	return ((Vector2.ZERO if _skin_data.is_empty() else _ground_vec)+_sprite_offset+_crawl_shadow_offset)*_sprite_scale
func shadow_width()->float:
	return (80.0 if _skin_data.is_empty() else _body_width)*_sprite_scale.x*lerpf(1.3,1.8,_crawl_blend)
func _direction_texture(tex:AtlasTexture)->AtlasTexture:
	return tex

func _set_direction(direction:int)->void:
	if direction==_direction or not is_configured():
		return
	_direction=direction
	_idle_posed=false
	var skin_cache:Dictionary={}
	var prepared:Array=[]
	if _compact_pose_art:
		skin_cache=_compact_direction_cache.get(_skin,{})
		prepared=skin_cache.get(direction,[])
	if not prepared.is_empty():
		for row:Dictionary in prepared:
			var p:String=row.part
			var art:=_parts[p] as Sprite2D
			var b:=_bones[p] as Node2D
			_full_limb_parts[p]=row.independent
			art.texture=_direction_texture(row.texture)
			art.offset=row.offset
			art.scale=_inv_art_density
			_contact_points[p]=row.hull
			b.position=row.joint
			b.rotation=0
			if b is Bone2D:(b as Bone2D).rest=Transform2D(0,b.position)
			_bases[p]=b.position
			_bone_lengths[p]=row.length
			_hands[p]=row.hand
			if _zones.has(p) and row.shape!=null:
				var zone:=_zones[p] as LimbHitZone
				zone.shape_node.shape=row.shape
				zone.shape_node.position=row.center
	else:
		var pose:Dictionary=_skin_data["directions"].get(str(direction),{})
		for p in ORDER:
			var info:Dictionary=pose.get(p,{})
			if info.is_empty():
				continue
			var art:=_parts[p] as Sprite2D
			var b:=_bones[p] as Node2D
			var independent:=info.has("independent_rect")
			_full_limb_parts[p]=independent
			var r:Array=info["independent_rect"] if independent else info["rect"]
			var pivot:Array=info["independent_pivot"] if independent else info["pivot"]
			var hit_poly:Array=info.get("independent_hit_polygon",[]) if independent else info.get("hit_polygon",[])
			var key:="%s:%s:%s:%s:%s:%s"%[_skin,str(independent),r[0],r[1],r[2],r[3]]
			var tex:=_cache.get(key) as AtlasTexture
			if not tex:
				tex=AtlasTexture.new()
				tex.atlas=_limb_atlas if independent and _limb_atlas!=null else _atlas
				tex.region=Rect2(float(r[0]),float(r[1]),float(r[2]),float(r[3]))
				tex.filter_clip=true
				_cache[key]=tex
			art.texture=_direction_texture(tex)
			art.offset=-_vec(pivot)*_art_density
			art.scale=Vector2.ONE/_art_density
			var pose_key:="%s:%d:%s"%[_skin,direction,p]
			if not _contact_hull_cache.has(pose_key):
				var hull_points:=PackedVector2Array()
				for xy:Array in hit_poly:
					hull_points.append(Vector2(float(xy[0]),float(xy[1]))+art.offset)
				_contact_hull_cache[pose_key]=hull_points
			_contact_points[p]=_contact_hull_cache[pose_key]
			var hidden:=_hidden_parts.get(p) as Sprite2D
			if hidden:
				hidden.visible=false
				hidden.texture=null
				if info.has("hidden_rect") and not independent:
					var hr:Array=info["hidden_rect"]
					var hk:="%s:hidden:%s:%s:%s:%s"%[_skin,hr[0],hr[1],hr[2],hr[3]]
					var ht:=_cache.get(hk) as AtlasTexture
					if not ht:
						ht=AtlasTexture.new()
						ht.atlas=_atlas
						ht.region=Rect2(float(hr[0]),float(hr[1]),float(hr[2]),float(hr[3]))
						ht.filter_clip=true
						_cache[hk]=ht
					hidden.texture=_direction_texture(ht)
					hidden.offset=-_vec(info.get("hidden_pivot",info["pivot"]))*_art_density
					hidden.scale=art.scale
			if _joint_sockets.has(p):
				var socket:=_joint_sockets[p] as Sprite2D
				socket.modulate=Color(str(info.get("socket_color","#77734c")))
				socket.scale=Vector2.ONE*float(info.get("socket_radius",3.0))*2.0/64.0
				socket.visible=false
			b.position=_vec(info["joint"])
			b.rotation=0
			if b is Bone2D:(b as Bone2D).rest=Transform2D(0,b.position)
			_bases[p]=b.position
			_bone_lengths[p]=b.position.length()
			_hands[p]=_vec(info["hand"])
			if _zones.has(p):
				if hit_poly.size()>=3:
					_zones[p].update_art_polygon(hit_poly,_vec(pivot),_art_density,pose_key)
				else:_zones[p].update_rect(Vector2(float(r[2]),float(r[3]))/_art_density,_vec(pivot),pose_key)
			if _compact_pose_art:
				var zone:=_zones.get(p) as LimbHitZone
				prepared.append({"part":p,"independent":independent,"texture":tex,"offset":art.offset,"hull":_contact_points[p],"joint":b.position,"length":_bone_lengths[p],"hand":_hands[p],"shape":zone.shape_node.shape if zone else null,"center":zone.shape_node.position if zone else Vector2.ZERO})
		if _compact_pose_art and not prepared.is_empty():
			skin_cache[direction]=prepared
			_compact_direction_cache[_skin]=skin_cache
	if _cape and _cape.visible:
		_cape.scale=Vector2.ONE*(_body_width/104.0)
		_cape.offset=Vector2(-55,-3)
		_cape.flip_h=direction in [3,4,5]
	var torso_art:=_parts.get("torso") as Sprite2D
	if torso_art and torso_art.texture:
		_torso_h=float(torso_art.texture.get_height())/_art_density
	_refresh_hit_zones()
func _pose_joint(p:String,angle:float,z:int,shift:Vector2=Vector2.ZERO)->void:
	if not _bases.has(p):
		return
	var b:=_bones[p] as Node2D
	var art:=_parts[p] as Sprite2D
	# Complete infected parts do not have legacy patches or sockets.
	# Avoid reassigning identical transforms/depth to their canvas nodes.
	# Read the actual current properties rather than shadowing their state.
	var point:Vector2=Vector2(_bases[p])+shift
	if _compact_pose_art:
		if b.position!=point:b.position=point
		if b.rotation!=angle:b.rotation=angle
		if art.z_index!=z:art.z_index=z
		if art.scale!=_inv_art_density:art.scale=_inv_art_density
		return
	b.position=point
	b.rotation=angle
	art.z_index=z
	art.scale=_inv_art_density
	var socket:=_joint_sockets.get(p) as Sprite2D
	var shift_sq:=shift.length_squared()
	if socket:
		socket.z_index=z-1
		var parent_joint:=b.get_parent() as Node2D
		socket.visible=not bool(_full_limb_parts.get(p,false)) and (absf(angle)>.085 or (parent_joint!=null and absf(parent_joint.rotation)>.10) or shift_sq>.64)
	var hidden:=_hidden_parts.get(p) as Sprite2D
	if hidden:
		hidden.z_index=z
		var parent_bone:=b.get_parent() as Node2D
		var parent_flex:=absf(parent_bone.rotation) if parent_bone else 0.0
		hidden.visible=hidden.texture!=null and ((_art_pose_active and p!="head") or absf(angle)>.11 or shift_sq>2.25 or parent_flex>.15 or _crawl)
func _len(p:String)->float:
	return float(_bone_lengths.get(p,1.0))
func set_attack_stage(stage:String,charge:float=0.0)->void:
	_attack_stage=stage
	_attack_charge=clampf(charge,0.0,1.0)
func set_locomotion_mode(sprinting:bool)->void:
	_sprint_requested=sprinting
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
	var torso:=_bones["torso"] as Node2D
	var rest_a:Vector2=_bases[shin]
	var rest_b:Vector2=_bases[foot]
	var offset_a:=rest_a.angle()-PI*.5
	var offset_b:=rest_b.angle()-PI*.5
	# A fixed-length two-bone chain. Foot contact and ankle travel are
	# computed in the ground plane, then projected into the isometric image.
	# No independently translating thighs, no knee caps that destroy IK.
	var rest_ankle:=hip+rest_a+rest_b
	var center:=float(Vector2(_bases["pelvis"]).x)
	var narrow:=lerpf(rest_ankle.x,center+signf(rest_ankle.x-center)*maxf(5.0,absf(hip.x)*.91),.24*_strength)
	var projected:=Vector2(forward.x,forward.y*.36)
	var ground:=Vector2(_bases["torso"])+Vector2(narrow,rest_ankle.y)+projected*sample.x-Vector2(0,sample.y)
	var goal:=torso.transform.affine_inverse()*ground-hip
	var side_sign:=1.0 if forward.x>=0 else -1.0
	# Frontal steps bend in depth, not outwards. For the near leg use the
	# same forward bending direction as the hip and keep soles horizontal.
	var bend:=-side_sign
	if absf(forward.x)<.23:bend=1.0 if limb=="left" else -1.0
	var sol:=GAIT.solve(goal,a,b,bend)
	var a_rot:=wrapf(sol.x-offset_a,-PI,PI)
	var b_rot:=wrapf(sol.y+offset_a-offset_b,-PI,PI)
	# Smoothly resolve the last fraction of a step into the exact rest pose.
	if _strength<.10 and _crouch<.01 and _crawl_blend<.01:
		a_rot*=smoothstep(0.0,.10,_strength)
		b_rot*=smoothstep(0.0,.10,_strength)
	var z:=1 if near else 0
	_pose_joint(thigh,a_rot,z)
	_pose_joint(shin,b_rot,z)
	_pose_joint(foot,-torso.rotation-a_rot-b_rot+toe,z)
	_foot_contacts[limb]=(_bones[foot] as Node2D).global_position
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
	var a_offset:=Vector2(_bases[fore]).angle()-PI*.5
	var b_offset:=Vector2(_bases[hand]).angle()-PI*.5
	var a_rot:=sol.x-a_offset
	var b_rot:=sol.y+a_offset-b_offset
	_pose_joint(upper,a_rot,z)
	_pose_joint(fore,b_rot,z)
	_pose_joint(hand,-a_rot-b_rot+wrist,z)
func update_pose(direction:int,facing:Vector2,velocity:Vector2,attacking:bool,armed:bool,delta:float,tint:Color)->void:
	if not is_configured():
		return
	if not visible:visible=true
	if modulate!=tint:modulate=tint
	_set_direction(direction)
	var dt:=minf(delta,.05)
	var speed:=velocity.length()
	_crawl_blend=move_toward(_crawl_blend,1.0 if _crawl else 0.0,dt*4.4)
	var left_present:bool=(_bones["upper_arm_left"] as Node2D).visible
	var right_present:bool=(_bones["upper_arm_right"] as Node2D).visible
	_crawl_support_mode="both"
	if _crawl:
		if left_present and not right_present:_crawl_support_mode="left"
		elif right_present and not left_present:_crawl_support_mode="right"
		elif not left_present and not right_present:_crawl_support_mode="body"
	var single_support:=_crawl_support_mode=="left" or _crawl_support_mode=="right"
	_single_crawl_blend=move_toward(_single_crawl_blend,1.0 if single_support else 0.0,dt*6.0)
	_body_crawl_blend=move_toward(_body_crawl_blend,1.0 if _crawl_support_mode=="body" else 0.0,dt*5.0)
	if _crawl and (speed>3.0 or (single_support and speed>.5) or (_crawl_support_mode=="body" and speed>.15)):
		var rate:=clampf(speed*.072,.65,2.1)
		if _crawl_support_mode=="body":rate=clampf(speed*.12,.25,.65)
		elif _crawl_support_mode=="both":rate*=_visual_crawl.x
		_crawl_phase=fposmod(_crawl_phase+dt*rate,1.0)
	elif _crawl and single_support:
		# Stop after the support hand finishes its recovery, not mid-air.
		var prior:=fposmod(_crawl_phase+(.5 if _crawl_support_mode=="right" else 0.),1.)
		if prior>.72:_crawl_phase=fposmod(_crawl_phase+minf(1.-prior,dt*1.4),1.)
	_crawl_support_phase=fposmod(_crawl_phase+(.5 if _crawl_support_mode=="right" else 0.),1.)
	_crawl_support_planted=false
	var active_attack:=attacking or not _attack_stage.is_empty()
	if active_attack and (not _attack_was_active or (not _previous_attack_stage.is_empty() and _attack_stage.is_empty())):
		_attack_elapsed=0.0
	_previous_attack_stage=_attack_stage
	if active_attack:
		_attack_elapsed+=dt
	_attack_was_active=active_attack
	_attack_blend=move_toward(_attack_blend,1.0 if active_attack else 0.0,dt*(12.0 if active_attack else 5.0))
	# Melee impact, withdrawal and recovery; windup/cast uses the actor's real timers.
	var melee_release:=pow(clampf(1.0-_attack_elapsed/.42,0.0,1.0),.8)*_attack_blend
	var cast_charge:=_attack_charge*_attack_blend if (_attack_stage=="windup" or _attack_stage=="scream") else 0.0
	var cast_release:=melee_release if _attack_stage.is_empty() else 0.0
	var moving:=speed>5.0
	var forward:=facing.normalized() if facing.length_squared()>.01 else Vector2.DOWN
	if moving:
		# Resume the phase actually reached, even if a stop animation is in progress.
		_settling=false
		_gait_direction=_gait_direction.lerp(velocity.normalized(),minf(1,dt*12)).normalized()
		_motion_speed=move_toward(_motion_speed,speed,dt*450)
		_strength=move_toward(_strength,1.0,dt*7)
	elif _was_moving:
		# Finish the current transfer to the next heel-contact boundary.
		_settling=true
		_settle_elapsed=0.0
		_settle_phase_from=_phase
		_settle_phase_to=ceil((_phase+.035)*2.0)*.5
		_settle_strength=_strength
		_settle_speed=_motion_speed
		_settle_duration=clampf(.20+(_settle_phase_to-_settle_phase_from)*.40,.23,.40)
	_was_moving=moving
	if _settling:
		_settle_elapsed=minf(_settle_duration,_settle_elapsed+dt)
		var t:=_settle_elapsed/_settle_duration
		var eased:=t*t*(3.0-2.0*t)
		_phase=fposmod(lerpf(_settle_phase_from,_settle_phase_to,eased),1.0)
		_strength=_settle_strength*(1.0-eased)
		_motion_speed=_settle_speed*(1.0-eased)
		if t>=1.0:
			_settling=false
	elif not moving:
		_motion_speed=0.0
		_strength=0.0
	var span:=_len("shin_left")+_len("foot_left")
	var body_w:=_body_width
	var torso_h:=_torso_h
	# Only the explicit sprint input causes the human run cycle. Enemy
	# fast pursuit uses the equivalent cycle based on its real velocity.
	var wants_run:bool=((_skin=="runner" or _motion_speed>105) if _is_damageable else _sprint_requested) and moving and _crouch<.15
	_run_blend=move_toward(_run_blend,1.0 if wants_run else 0.0,dt*5.0)
	var running:=_run_blend
	_locomotion_mode="crouch" if _crouch>.5 else "run" if running>.5 else "walk" if moving else "stop" if _settling else "idle"
	var duty:=lerpf(lerpf(.64,.48,running),.73,_crouch)
	var max_stride:=span*lerpf(lerpf(.31,.43,running),.20,_crouch)*_visual_gait.y
	var stride_world:=maxf(max_stride*_sprite_scale.x,1)
	var natural_rate:=lerpf(1.02,2.25,clampf(_motion_speed/128.0,0.0,1.0))
	if _skin=="tank":natural_rate*=.78
	elif _skin=="runner":natural_rate*=1.14
	var rate:=lerpf(lerpf(natural_rate,2.75,running),1.52,_crouch)*_visual_gait.x
	var amp:=minf(max_stride,_motion_speed*duty/maxf(2*rate*_sprite_scale.x,.01))*_strength
	if moving:
		_phase=fposmod(_phase+dt*rate,1)
	var beat:=sin(_phase*TAU)
	var style_weight:=_strength*(1.-_crawl_blend)*(1.-_attack_blend)
	var side:=1.0 if forward.x>=-.01 else -1.0
	var near:="left" if side>0 else "right"
	var far:="right" if near=="left" else "left"
	var support:=Vector2(beat*body_w*.018*_strength,span*lerpf(.042,.065,running)*_strength-absf(beat)*span*lerpf(.014,.028,running)*_strength)
	support.x+=_gait_direction.x*torso_h*.075*running
	support.y+=torso_h*.30*_crouch
	support.x+=beat*body_w*_visual_pose.x*.07*style_weight
	support.y+=sin(_phase*TAU+PI*.5)*span*_visual_pose.x*.018*style_weight
	_art_pose_active=moving or _settling or armed or _attack_blend>.01 or _crawl_blend>.01 or _crouch>.01 or _radio_pose>.01 or _throw_pose>.01
	var pull:=lerpf(sin(_crawl_phase*TAU),sin(_crawl_support_phase*TAU),_single_crawl_blend)
	var torso_angle:=beat*.012*_strength+_crouch*side*.08+_gait_direction.x*.10*running
	torso_angle+=(_gait_direction.x*_visual_gait.w+beat*_visual_pose.x*.035)*style_weight
	if not armed:
		torso_angle+=side*.18*cast_charge-side*.19*cast_release
		support+=Vector2(forward.x*torso_h*.12*cast_release,-torso_h*.045*cast_charge)
	# Heavy mutant lowers its center of mass and braces both shoulders during
	# the actual special charge; leg IK still solves in this torso transform.
	var charge_brace:float=_attack_blend*_attack_charge if _skin=="tank" and _attack_stage=="charge" else 0.
	torso_angle+=forward.x*.19*charge_brace
	support+=Vector2(forward.x*torso_h*.07,torso_h*.075)*charge_brace
	var crawl_angle:=side*(.83 if CRAWL_LOW_ANGLE_SKINS.has(_skin) else 1.02)+pull*.035
	# The surviving shoulder bears weight, and the torso follows the same
	# hand's pull/recovery cycle. Ordinary alternating crawl is unchanged.
	var support_side:float=-1. if _crawl_support_mode=="left" else 1.
	crawl_angle+=support_side*_single_crawl_blend*(.038+.024*pull)
	crawl_angle+=side*.045*_body_crawl_blend
	var ground_y:=_ground_vec.y
	var root_base:Vector2=_bases["torso"]
	var mean_arm:=(_len("forearm_left")+_len("hand_left")+_len("forearm_right")+_len("hand_right"))*.5
	var crawl_shift:=Vector2(side*torso_h*(.04+.04*pull),ground_y-root_base.y-mean_arm*.76)
	crawl_shift+=Vector2(forward.x*mean_arm*.08*pull+support_side*body_w*.025,-mean_arm*.018*pull)*_single_crawl_blend
	crawl_shift.y+=mean_arm*.07*_body_crawl_blend
	_pose_joint("torso",lerpf(torso_angle,crawl_angle,_crawl_blend),2,support.lerp(crawl_shift,_crawl_blend))
	_pose_joint("pelvis",0,1)
	_pose_joint("head",-beat*.012*_strength+-crawl_angle*.86*_crawl_blend-side*.20*cast_charge+side*.08*cast_release+(_visual_pose.w*sin(_phase*TAU+.65)-_gait_direction.x*_visual_gait.w*.36)*style_weight+_visual_asymmetry*.13*(1.-_attack_blend)*(1.-_crawl_blend),5)
	var gait_forward:=_gait_direction if moving or _strength>.01 else forward
	if not moving and not _settling and _crawl_blend<.01 and not armed and _attack_blend<.01 and _radio_pose<.01 and _crouch<.01 and _throw_pose<.01:
		if _idle_posed:
			return
		for l in LIMB_SIDES:
			var leg_z:=1 if l==near else 0
			var arm_z:=4 if l==near else -1
			for name in LEG_PARTS:_pose_joint(name+l,0.0,leg_z)
			for name in ARM_PARTS:_pose_joint(name+l,0.0,arm_z)
			if _is_damageable:
				var idle_sign:=-1. if l=="left" else 1.
				_pose_joint("upper_arm_"+l,idle_sign*(_visual_pose.z*.30+_visual_asymmetry*.14),arm_z)
				_pose_joint("forearm_"+l,side*_visual_pose.y*.18,arm_z)
		_idle_posed=true
		return
	_idle_posed=false
	var sample_left:=Vector3.ZERO
	var sample_right:=Vector3.ZERO
	for l in LIMB_SIDES:
		var ph:=fposmod(_phase+(.5 if l=="right" else 0),1)
		var asym:=1.+_visual_asymmetry*(-1. if l=="left" else 1.)*style_weight
		var sample:=GAIT.sample(ph,amp*asym,span*lerpf(lerpf(.13,.21,running),.075,_crouch)*_strength*_visual_gait.z*asym,duty)
		if l=="left":sample_left=sample
		else:sample_right=sample
		var toe:=0.0
		if ph>duty*.82 and ph<duty:
			toe=-side*sin((ph-duty*.82)/(duty*.18)*PI)*.18*_strength
		_solve_leg(l,gait_forward,sample,toe,l==near)
		if _crawl_blend>.01:
			var drag:=sin(_crawl_phase*TAU+(PI if l=="right" else 0.0))
			var th:=_bones["thigh_"+l] as Node2D
			var sh:=_bones["shin_"+l] as Node2D
			var ft:=_bones["foot_"+l] as Node2D
			_pose_joint("thigh_"+l,lerpf(th.rotation,-side*(.14+drag*.13),_crawl_blend),0)
			_pose_joint("shin_"+l,lerpf(sh.rotation,side*(.17+.28*maxf(0,drag)),_crawl_blend),0)
			_pose_joint("foot_"+l,lerpf(ft.rotation,-.10*side,_crawl_blend),0)
	for arm_idx in 2:
		var l:=near if arm_idx==0 else far
		var shoulder:Vector2=_bases["upper_arm_"+l]
		var arm_len:=_len("forearm_"+l)+_len("hand_"+l)
		var sign:=-1.0 if l=="left" else 1.0
		var stride:Vector3=sample_left if l=="left" else sample_right
		var swing:=-stride.x/maxf(max_stride,.01)
		var arm_swing:=gait_forward.x*swing*lerpf(lerpf(.43,.64,running),.24,_crouch)
		var rest_arm:=Vector2(_bases["forearm_"+l])+Vector2(_bases["hand_"+l])
		var target:=shoulder+rest_arm.rotated(-arm_swing)*lerpf(.998,.80,running)+Vector2(sign*body_w*.010,0)
		target.y-=absf(gait_forward.y)*maxf(0.0,swing)*arm_len*.105
		if _is_damageable and _attack_blend<.05:
			target=target.lerp(shoulder+Vector2(forward.x*.28,.83+forward.y*.09)*arm_len,.28)
			var asym_arm:=1.+_visual_asymmetry*sign
			target+=Vector2(forward.x*_visual_pose.y*asym_arm+sign*_visual_pose.z,-_visual_pose.y*.36*asym_arm)*arm_len*style_weight
		var bend:=side
		var wrist:=0.0
		if _crawl_blend>.01:
			# Arms alternately extend to plant, then pull the body over their hands.
			var p:=fposmod(_crawl_phase+(.5 if l=="right" else 0.0),1.0)
			var one_arm:bool=single_support and l==_crawl_support_mode
			var solo_mix:=_single_crawl_blend if one_arm else 0.0
			# One arm spends more of its own cycle in contact, pulls the torso
			# forward, then lifts/reaches again. The missing branch never takes
			# a turn or occludes its visible counterpart.
			var paired_style:=1.-solo_mix if _crawl_support_mode=="both" else 0.
			var contact_duty:=clampf(lerpf(.60,.72,solo_mix)+_visual_crawl.y*paired_style,.46,.78)
			var reach_front:=lerpf(.88,.97,solo_mix)*lerpf(1.,_visual_crawl.w,paired_style);var reach_back:=lerpf(.16,.09,solo_mix)
			var pull_x:=lerpf(reach_front,reach_back,smoothstep(0.,contact_duty,p)) if p<contact_duty else lerpf(reach_back,reach_front,smoothstep(contact_duty,1.,p))
			var lift:=sin(clampf((p-contact_duty)/maxf(1.-contact_duty,.01),0.,1.)*PI)*lerpf(.22,.33,solo_mix)*lerpf(1.,_visual_crawl.z,paired_style)
			var clearance:=lerpf(.10,.045,solo_mix)
			var torso_bone:=_bones["torso"] as Node2D
			var shoulder_world:=torso_bone.transform*shoulder
			var ground_target:=Vector2(shoulder_world.x+forward.x*arm_len*(pull_x*.85+.12),ground_y-arm_len*(clearance+lift))
			if one_arm:_crawl_support_planted=p<contact_duty
			var crawl_target:=torso_bone.transform.affine_inverse()*ground_target
			if active_attack and l==near:crawl_target+=Vector2(forward.x,0).rotated(-torso_bone.rotation)*arm_len*.20*melee_release
			target=target.lerp(crawl_target,_crawl_blend)
			bend=-side
		elif _brush_pose>=0. and not _is_damageable:
			target=_brush_hand_target(shoulder,target,arm_len,l==near,side)
			bend=side if l==near else -side
			wrist=side*lerpf(-.24,.30,smoothstep(.27,.64,_brush_pose)) if l==near else 0.
		elif l==near and _throw_pose>0:
			var progress:=1-_throw_pose
			target=shoulder+Vector2(side*lerpf(-.25,.82,progress),lerpf(-.40,.45,progress))*arm_len
		elif l==near and _radio_pose>.01:
			target=target.lerp(Vector2(sign*body_w*.23,-torso_h*.12),_radio_pose)
		elif armed and l==near and (running<.5 or attacking):
			target=shoulder+Vector2(forward.x*.58,.42+forward.y*.15)*arm_len
			wrist=forward.angle()*.32
		elif armed and l==far and (running<.5 or attacking) and not SINGLE_HAND_WEAPONS.has(_weapon_mode):
			var main_hand:=_bones["hand_"+near] as Node2D
			var torso:=_bones["torso"] as Node2D
			target=torso.to_local(main_hand.global_position+forward*body_w*_sprite_scale.x*.35)
			bend=-side
		elif charge_brace>.01 and not armed:
			var brace:=shoulder+Vector2(forward.x*.58+sign*.10,.42+forward.y*.20)*arm_len
			target=target.lerp(brace,charge_brace)
			bend=side if l==near else -side
			wrist=side*.16*charge_brace
		elif _attack_blend>.01 and not armed:
			var reach:=.88 if LONG_REACH_SKINS.has(_skin) else .68
			var strike_strength:=melee_release*(1.0 if l==near else .72)
			var strike:=shoulder+Vector2(forward.x*reach,.28+forward.y*.23)*arm_len
			var draw_back:=shoulder+Vector2(-forward.x*.30,-.18 if HIGH_DRAW_SKINS.has(_skin) else .33)*arm_len
			if _skin=="bomber" and _attack_stage=="windup":
				draw_back=shoulder+Vector2(sign*.35,.10)*arm_len
			if _attack_stage=="scream":
				draw_back=shoulder+Vector2(sign*.66,-.28)*arm_len
				wrist=sign*.23*cast_charge
			target=target.lerp(draw_back,cast_charge).lerp(strike,strike_strength)
			if _skin=="tank":wrist=side*.22*strike_strength
		_solve_arm(l,target,bend,l==near or (_crawl_blend>.1 and single_support and l==_crawl_support_mode),wrist)
	if _crawl_blend>.01:
		_align_crawl_to_ground()
	else:_crawl_shadow_offset=Vector2.ZERO

func _align_crawl_to_ground()->void:
	# Rest the surviving limbs against the same ground plane as walking.
	# Actual art extents are derived from the source alpha hulls, not the
	# padded atlas cell. The shadow follows the horizontal body silhouette.
	var bottom:=-INF
	var left:=INF
	var right:=-INF
	var to_skeleton:=_skeleton.global_transform.affine_inverse()
	for name in ORDER:
		var art:=_parts[name] as Sprite2D
		if not art.is_visible_in_tree():continue
		var points:PackedVector2Array=_contact_points.get(name,EMPTY_PACKED_VEC2)
		if points.is_empty():continue
		# One transform per articulated part, rather than two scene-tree
		# coordinate conversions per outline vertex for every crawler.
		var xform:=to_skeleton*art.global_transform
		for local:Vector2 in points:
			var pt:=xform*local
			bottom=maxf(bottom,pt.y)
			left=minf(left,pt.x)
			right=maxf(right,pt.x)
	if bottom>-INF:
		var desired:Vector2=_ground_vec
		var torso:=_bones["torso"] as Node2D
		torso.position.y+=(desired.y-bottom)*_crawl_blend
		_crawl_shadow_offset=Vector2((left+right)*.5-desired.x,0)*_crawl_blend
func hand_anchor(facing:Vector2)->Vector2:
	var key:="hand_left" if facing.x>=-.01 else "hand_right"
	if not _bones.has(key):
		return Vector2(0,-14)+facing*10
	return (get_parent() as Node2D).to_local((_bones[key] as Node2D).to_global(Vector2(_hands[key])*.60))
func set_crawling(value:bool)->void:
	_crawl=value
func set_part_visible(part:String,show:bool)->void:
	var branch:=part
	if part.begins_with("arm_"):
		branch="upper_"+part
	elif part.begins_with("leg_"):
		branch="thigh_"+part.trim_prefix("leg_")
	if _bones.has(branch):
		(_bones[branch] as Node2D).visible=show
	_refresh_hit_zones()
func _refresh_hit_zones()->void:
	var actor:=get_parent().get_parent() if get_parent() else null
	var is_dead_val: Variant = actor.get("is_dead") if actor != null else null
	var live: bool = actor!=null and not (is_dead_val is bool and is_dead_val) and _skin in DAMAGEABLE and not (actor is CreatureBase and actor.is_ground_emerging())
	for p in _zones:
		_zones[p].set_active(live and (_bones[p] as Node2D).is_visible_in_tree())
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
	mark.hide()
	mark.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	mark.texture=load("res://assets/enemies/damage/impact_mark.svg") as Texture2D
	if not mark.texture:
		mark.free()
		return
	var b:=_bones[key] as Node2D
	b.add_child(mark)
	mark.position=b.to_local(world_pos)
	mark.scale=Vector2.ONE*(4.5/maxf(.05,_sprite_scale.x)/mark.texture.get_width())
	mark.z_index=7
	mark.show()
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
	# Detached pieces outlive their source's crowd slot. Restore the
	# original actor material before copying its art and wound uniforms.
	var visual:=get_parent()
	if visual and "_illustration_light" in visual:
		GameGroundShadow.restore_crowd_field(illustration_sprites(),visual.get("_illustration_light"))
	var loose:=LOOSE_PART.new()
	actor.get_parent().add_child(loose)
	loose.global_position=(_bones[names[0]] as Node2D).global_position
	for limb_index in names.size():
		var name:=names[limb_index]
		var art:=_parts[name] as Sprite2D
		var underlying:=_hidden_parts.get(name) as Sprite2D
		if underlying and underlying.texture and not bool(_full_limb_parts.get(name,false)):
			var patch:=Sprite2D.new()
			patch.hide()
			patch.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
			patch.texture=underlying.texture
			patch.centered=false
			patch.offset=underlying.offset
			patch.z_index=(names.size()-limb_index)*2-1
			loose.add_child(patch)
			patch.global_transform=underlying.global_transform
			patch.show()
		var copy:=Sprite2D.new()
		copy.hide()
		copy.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		copy.texture=art.texture
		if art.get_instance_shader_parameter("wound")!=null:
			copy.material=art.material
			for param in ["wound_rect","wound","jaw_cut","anatomy"]:
				copy.set_instance_shader_parameter(param,art.get_instance_shader_parameter(param))
		copy.centered=false
		copy.offset=art.offset
		copy.z_index=(names.size()-limb_index)*2
		loose.add_child(copy)
		preload("res://assets/characters/painted_surface_cache.gd").transfer(art,copy)
		copy.global_transform=art.global_transform
		copy.show()
		if actor.is_in_group("enemies"):
			var box:=copy.get_rect()
			var center:=box.position+box.size*Vector2(.5,.31 if limb_index==0 else .6)
			preload("res://effects/blood_print.gd").place(copy,copy.to_global(center),dir,4.2 if limb_index==0 else 2.1)
	if actor.has_method("blood_ground"):
		var stream:=preload("res://effects/blood_stream.gd").new()
		stream.anchor=_bones[names[0]]
		stream.actor=actor
		stream.direction=dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT
		stream.speed=randf_range(93.,136.)
		stream.volume=20. if limb=="head" else 14.
		actor.get_parent().add_child(stream)
	loose.reset_physics_interpolation()
	loose.kick(dir,actor.blood_ground() if actor.has_method("blood_ground") else actor.global_position,limb)
	set_part_visible(limb,false)
# A new life starts from the same complete authored body, not the last
# lying/crouching frame. This is presentation state only.
func reset_life_pose()->void:
	_death_progress=0.;_phase=0.;_strength=0.;_motion_speed=0.
	_was_moving=false;_settling=false;_settle_elapsed=0.
	_gait_direction=Vector2.DOWN;_crouch=0.;_sprint_requested=false;_run_blend=0.;_locomotion_mode="idle"
	_radio_pose=0.;_throw_pose=0.;_brush_pose=-1.
	_crawl=false;_crawl_blend=0.;_crawl_phase=0.;_crawl_shadow_offset=Vector2.ZERO
	_crawl_support_mode="both";_single_crawl_blend=0.;_body_crawl_blend=0.;_crawl_support_phase=0.;_crawl_support_planted=false
	_attack_elapsed=0.;_attack_blend=0.;_attack_stage="";_previous_attack_stage="";_attack_charge=0.;_attack_was_active=false
	_art_pose_active=false;_idle_posed=false;_foot_contacts.clear();_foot_swing.clear()
	for key in _bones:
		var b:=_bones[key] as Node2D
		b.visible=true;b.rotation=0.
		if _bases.has(key):b.position=Vector2(_bases[key])
		var part:=_parts.get(key) as Sprite2D
		if part:part.visible=true
		var hidden:=_hidden_parts.get(key) as Sprite2D
		if hidden:hidden.visible=false
		var socket:=_joint_sockets.get(key) as Sprite2D
		if socket:socket.visible=false
	_refresh_hit_zones()


func update_death_pose(delta:float,facing:Vector2)->void:
	if not is_configured():
		return
	visible=true
	disable_hit_zones()
	_death_progress=minf(1,_death_progress+delta*4)
	var side:=1.0 if facing.x>=0 else -1.0
	var h:=float((_parts["torso"] as Sprite2D).texture.get_height())/_art_density
	_pose_joint("torso",-side*lerpf(0,1.48,_death_progress),2,Vector2(0,h*.6*_death_progress))
