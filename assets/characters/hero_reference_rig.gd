extends "res://assets/characters/rig_visual.gd"

# Shared presentation solver on the native 15-part heroes. Older artwork
# retains its own anatomical layout and rendering dimensions.
const REFERENCE_SKINS:=["boxhead","boykisser","gordon","mando","bambo","bond","leon","rambo","swat","gijoe","kratos","robocop"]
const HERO_LAYOUT_PATH:="res://assets/characters/skeletons/hero_shared_layout.json"
static var _hero_layout:Dictionary={}
var _uses_shared_layout:=false
var _insertion_slide:=-1.0
var _insertion_contact:=-1.0
var _insertion_keyed:=false
var _pose_dt:=.033
var _pose_initialized:=false
var _allow_held_visual:=true
var _hold_side:=1.0
var _held_axis:=Vector2.RIGHT
var _held_center_world:=Vector2.ZERO
var _held_sprite_center:=Vector2.ZERO
var _held_sprite_angle:=0.0
var _held_visible:=false
var _held_near:="left"
var _held_facing:=Vector2.DOWN
var _held_length:=30.0
var _held_grip_error:=0.0
var _held_dual:=false
var _held_secondary_center:=Vector2.ZERO
var _held_solving:=false
var _pose_focus:=0.0
var _focus_requested:=false
var _held_visual_pulse:=0.0
# Image-space contact markers on the existing illustration; these are
# visual rig attachments only and do not describe the depicted object.
var _held_art_aspect:=.45
var _held_near_uv:=Vector2(.29,.5)
var _held_far_uv:=Vector2(.65,.5)

func reset_life_pose()->void:
	clear_oyster_gag()
	super.reset_life_pose()
	_pose_initialized=false;_held_visible=false;_held_grip_error=0.
	_focus_requested=false;_pose_focus=0.;_held_visual_pulse=0.


func uses_reference_pose()->bool:
	return _uses_shared_layout

func uses_held_pose()->bool:
	return is_configured()

func set_held_presentation(focused:bool,pulse:float)->void:
	_focus_requested=focused
	_held_visual_pulse=clampf(pulse,0.,1.)

func set_reference_item_mode(allow_held_visual:bool)->void:
	_allow_held_visual=allow_held_visual

func configure(skin:String,sprite_scale:Vector2,sprite_offset:Vector2)->bool:
	_uses_shared_layout=skin in REFERENCE_SKINS
	_pose_initialized=false
	_held_visible=false
	if _uses_shared_layout:
		if _hero_layout.is_empty():
			var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(HERO_LAYOUT_PATH))
			if parsed is Dictionary:_hero_layout=parsed
		if _hero_layout.is_empty():return false
		sprite_scale=_vec(_hero_layout["render_scale"])
		sprite_offset=_vec(_hero_layout["render_offset"])
	return super.configure(skin,sprite_scale,sprite_offset)

# Art can change octant, but the live joint pose must not reset with the art.
func _set_direction(direction:int)->void:
	if not _uses_shared_layout:
		super._set_direction(direction)
		return
	if direction==_direction:return
	var previous:Dictionary={}
	if _direction>=0:
		for key in _bones:
			var b:=_bones[key] as Node2D
			previous[key]=[b.position,b.rotation]
	super._set_direction(direction)
	for key in previous:
		var b:=_bones[key] as Node2D
		b.position=previous[key][0]
		b.rotation=previous[key][1]

func _pose_joint(p:String,angle:float,z:int,shift:Vector2=Vector2.ZERO)->void:
	if _insertion_keyed or _held_solving or not _bases.has(p):
		super._pose_joint(p,angle,z,shift)
		return
	var b:=_bones[p] as Node2D
	var blend:=1.0-exp(-24.0*_pose_dt) if _pose_initialized else 1.0
	var smooth_pos:=b.position.lerp(Vector2(_bases[p])+shift,blend)
	var smooth_rot:=lerp_angle(b.rotation,angle,blend)
	super._pose_joint(p,smooth_rot,z,smooth_pos-Vector2(_bases[p]))

func held_visual_base_length()->float:
	if _weapon_mode in ["grenade","m26","m18_smoke","m34_wp"]:return 7.
	if _weapon_mode in ["pistol","m1911","sw_model_10","flare_gun","grenade","m26","m18_smoke","m34_wp","mine","claymore","dynamite"]:return 16.
	if _weapon_mode in ["m60","m67_recoilless","rocket","railgun","m72_law","flamethrower_m2a1"]:return 35.
	if _weapon_mode in ["uzi","m3_grease_gun","tunnel_rat","xm177"]:return 23.
	return 30.
func held_visual_is_compact()->bool:
	return held_visual_base_length()<19.

func held_visual_length()->float:
	# A tall illustrated inventory prop must not cover an entire person.
	# This is only the on-screen art envelope; item data is unchanged.
	return minf(held_visual_base_length(),_held_visual_max_height()/maxf(.1,_held_art_aspect))

func _held_visual_max_height()->float:
	return 9. if _weapon_mode in ["grenade","m26","m18_smoke","m34_wp"] else 21.


func set_held_dual(enabled:bool)->void:_held_dual=enabled
func held_secondary_visual_pose()->Dictionary:
	return {"visible":_held_visible and _held_dual,"position":(get_parent() as Node2D).to_local(_held_secondary_center),"angle":_held_sprite_angle,"length":_held_length,"z":-2 if _held_facing.y<-.50 else 2,"flip_v":_held_axis.x<0.,"grip_error":0.}
func held_visual_pose()->Dictionary:
	return {"visible":_held_visible,"position":(get_parent() as Node2D).to_local(_held_sprite_center),"angle":_held_sprite_angle,"length":_held_length,"z":-1 if _held_facing.y<-.50 else 3,"flip_v":_held_axis.x<0.,"grip_error":_held_grip_error}
func _visual_wrist(limb:String,running:float)->float:
	var side:=-1. if limb=="left" else 1.
	return side*(.06+.10*running-.04*_pose_focus)

func _prepare_held_visual(forward:Vector2,torso_height:float,running:float,dt:float)->void:
	var previous_side:=_hold_side
	# Hold the same projection near vertical views; use the correct side
	# only when the eight-direction art actually turns sideways.
	if absf(forward.x)>.38:_hold_side=signf(forward.x)
	var axis:=Vector2(_hold_side,forward.y*.30+.12+running*.32-_pose_focus*.13-_crouch*.10).normalized()
	_held_axis=axis if previous_side!=_hold_side or not _pose_initialized else Vector2.from_angle(lerp_angle(_held_axis.angle(),axis.angle(),1.-exp(-18.*dt)))
	_held_facing=forward
	_held_length=held_visual_length()
	_held_near="left" if _hold_side>0. else "right"
	var torso:=_bones["torso"] as Node2D
	# Keep the pictured object against the body; sprinting lowers it and
	# focus draws it upward. The visual pulse moves both contacts together.
	var local_center:=Vector2(_hold_side*lerpf(5.,9.,_pose_focus)*(1.-running*.25),torso_height*(.47+.10*running-.10*_pose_focus-.055*_crouch))
	local_center-=Vector2(_hold_side*3.0,0.)*_held_visual_pulse
	# Constrain the rendered art centre to the overlap of the two screen-
	# space arm reach disks. This uses native bone lengths, also for the
	# two older skins that have a wider torso. No limb stretching.
	for pass_index in 4:
		for limb in ["left","right"]:
			var local_offset:=torso.to_local(torso.global_position+_held_contact_offset(limb))
			var palm_offset:=Vector2(_hands.get("hand_"+limb,Vector2(0,6)))*.60
			var reach:=_len("forearm_"+limb)+_len("hand_"+limb)-.12
			var centre:=Vector2(_bases["upper_arm_"+limb])-local_offset+palm_offset.rotated(_visual_wrist(limb,running))
			local_center=centre+(local_center-centre).limit_length(maxf(.1,reach))
	_held_center_world=torso.to_global(local_center)

func set_held_art_layout(aspect:float,near_uv:Vector2,far_uv:Vector2)->void:
	_held_art_aspect=clampf(aspect,.1,8.)
	_held_near_uv=near_uv.clamp(Vector2.ZERO,Vector2.ONE)
	_held_far_uv=far_uv.clamp(Vector2.ZERO,Vector2.ONE)

func _held_contact_offset(limb:String)->Vector2:
	var uv:=_held_near_uv if limb==_held_near else _held_far_uv
	var mirror:=-1. if _held_axis.x<0. else 1.
	return _held_axis*((uv.x-.5)*_held_length)+_held_axis.rotated(PI*.5)*((uv.y-.5)*_held_length*_held_art_aspect*mirror)

func _grip_target(limb:String,wrist:float)->Vector2:
	var torso:=_bones["torso"] as Node2D
	if _held_dual:
		var shoulder:Vector2=_bases["upper_arm_"+limb]
		var sign:float=-1. if limb=="left" else 1.
		var reach:=_len("forearm_"+limb)+_len("hand_"+limb)
		var offset:=Vector2(_hold_side*.42+sign*.17,.56+_held_facing.y*.16)*reach
		return shoulder+offset-(Vector2(_hands.get("hand_"+limb,Vector2(0,6)))*.60).rotated(wrist)
	var world_pos:=_held_center_world+_held_contact_offset(limb)
	return torso.to_local(world_pos)-(Vector2(_hands.get("hand_"+limb,Vector2(0,6)))*.60).rotated(wrist)

func _palm_world(limb:String)->Vector2:
	var b:=_bones["hand_"+limb] as Node2D
	return b.to_global(Vector2(_hands.get("hand_"+limb,Vector2(0,6)))*.60)
func _finish_held_visual()->void:
	var primary:=_palm_world(_held_near)
	var other:="right" if _held_near=="left" else "left"
	var secondary:=_palm_world(other)
	if _held_dual:
		var grip:=_held_contact_offset(_held_near)
		_held_sprite_center=primary-grip;_held_secondary_center=secondary-grip
		_held_sprite_angle=_held_axis.angle();_held_grip_error=0.
		return
	var mirror:=-1. if _held_axis.x<0. else 1.
	var local_diff:=(_held_far_uv-_held_near_uv)*Vector2(1.,_held_art_aspect*mirror)
	var actual_diff:=secondary-primary
	if local_diff.length_squared()>.002 and actual_diff.length_squared()>.04:
		var candidate_angle:=actual_diff.angle()-local_diff.angle()
		# Fit the visual only if hands are on their expected sides. Avoid
		# flipping the prop through the chest during a direction change.
		if absf(wrapf(candidate_angle-_held_axis.angle(),-PI,PI))<.45:
			_held_axis=Vector2.from_angle(candidate_angle)
			var nominal:=held_visual_length()
			_held_length=clampf(actual_diff.length()/local_diff.length(),nominal*.86,minf(nominal*1.12,_held_visual_max_height()/maxf(.1,_held_art_aspect)))
	_held_sprite_center=primary-_held_contact_offset(_held_near)
	_held_sprite_angle=_held_axis.angle()
	_held_grip_error=secondary.distance_to(_held_sprite_center+_held_contact_offset(other))

func _solve_reference_leg(limb:String,forward:Vector2,sample:Vector3,toe:float,near:bool,depth_mix:float=0.)->void:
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
	var narrow:=rest_ankle.x
	var projected:=Vector2(forward.x*.85,forward.y*.33)
	var step_x:=projected.x*sample.x
	# Keep projected ankle lanes distinct even when movement and facing
	# disagree. In the old solver diagonal/side strides could put both
	# boots behind the same near shin and make an entire boot disappear.
	# Outward travel is unchanged; limit inward crossing and offset the
	# near/far depth so the boots retain their own projected lanes.
	var lane_sign:=signf(rest_ankle.x-center)
	var foot_width:=float((_parts[foot] as Sprite2D).texture.get_width())/_art_density
	var lane_min:=minf(absf(rest_ankle.x-center)+2.5*maxf(_strength,_crouch),maxf(5.,foot_width*.42))
	if absf(forward.x)<.45:
		step_x=clampf(step_x,-absf(rest_ankle.x-center)*.63,absf(rest_ankle.x-center)*.63)
	if lane_sign!=0 and (narrow+step_x-center)*lane_sign<lane_min:step_x=center+lane_sign*lane_min-narrow
	var depth_separation:=0. if _direction in [2,6] else (2.6 if near else -2.6)*_strength
	var ground:=Vector2(_bases["torso"])+Vector2(narrow+step_x,rest_ankle.y+projected.y*sample.x-sample.y+depth_separation)
	var goal:=torso.transform.affine_inverse()*ground-hip
	var side_sign:=1.0 if forward.x>=0 else -1.0
	# Frontal steps bend in depth, not outwards. For the near leg use the
	# same forward bending direction as the hip and keep soles horizontal.
	var bend:=-side_sign
	if absf(forward.x)<.35:bend=-1.0 if limb=="left" else 1.0
	var sol:=GAIT.solve(goal,a,b,bend)
	var a_rot:=wrapf(sol.x-offset_a,-PI,PI)
	var b_rot:=wrapf(sol.y+offset_a-offset_b,-PI,PI)
	# Smoothly resolve the last fraction of a step into the exact rest pose.
	if _strength<.10 and _crouch<.01 and _crawl_blend<.01:
		a_rot*=smoothstep(0.0,.10,_strength)
		b_rot*=smoothstep(0.0,.10,_strength)
	# At pure north/south, the knees flex in depth, not side-to-side.
	# Keep the shin and thigh artwork rigid, slightly overlap the joints
	# in their projected depth axis, and keep both feet in their own lane.
	var leg_side:=-1.0 if limb=="left" else 1.0
	var depth_y:=clampf(sample.x*forward.y*lerpf(.62,.85,_run_blend)-sample.y*.90,-lerpf(14.,21.,_run_blend),lerpf(9.,14.,_run_blend))
	var straight_thigh:=leg_side*.020*_strength+forward.x*.035*sample.x/maxf(a+b,1.0)
	var straight_shin:=-straight_thigh*.72
	a_rot=lerp_angle(a_rot,straight_thigh,depth_mix)
	b_rot=lerp_angle(b_rot,straight_shin,depth_mix)
	var z:=-2 if near else -5
	if depth_mix>.55:
		z=-2 if depth_y>=0.0 else -5
	# The gait target is already temporally blended, and is solved against
	# the actual smoothed torso. Interpolating each IK joint a second time
	# breaks that endpoint constraint when the bend changes side or the
	# actor crouches across an octant; the ankle can swing into the torso.
	# Apply this coherent chain together instead of blending angles alone.
	super._pose_joint(thigh,a_rot,z+2,Vector2(0,depth_y*.35*depth_mix))
	super._pose_joint(shin,b_rot,z+1,Vector2(0,depth_y*.325*depth_mix))
	super._pose_joint(foot,-torso.rotation-a_rot-b_rot+toe*(1.0-.82*depth_mix),z,Vector2(0,depth_y*.325*depth_mix))
	_foot_contacts[limb]=(_bones[foot] as Node2D).global_position
	_foot_swing[limb]=sample.z>.5

func _solve_reference_arm(limb:String,target:Vector2,bend:float,near:bool,wrist:float=0,depth_mix:float=0.,depth_y:float=0.,hold:bool=false)->void:
	var upper:="upper_arm_"+limb
	var fore:="forearm_"+limb
	var hand:="hand_"+limb
	var a:=_len(fore)
	var b:=_len(hand)
	var shoulder:Vector2=_bases[upper]
	var sol:=GAIT.solve(target-shoulder,a,b,bend)
	var z:=4 if near or depth_mix>.55 else -1
	var a_offset:=Vector2(_bases[fore]).angle()-PI*.5
	var b_offset:=Vector2(_bases[hand]).angle()-PI*.5
	var a_rot:=sol.x-a_offset
	var b_rot:=sol.y+a_offset-b_offset
	var arm_side:=-1.0 if limb=="left" else 1.0
	a_rot=lerp_angle(a_rot,arm_side*.025*_strength,depth_mix)
	b_rot=lerp_angle(b_rot,-arm_side*.020*_strength,depth_mix)
	var hand_layer:=z-1
	var fore_layer:=z
	var upper_layer:=z+1
	if hold and _held_facing.y>=-.50:
		hand_layer=5 # above the handled art, below the head
		fore_layer=4 if near else 3
		upper_layer=3 if near else 1
	elif hold:
		# Looking at the actor's back: the hands and held prop are on the
		# opposite face of the body. Never draw the fist through its back.
		upper_layer=3 if near else 1
		fore_layer=1
		hand_layer=0
	_held_solving=hold
	_pose_joint(upper,a_rot,upper_layer,Vector2(0,depth_y*.28*depth_mix))
	_pose_joint(fore,b_rot,fore_layer,Vector2(0,depth_y*.42*depth_mix))
	_pose_joint(hand,-a_rot-b_rot+wrist,hand_layer,Vector2(0,depth_y*.30*depth_mix))
	_held_solving=false
func update_pose(direction:int,facing:Vector2,velocity:Vector2,attacking:bool,armed:bool,delta:float,tint:Color)->void:
	_update_normal_pose(direction,facing,velocity,attacking,armed,delta,tint)
	# Overlay the landing compression before held-art positioning. Do not
	# steal controls: a rider who is already moving/acting gets the live pose.
	if _insertion_contact>=0. and _insertion_contact<.46 and velocity.length_squared()<25. and not attacking and not _crawl and is_configured():
		_apply_ground_contact(facing)

func _update_normal_pose(direction:int,facing:Vector2,velocity:Vector2,attacking:bool,armed:bool,delta:float,tint:Color)->void:
	if not is_configured():
		return
	visible=true
	modulate=tint
	_set_direction(direction)
	var dt:=minf(delta,.05)
	_pose_dt=dt
	_pose_focus=move_toward(_pose_focus,1. if _focus_requested else 0.,dt*6.0)
	_pose_initialized=true
	var speed:=velocity.length()
	_crawl_blend=move_toward(_crawl_blend,1.0 if _crawl else 0.0,dt*4.4)
	if _crawl and speed>3:
		_crawl_phase=fposmod(_crawl_phase+dt*clampf(speed*.072,.65,2.1),1.0)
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
	var cast_charge:=_attack_charge*_attack_blend if _attack_stage in ["windup","scream"] else 0.0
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
	var body_w:=float(_hero_layout.get("body_width",80) if _uses_shared_layout else _skin_data.get("body_width",80))
	var torso_h:=float((_parts["torso"] as Sprite2D).texture.get_height())/_art_density
	# Only the explicit sprint input causes the human run cycle. Enemy
	# fast pursuit uses the equivalent cycle based on its real velocity.
	var wants_run:bool=(_sprint_requested if _skin not in DAMAGEABLE else (_skin=="runner" or _motion_speed>105)) and moving and _crouch<.15
	_run_blend=move_toward(_run_blend,1.0 if wants_run else 0.0,dt*5.0)
	var running:=_run_blend
	_locomotion_mode="crouch" if _crouch>.5 else "run" if running>.5 else "walk" if moving else "stop" if _settling else "idle"
	var duty:=lerpf(lerpf(.64,.42,running),.73,_crouch)
	var max_stride:=span*lerpf(lerpf(.40,.60,running),.20,_crouch)
	var stride_world:=maxf(max_stride*_sprite_scale.x,1)
	var natural_rate:=lerpf(1.25,2.60,clampf(_motion_speed/128.0,0.0,1.0))
	if _skin=="tank":natural_rate*=.78
	elif _skin=="runner":natural_rate*=1.14
	var rate:=lerpf(lerpf(natural_rate,2.72,running),1.52,_crouch)
	var amp:=minf(max_stride,_motion_speed*duty/maxf(2*rate*_sprite_scale.x,.01)*lerpf(1.,1.30,running))*_strength
	if moving:
		_phase=fposmod(_phase+dt*rate,1)
	var beat:=sin(_phase*TAU)
	var side:=1.0 if forward.x>=-.01 else -1.0
	var near:="left" if side>0 else "right"
	var far:="right" if near=="left" else "left"
	var support:=Vector2(beat*body_w*.018*_strength,span*lerpf(.015,.039,running)*_strength-absf(beat)*span*lerpf(.010,.019,running)*_strength)
	support.x+=_gait_direction.x*torso_h*.10*running
	support.y-=span*.065*running*pow(absf(beat),1.2)
	support.y+=torso_h*.30*_crouch
	_art_pose_active=moving or _settling or armed or _attack_blend>.01 or _crawl_blend>.01 or _crouch>.01 or _radio_pose>.01 or _throw_pose>.01
	var pull:=sin(_crawl_phase*TAU)
	var torso_angle:=beat*.008*_strength+_crouch*side*.08+_gait_direction.x*.25*running
	if not armed:
		torso_angle+=side*.18*cast_charge-side*.19*cast_release
		support+=Vector2(forward.x*torso_h*.12*cast_release,-torso_h*.045*cast_charge)
	var crawl_angle:=side*(.83 if _skin in ["tank","swamper","devil"] else 1.02)+pull*.035
	var ground_y:=float(_skin_data.get("ground",[0,0])[1])
	var root_base:Vector2=_bases["torso"]
	var mean_arm:=(_len("forearm_left")+_len("hand_left")+_len("forearm_right")+_len("hand_right"))*.5
	var crawl_shift:=Vector2(side*torso_h*(.04+.04*pull),ground_y-root_base.y-mean_arm*.76)
	_pose_joint("torso",lerpf(torso_angle,crawl_angle,_crawl_blend),2,support.lerp(crawl_shift,_crawl_blend))
	_pose_joint("pelvis",0,1)
	_pose_joint("head",-beat*.012*_strength+-crawl_angle*.86*_crawl_blend-side*.20*cast_charge+side*.08*cast_release-_gait_direction.x*.09*running,6)
	var gait_forward:=_gait_direction if moving or _strength>.01 else forward
	_held_visible=_allow_held_visual and armed and not _weapon_mode.is_empty() and _radio_pose<.04 and _throw_pose<.01 and _crawl_blend<.01
	if _held_visible:_prepare_held_visual(forward,torso_h,running,dt)
	var depth_mix:=smoothstep(.88,.985,absf(forward.y)) if direction in [2,6] and _crawl_blend<.01 and _crouch<.15 else 0.0
	if not moving and not _settling and _crawl_blend<.01 and not armed and _attack_blend<.01 and _radio_pose<.01 and _crouch<.01 and _throw_pose<.01:
		for l in ["left","right"]:
			var leg_z:=-2 if l==near else -5
			var arm_z:=4 if l==near or depth_mix>.55 else -1
			_pose_joint("foot_"+l,0.0,leg_z)
			_pose_joint("shin_"+l,0.0,leg_z+1)
			_pose_joint("thigh_"+l,0.0,leg_z+2)
			_pose_joint("upper_arm_"+l,0.0,arm_z+1)
			_pose_joint("forearm_"+l,0.0,arm_z)
			_pose_joint("hand_"+l,0.0,arm_z-1)
		return
	var samples:Dictionary={}
	for l in ["left","right"]:
		var ph:=fposmod(_phase+(.5 if l=="right" else 0),1)
		var lift_height:=span*lerpf(lerpf(.095,.26,running),.06,_crouch)*_strength
		var sample:=GAIT.sample(ph,amp,lerpf(lift_height,span*lerpf(.12,.29,running)*_strength,depth_mix),duty)
		samples[l]=sample
		var toe:=0.0
		if ph>duty*.82 and ph<duty:
			toe=-side*sin((ph-duty*.82)/(duty*.18)*PI)*.18*_strength
		_solve_reference_leg(l,gait_forward,sample,toe,l==near,depth_mix)
		if _crawl_blend>.01:
			var drag:=sin(_crawl_phase*TAU+(PI if l=="right" else 0.0))
			var th:=_bones["thigh_"+l] as Node2D
			var sh:=_bones["shin_"+l] as Node2D
			var ft:=_bones["foot_"+l] as Node2D
			var leg_depth:=-2 if l==near else -5
			_pose_joint("thigh_"+l,lerpf(th.rotation,-side*(.14+drag*.13),_crawl_blend),leg_depth+2)
			_pose_joint("shin_"+l,lerpf(sh.rotation,side*(.17+.28*maxf(0,drag)),_crawl_blend),leg_depth+1)
			_pose_joint("foot_"+l,lerpf(ft.rotation,-.10*side,_crawl_blend),leg_depth)
	for l in [near,far]:
		var shoulder:Vector2=_bases["upper_arm_"+l]
		var arm_len:=_len("forearm_"+l)+_len("hand_"+l)
		var sign:=-1.0 if l=="left" else 1.0
		var stride:Vector3=samples[l]
		var swing:=-stride.x/maxf(max_stride,.01)
		var arm_swing:=gait_forward.x*swing*lerpf(lerpf(.29,.50,running),.20,_crouch)
		var rest_arm:=Vector2(_bases["forearm_"+l])+Vector2(_bases["hand_"+l])
		var target:=shoulder+rest_arm.rotated(-arm_swing)*lerpf(.998,.80,running)+Vector2(sign*body_w*.010,0)
		target.y-=absf(gait_forward.y)*maxf(0.0,swing)*arm_len*.105
		if _skin in DAMAGEABLE and _attack_blend<.05:
			target=target.lerp(shoulder+Vector2(forward.x*.28,.83+forward.y*.09)*arm_len,.28)
		var bend:=side
		var wrist:=0.0
		if _held_visible:
			wrist=_visual_wrist(l,running)
			target=_grip_target(l,wrist)
			# Outward/downward elbow offsets depend on the arm's
			# anatomical screen-side, not which prop end is nearer.
			bend=1.0 if l=="left" else -1.0
		elif _crawl_blend>.01:
			# Arms alternately extend to plant, then pull the body over their hands.
			var p:=fposmod(_crawl_phase+(.5 if l=="right" else 0.0),1.0)
			var pull_x:=lerpf(.88,.16,smoothstep(.0,.6,p)) if p<.6 else lerpf(.16,.88,smoothstep(.6,1.0,p))
			var lift:=sin(clampf((p-.6)/.4,0,1)*PI)*.22
			var torso_bone:=_bones["torso"] as Node2D
			var shoulder_world:=torso_bone.transform*shoulder
			var ground_target:=Vector2(shoulder_world.x+forward.x*arm_len*(pull_x*.85+.12),ground_y-arm_len*(.10+lift))
			var crawl_target:=torso_bone.transform.affine_inverse()*ground_target
			if active_attack and l==near:crawl_target+=Vector2(forward.x,0).rotated(-torso_bone.rotation)*arm_len*.20*melee_release
			target=target.lerp(crawl_target,_crawl_blend)
			bend=-side
		elif _brush_pose>=0. and _skin not in DAMAGEABLE:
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
		elif armed and l==far and (running<.5 or attacking) and _weapon_mode not in ["pistol","m1911","sw_model_10","flare_gun","grenade","m26","m18_smoke","m34_wp","mine","claymore","dynamite","barrel","fake_wall",""]:
			var main_hand:=_bones["hand_"+near] as Node2D
			var torso:=_bones["torso"] as Node2D
			target=torso.to_local(main_hand.global_position+forward*body_w*_sprite_scale.x*.35)
			bend=-side
		elif _attack_blend>.01 and not armed:
			var reach:=.88 if _skin in ["tank","devil","runner"] else .68
			var strike_strength:=melee_release*(1.0 if l==near else .72)
			var strike:=shoulder+Vector2(forward.x*reach,.28+forward.y*.23)*arm_len
			var draw_back:=shoulder+Vector2(-forward.x*.30,-.18 if _skin in ["devil","screamer","spitter"] else .33)*arm_len
			if _attack_stage=="scream":
				draw_back=shoulder+Vector2(sign*.66,-.28)*arm_len
				wrist=sign*.23*cast_charge
			target=target.lerp(draw_back,cast_charge).lerp(strike,strike_strength)
			if _skin=="tank":wrist=side*.22*strike_strength
		var arm_depth_mix:=depth_mix if not armed and _radio_pose<.01 and _throw_pose<.01 and _attack_blend<.01 else 0.
		var depth_displacement:=clampf(swing*gait_forward.y*8.2,-8.,8.)
		_solve_reference_arm(l,target,bend,l==near,wrist,arm_depth_mix,depth_displacement,_held_visible)
	if _held_visible:_finish_held_visual()
	if _crawl_blend>.01:
		_align_crawl_to_ground()
	else:_crawl_shadow_offset=Vector2.ZERO



func set_insertion_pose(slide:float,contact_seconds:float)->void:
	_insertion_slide=slide
	_insertion_contact=contact_seconds

# An identifiable three-beat profile at gameplay size: hanging from a high
# glove; asymmetric folded legs; leading boot reaching before arrival.
func apply_airlift_pose(facing:Vector2)->void:
	if not is_configured():return
	var side:=1.0 if facing.x>=0. else -1.0
	var near:="left" if side>0. else "right"
	var keyed:=_insertion_slide>=0.0
	var t:=clampf(_insertion_slide,0.,1.)
	var extend:=smoothstep(.65,.97,t)
	var take:=smoothstep(.05,.46,t)*(1.-smoothstep(.58,.93,t))
	_insertion_keyed=keyed
	var torso_rot:=side*(-.27-.055*take)*(1.-extend) if keyed else 0.
	if keyed:
		_pose_joint("torso",torso_rot,2)
		_pose_joint("head",-torso_rot*.74+side*.035*take,6)
	var far:="right" if near=="left" else "left"
	for limb in [near,far]:
		var sign:=-1.0 if limb=="left" else 1.0
		var front:bool=limb==near
		var depth:=2 if front else -1
		var thigh:=sign*.08
		var shin:=sign*.10
		var heel:=-sign*.10
		if keyed:
			# One raised knee and one trailing heel; intentionally too
			# asymmetric to be mistaken for an idle/standing silhouette.
			thigh=-side*lerpf(1.11+.18*take if front else .47-.24*take,.10 if front else .34,extend)
			shin=side*lerpf(2.05+.14*take if front else 1.47+.13*take,.32 if front else .78,extend)
			heel=-torso_rot-thigh-shin+side*(.14 if front else .30)*(1.-extend)
		_pose_joint("thigh_"+limb,thigh,depth-2)
		_pose_joint("shin_"+limb,shin,depth-3)
		_pose_joint("foot_"+limb,heel,depth-4)
		if _uses_shared_layout or keyed:
			var shoulder:Vector2=_bases["upper_arm_"+limb]
			var reach:=_len("forearm_"+limb)+_len("hand_"+limb)
			var target:=shoulder+Vector2(-sign*.20,-.73)*reach
			if keyed:
				# Place the second glove below the first on the same visible
				# strand, across the front of the jacket (not behind it).
				if front:
					target=shoulder+Vector2(-side*(.07-.02*extend),-.77+.12*extend)*reach
				else:
					var root_bone:=_bones["torso"] as Node2D
					var high:=root_bone.to_local(_palm_world(near))
					var separation:=Vector2(side*.34,.57+.07*take)*reach
					var palm_offset:=Vector2(_hands.get("hand_"+str(limb),Vector2(0,6)))*.60
					target=high+separation.rotated(-root_bone.rotation)-palm_offset.rotated(-sign*.12)
			_solve_reference_arm(limb,target,sign,front,-sign*.12,0.,0.,false)
			if keyed:
				# The picture is painted actor -> foreground strand -> both
				# sleeves -> actual illustrated palms. Never put a hand
				# through the cabin to achieve the foreground glove effect.
				for piece in ["upper_arm_","forearm_","hand_"]:
					var name_key:String=piece+limb
					var bone:=_bones[name_key] as Node2D
					var layer:int={"upper_arm_":8,"forearm_":9,"hand_":11}[piece]
					_pose_joint(name_key,bone.rotation,layer+(1 if front else 0))
		else:
			_pose_joint("upper_arm_"+limb,-sign*1.85,depth+2)
			_pose_joint("forearm_"+limb,sign*.65,depth+3)
			_pose_joint("hand_"+limb,sign*.25,depth+4)
	_insertion_keyed=false

# Emergency exit: crouched push-off, tucked flight, leading boot and
# low landing. Every segment is a native joint with unchanged dimensions.
func apply_jeep_eject_pose(facing:Vector2,progress:float)->void:
	if not is_configured():return
	var t:=clampf(progress,0.,1.)
	var side:=1. if facing.x>=-.01 else -1.
	var near:="left" if side>0. else "right"
	var flight:=smoothstep(0.,.25,t)*(1.-smoothstep(.61,.86,t))
	var recovery:=smoothstep(.65,.84,t)*(1.-smoothstep(.85,1.,t))
	var push:=1.-smoothstep(0.,.23,t)
	var torso_rot:=side*(-.22*push-.48*flight-.19*recovery)
	_pose_joint("torso",torso_rot,2,Vector2(0,_torso_h*.12*(push+recovery)))
	_pose_joint("head",-torso_rot*.66,6)
	_pose_joint("pelvis",0.,1)
	for limb in ["left","right"]:
		var front:bool=limb==near
		var sign:float=-1. if limb=="left" else 1.
		var leg_z:=3 if front else -1
		var thigh:float=-side*((.85 if front else .32)*flight+.48*push+.42*recovery)
		var shin:float=side*((1.30 if front else 1.65)*flight+.92*push+.86*recovery)
		_pose_joint("thigh_"+limb,thigh,leg_z)
		_pose_joint("shin_"+limb,shin,leg_z+1)
		_pose_joint("foot_"+limb,-torso_rot-thigh-shin,leg_z+2)
		var shoulder:Vector2=_bases["upper_arm_"+limb]
		var reach:=_len("forearm_"+limb)+_len("hand_"+limb)
		var goal:=shoulder+Vector2(facing.x*(.52 if front else -.31)*flight+sign*.22, .83-.75*flight-.36*push-.27*recovery)*reach
		_solve_reference_arm(limb,goal,sign,front,-sign*.10*flight,0.,0.,false)


# A brief game-only aid gesture. Connected forearms use the same authored
# joint solver and occlusion conventions as the existing hands/cargo rigs.
func apply_field_aid_pose(facing:Vector2,progress:float)->void:
	if not is_configured() or not uses_reference_pose():return
	var t:=clampf(progress,0.,1.)
	var blend:=smoothstep(0.,.20,t)*(1.-smoothstep(.80,1.,t))
	var side:=1. if facing.x>=-.01 else -1.
	var near:="left" if side>0. else "right"
	var forward:=Vector2(facing.x*.98,.30+facing.y*.28)
	_pose_joint("torso",side*.12*absf(facing.x)*blend,2)
	_pose_joint("head",-side*.08*blend,6)
	_held_visible=false
	_held_facing=facing
	for limb in ["left","right"]:
		var front:bool=limb==near
		var sign:=-1. if limb=="left" else 1.
		var shoulder:Vector2=_bases["upper_arm_"+limb]
		var reach:=_len("forearm_"+limb)+_len("hand_"+limb)
		var pulse:=sin(t*TAU*1.6+(0. if front else 1.2))*.075*blend
		var ready:=Vector2(sign*.13,.68)
		var work:=Vector2(forward.x*(1. if front else .68),forward.y+(0. if front else .20))+Vector2(sign*.04,pulse)
		var goal:=shoulder+ready.lerp(work,blend)*reach
		_solve_reference_arm(limb,goal,sign,front,-sign*.10*blend,0.,0.,true)

func field_aid_hand_world(facing:Vector2)->Vector2:
	return _palm_world("left" if facing.x>=-.01 else "right")

func insertion_grips_world(facing:Vector2)->PackedVector2Array:
	var near:="left" if facing.x>=-.01 else "right"
	var far:="right" if near=="left" else "left"
	return PackedVector2Array([_palm_world(near),_palm_world(far)])

func _apply_ground_contact(facing:Vector2)->void:
	var u:=clampf(_insertion_contact/.46,0.,1.)
	var weight:=smoothstep(0.,.26,u)*(1.-smoothstep(.31,1.,u))
	if weight<=.001:return
	var side:=1. if facing.x>=0. else -1.
	var near:="left" if side>0. else "right"
	var leg_len:=_len("shin_left")+_len("foot_left")
	var torso:Node2D=_bones["torso"]
	_insertion_keyed=true
	_pose_joint("torso",side*.16*weight,2,Vector2(side*.055,.43)*weight*leg_len)
	_pose_joint("head",-side*.12*weight,6)
	for limb in ["left","right"]:
		var th:="thigh_"+str(limb)
		var sh:="shin_"+str(limb)
		var ft:="foot_"+str(limb)
		var hip:Vector2=_bases[th]
		var shin:Vector2=_bases[sh]
		var toe:Vector2=_bases[ft]
		# The body sinks relative to *grounded soles*, never by moving
		# the player transform. Keep the two original bone lengths.
		var rest:Vector2=Vector2(_bases["torso"])+hip+shin+toe
		var goal:=torso.transform.affine_inverse()*rest-hip
		var sol:=GAIT.solve(goal,shin.length(),toe.length(),-side)
		var a:=sol.x-(shin.angle()-PI*.5)
		var b:=sol.y+shin.angle()-toe.angle()
		var z:=-2 if limb==near else -5
		_pose_joint(th,a,z+2)
		_pose_joint(sh,b,z+1)
		_pose_joint(ft,-torso.rotation-a-b,z)
	if _held_visible:_finish_held_visual()
	_insertion_keyed=false

# Bar-only, nonlethal performance. The same skin and connected bones are
# used; no visibility loss, fake corpse, dismemberment or death-state edits.
func apply_oyster_collapse(age:float,facing:Vector2)->void:
	if not is_configured():return
	var side:=1. if facing.x>=0. else -1.
	var near:="left" if side>0. else "right"
	var buckle:=smoothstep(.72,1.18,age)
	var fall:=smoothstep(1.05,1.85,age)
	var recovery:=smoothstep(3.35,4.65,age)
	var on_floor:=fall*(1.-recovery)
	var knees:=buckle*(1.-recovery)
	var stagger:=sin(age*8.)*.13*(1.-buckle)
	var root_base:Vector2=_bases["torso"]
	var ground_y:=float(_skin_data.get("ground",[0,0])[1])
	var stand_height:=maxf(12.,ground_y-root_base.y)
	_insertion_keyed=true;_art_pose_active=true;_held_visible=false
	var tilt:=side*(stagger+on_floor*1.40+knees*(1.-fall)*.24)
	var drop:=stand_height*(on_floor*.76+knees*(1.-fall)*.28)
	_pose_joint("torso",tilt,2,Vector2(-side*stand_height*.19*on_floor,drop))
	_pose_joint("pelvis",side*.11*on_floor,1)
	_pose_joint("head",-stagger*.65-side*.17*on_floor,6)
	for limb in ["left","right"]:
		var front:bool=limb==near
		var depth:=0 if front else -3
		var leg:=side*(.56 if front else -.13)*knees
		var shin:=-side*(.84 if front else .47)*knees
		_pose_joint("thigh_"+limb,leg,depth)
		_pose_joint("shin_"+limb,shin,depth-1)
		_pose_joint("foot_"+limb,-side*.21*knees,depth-2)
		# Separate arm poses: one reaches for support, the far one curls in.
		var arm:=side*(-.54 if front else .37)*knees+(stagger*.8 if front else -stagger*.65)
		var elbow:=side*(-.52 if front else 1.03)*on_floor
		var layer:=7 if front else -1
		_pose_joint("upper_arm_"+limb,arm,layer)
		_pose_joint("forearm_"+limb,elbow,layer+1)
		_pose_joint("hand_"+limb,-elbow*.45,layer+2)
	_insertion_keyed=false
	_locomotion_mode="idle"

# A local bar performance, applied AFTER normal/seat pose. All limbs stay
# connected and the character's gameplay root, hitboxes and stats are untouched.
var _oyster_gag_transform:=false
func clear_oyster_gag()->void:
	if not _oyster_gag_transform:return
	_oyster_gag_transform=false
	scale=Vector2.ONE;position=Vector2.ZERO;modulate=Color.WHITE

func apply_oyster_gag(kind:String,t:float,duration:float,seated:bool,facing:Vector2)->void:
	if not is_configured() or not uses_reference_pose():return
	_oyster_gag_transform=true
	var w:=smoothstep(0.,.35,t)*(1.-smoothstep(duration-1.,duration,t))
	var side:=1. if facing.x>=0. else -1.
	var pulse:=sin(t*TAU*1.5)
	var tilt:=0.;var jump:=0.;var a:=0.;var b:=0.;var e:=0.;var head_angle:=0.
	var step:=0.;var size_factor:=1.;var tint:=Color.WHITE;var alpha:=1.
	match kind:
		"lotus_tea": tilt=.15*pulse;a=-.85+.28*pulse;b=.85+.25*cos(t*9.);e=.75;step=.34*pulse;jump=3.*absf(pulse)
		"pier_rum": tilt=.19*pulse;jump=9.*pow(absf(pulse),3.);a=-.5;b=.65;e=.4
		"ginger_spark": tilt=.13*pulse;a=-1.38+.25*pulse;b=1.38+.25*pulse;e=.9;jump=5.*absf(pulse);tint=Color(1.2,.83,.65)
		"rain_bitter": tilt=.08*pulse;a=-1.7;b=1.55;e=.65;head_angle=.12*pulse
		"tin_coffee": tilt=.12*sin(t*24.);step=.55*sin(t*26.);jump=4.*absf(sin(t*19.));a=-.42+.4*pulse;b=.42+.4*pulse;e=.45;head_angle=.09*sin(t*21.)
		"lime_tonic":size_factor=.48;step=.43*sin(t*18.);a=.23*pulse;b=-a
		"salt_lager":tilt=-side*.16*sin(t*3.);a=-.55;b=.35;e=.65;head_angle=-side*.22*sin(t*3.)
		"smoked_plum":tilt=.12*pulse;a=-.95+.42*pulse;b=.35;e=.6;head_angle=.1*cos(t*8.)
		"citrus_grogg":size_factor=1.55;step=.20*sin(t*4.);a=.38*pulse;b=-a;e=.2
		"night_vermouth":alpha=1.-.94*smoothstep(.7,1.35,t)*(1.-smoothstep(1.9,2.6,t));a=-.75;b=.75;e=.55
		"rice_frost":a=-.5;b=.5;e=.72;head_angle=.06;tint=Color(.73,1.04,1.13)
		"sober_lager":head_angle=.08*sin(t*7.);a=.2;b=-.2
		"black_tide":tilt=.2*pulse;head_angle=.14*pulse;a=-.50;b=.5;e=.3
	# Root scale relative to real feet, not gameplay position; prevent a jump
	# or a new leg pose from moving a seated operative through the chair.
	scale=Vector2.ONE*lerpf(1.,size_factor,w)
	position=Vector2(0.,-jump*w if not seated else 0.)
	modulate=tint.lerp(Color.WHITE,1.-w);modulate.a=alpha
	_insertion_keyed=true
	var torso:Node2D=_bones["torso"]
	var head:Node2D=_bones["head"]
	torso.rotation+=tilt*w;head.rotation+=head_angle*w-tilt*w*.5
	# Opposite arms, with independent elbow angles; set rotation offsets after
	# the shared rig's normal posture, preserving joint lengths and layer order.
	for limb in ["left","right"]:
		var left:bool=limb=="left";var upper:Node2D=_bones["upper_arm_"+limb];var fore:Node2D=_bones["forearm_"+limb]
		upper.rotation=lerp_angle(upper.rotation,(a if left else b)*side,w)
		fore.rotation=lerp_angle(fore.rotation,(e if left else -e)*side,w)
		if not seated and absf(step)>.0001:
			var thigh:Node2D=_bones["thigh_"+limb];var shin:Node2D=_bones["shin_"+limb];var foot:Node2D=_bones["foot_"+limb]
			var s:=step*(1. if left else -1.)*w
			thigh.rotation+=s;shin.rotation-=s*.66;foot.rotation-=s*.34
	_insertion_keyed=false
