extends "res://assets/characters/rig_visual.gd"

# Every infected keeps its own authored anatomy and damage masks. The
# eight independently painted infected retain their own part geometry,
# rig anchors, gait profiles and existing damage masks.
const REFERENCE_ENEMIES:=["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]
const GAIT_PROFILES:={"runner":Vector2(.94,1.10),"devil":Vector2(.94,.82),"screamer":Vector2(.89,.84),"spitter":Vector2(.84,.72),"swamper":Vector2(.82,.58),"bomber":Vector2(.95,.85),"tank":Vector2(.82,.56)}
var _uses_enemy_reference:=false

func uses_enemy_reference_pose()->bool:
	return _uses_enemy_reference

func configure(skin:String,sprite_scale:Vector2,sprite_offset:Vector2)->bool:
	_uses_enemy_reference=skin in REFERENCE_ENEMIES
	return super.configure(skin,sprite_scale,sprite_offset)

func _set_direction(direction:int)->void:
	if not _uses_enemy_reference:
		super._set_direction(direction)
		return
	if direction==_direction:return
	var previous:Dictionary={}
	if _direction>=0:
		for key in _bones:
			var b:=_bones[key] as Bone2D
			previous[key]=[b.position-Vector2(_bases.get(key,b.position)),b.rotation]
	super._set_direction(direction)
	for key in previous:
		var b:=_bones[key] as Bone2D
		b.position=Vector2(_bases[key])+Vector2(previous[key][0])
		b.rotation=previous[key][1]

func _solve_leg(limb:String,forward:Vector2,sample:Vector3,toe:float,near:bool)->void:
	if not _uses_enemy_reference:
		super._solve_leg(limb,forward,sample,toe,near)
		return
	var gait:Vector2=GAIT_PROFILES.get(_skin,Vector2.ONE)
	sample=Vector3(sample.x*gait.x,sample.y*gait.y,sample.z)
	var thigh:="thigh_"+limb;var shin:="shin_"+limb;var foot:="foot_"+limb
	var a:=_len(shin);var b:=_len(foot)
	var hip:Vector2=_bases[thigh]
	var torso:=_bones["torso"] as Bone2D
	var rest_a:Vector2=_bases[shin];var rest_b:Vector2=_bases[foot]
	var offset_a:=rest_a.angle()-PI*.5;var offset_b:=rest_b.angle()-PI*.5
	var rest_ankle:=hip+rest_a+rest_b
	var projected:=Vector2(forward.x*.85,forward.y*.33)
	var step_x:=projected.x*sample.x
	if absf(forward.x)<.45:
		step_x=clampf(step_x,-absf(rest_ankle.x)*.60,absf(rest_ankle.x)*.60)
	var ground:=Vector2(_bases["torso"])+Vector2(rest_ankle.x+step_x,rest_ankle.y+projected.y*sample.x-sample.y)
	var goal:=torso.transform.affine_inverse()*ground-hip
	var bend:=-1. if forward.x>=0 else 1.
	if absf(forward.x)<.35:bend=-1. if limb=="left" else 1.
	var sol:=GAIT.solve(goal,a,b,bend)
	var a_rot:=wrapf(sol.x-offset_a,-PI,PI);var b_rot:=wrapf(sol.y+offset_a-offset_b,-PI,PI)
	if _strength<.10 and _crawl_blend<.01:
		a_rot*=smoothstep(0.,.10,_strength);b_rot*=smoothstep(0.,.10,_strength)
	var depth_mix:=1.-smoothstep(.10,.60,absf(forward.x))
	var side:=-1. if limb=="left" else 1.
	var dy:=clampf(sample.x*forward.y*.59-sample.y*.90,-14.,9.)
	a_rot=lerp_angle(a_rot,side*.022*_strength,depth_mix)
	b_rot=lerp_angle(b_rot,-side*.013*_strength,depth_mix)
	var z:=-2 if near else -5
	if depth_mix>.55:z=-2 if dy>=0. else -5
	_pose_joint(thigh,a_rot,z+2,Vector2(0,dy*.35*depth_mix))
	_pose_joint(shin,b_rot,z+1,Vector2(0,dy*.325*depth_mix))
	_pose_joint(foot,-torso.rotation-a_rot-b_rot+toe*(1.-depth_mix*.82),z,Vector2(0,dy*.325*depth_mix))
	_foot_contacts[limb]=(_bones[foot] as Bone2D).global_position
	_foot_swing[limb]=sample.z>.5

# Direct rear-facing infected: the camera sees BOTH shoulders. The generic
# profile near/far rule hides the right arm behind the entire torso when
# looking straight north. Keep rigid, mirrored elbow lanes and draw all
# three complete right/left arm pieces, without touching diagonal, combat,
# crawl or the already accepted Devil's rear target geometry.
func _solve_arm(limb:String,target:Vector2,bend:float,near:bool,wrist:float=0)->void:
	if _uses_enemy_reference and _direction==6 and _crawl_blend<.1 and _attack_blend<.05:
		var side:float=-1. if limb=="left" else 1.
		if _skin!="devil":
			var shoulder:Vector2=_bases["upper_arm_"+limb]
			var span:=_len("forearm_"+limb)+_len("hand_"+limb)
			# The wrist remains on the same lateral plane as its shoulder,
			# while the planted step still controls its vertical motion.
			target.x=side*maxf(side*target.x,absf(shoulder.x)+span*.025)
		# The approved Devil keeps its original inward elbow silhouette.
		# Other rear anatomies bend outward into their own lanes; otherwise
		# the Spitter's long elbows visibly cross over the back of the torso.
		var rear_bend:=side if _skin=="devil" else -side
		super._solve_arm(limb,target,rear_bend,true,wrist)
		return
	super._solve_arm(limb,target,bend,near,wrist)

func update_pose(direction:int,facing:Vector2,velocity:Vector2,attacking:bool,armed:bool,delta:float,tint:Color)->void:
	super.update_pose(direction,facing,velocity,attacking,armed,delta,tint)
	# The last step settles into the same rear silhouette; never allow the
	# first idle frame to hide a whole arm after the walking cycle ends.
	if _uses_enemy_reference and direction==6 and _crawl_blend<.01 and _attack_blend<.01 and not _art_pose_active:
		for limb in ["left","right"]:
			for part in ["upper_arm_","forearm_","hand_"]:
				var art:=get_part(part+limb)
				if art:art.z_index=4
