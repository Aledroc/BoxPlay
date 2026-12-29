extends "res://assets/characters/rig_visual.gd"

# Every infected keeps its own authored anatomy and damage masks. The
# eight independently painted infected retain their own part geometry,
# rig anchors, gait profiles and existing damage masks.
const REFERENCE_ENEMIES:=["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]
# Cadence/stride/lift/lean, sway/reach/width/head, crawl tempo/duty/lift/reach.
# Only presentation parameters, never CharacterBody velocity or status.
const GAIT_PROFILES:Dictionary={
	"zombie":[Vector4(.91,1.00,.78,.045),Vector4(.85,.08,.035,.055),Vector4(.92,.04,.86,.98)],
	"runner":[Vector4(1.13,.91,1.20,.135),Vector4(.30,.21,.01,.025),Vector4(1.16,-.045,1.18,1.06)],
	"devil":[Vector4(.87,1.05,.72,.075),Vector4(.28,.29,.035,.025),Vector4(.94,.06,.70,1.10)],
	"screamer":[Vector4(.97,.90,.96,.025),Vector4(1.02,.16,.13,.075),Vector4(1.02,.00,1.02,.96)],
	"spitter":[Vector4(.92,1.10,1.06,.105),Vector4(.58,.13,.09,.062),Vector4(1.04,-.015,1.13,1.03)],
	"swamper":[Vector4(.78,.89,.53,.035),Vector4(.79,.11,.17,.036),Vector4(.78,.095,.64,.90)],
	"bomber":[Vector4(.79,.79,.60,.040),Vector4(1.12,-.045,.16,.032),Vector4(.82,.09,.74,.91)],
	"tank":[Vector4(.76,1.04,.84,.065),Vector4(.76,.035,.10,.018),Vector4(.72,.12,.65,1.04)],
}
var _visual_identity:=-1
var _visual_variant:=""
var gait_variant:=0
# Stable appearance selected from the same replicated identity. Shared
# atlases and region wrappers, never a texture copy for each actor.
static var _appearance_atlases:Dictionary={}
static var _appearance_regions:Dictionary={}
var appearance_variant:=0
var _selected_appearance_atlas:Texture2D
var appearance_biome:=0
var _visual_biome:=-1
var _has_actor_appearance:=false
const BIOME_APPEARANCES:=["","jungle","rice_paddy","swamp","rocks"]
static func biome_code(name:String)->int:
	match name:
		"jungle":return 1
		"rice_paddy":return 2
		"swamp","shore":return 3
		"rocks","desert":return 4
		_:return 0

const REAR_ARM_PARTS:Array[String]=["upper_arm_left","forearm_left","hand_left","upper_arm_right","forearm_right","hand_right"]
const ANATOMY_BY_ORDER:Array[float]=[2.0,0.0,3.0,1.0,1.0,0.0,1.0,1.0,0.0,1.0,1.0,0.0,1.0,1.0,0.0]
var _uses_enemy_reference:=false
var _prev_offsets:Dictionary={}
var _prev_rotations:Dictionary={}
var _cinders:Node=null

func uses_enemy_reference_pose()->bool:
	return _uses_enemy_reference

func configure(skin:String,sprite_scale:Vector2,sprite_offset:Vector2)->bool:
	_uses_enemy_reference=skin in REFERENCE_ENEMIES
	appearance_variant=0;appearance_biome=0;_visual_biome=-1;_selected_appearance_atlas=null
	var ok:=super.configure(skin,sprite_scale,sprite_offset)
	_visual_identity=-1
	set_gait_identity(0,"normal")
	_has_actor_appearance=false
	return ok

func set_gait_identity(identity:int,variant:String="normal",biome:int=0)->void:
	if not _uses_enemy_reference:return
	_has_actor_appearance=true
	if identity==_visual_identity and variant==_visual_variant and biome==_visual_biome:return
	_visual_identity=identity;_visual_variant=variant;_visual_biome=biome;_idle_posed=false
	# Three bounded, stable motion identities per type. Network actors use
	# the shared scene registry ID; local actors use their own local ID.
	gait_variant=posmod(identity,3)
	# Only owner-approved native-redrawn assets are selected. Unapproved
	# recolors from R176 no longer enter play; the original is always available.
	var next_appearance:=int(_skin in ["runner","zombie","screamer","spitter","swamper","bomber","tank","devil"] and posmod(identity,3)!=0)
	var next_biome:=clampi(biome,0,4)
	if next_biome==0:next_biome=1+posmod(floori(float(identity)/3.),4)
	if next_appearance==0:next_biome=0
	if next_appearance!=appearance_variant or next_biome!=appearance_biome:
		appearance_variant=next_appearance;appearance_biome=next_biome
		_apply_appearance()
	var key:=_skin
	if _skin=="zombie" and variant=="runner":key="runner"
	elif _skin=="zombie" and variant=="brute":key="tank"
	var profile:Array=GAIT_PROFILES[key]
	_visual_gait=profile[0];_visual_pose=profile[1];_visual_crawl=profile[2]
	var bias:=float(gait_variant-1)
	_visual_gait.x*=1.+bias*.065
	_visual_gait.z*=1.-bias*.085
	_visual_pose.x*=1.+bias*.20
	_visual_pose.y+=bias*.035
	_visual_crawl.x*=1.+bias*.075
	_visual_crawl.z*=1.-bias*.07
	_visual_asymmetry=bias*.12

# A dead network actor may arrive before its first living pose. Resolve its
# authoritative identity once; a previously rendered actor keeps its exact
# living atlas even when its attack/animation state is discarded on death.
func update_death_pose(delta:float,facing:Vector2)->void:
	if _uses_enemy_reference and _death_progress<=0.0:
		if not _has_actor_appearance:
			var visual:=get_parent()
			var actor:=visual.get_parent() if is_instance_valid(visual) else null
			if is_instance_valid(actor):
				var variant:=str(actor.get("zombie_variant")) if "zombie_variant" in actor else "normal"
				set_gait_identity(int(actor.get_meta("gait_visual_id",actor.get_meta("net_id",actor.get_instance_id()))),variant,int(actor.get_meta("appearance_biome",0)))
		_apply_appearance()
	super.update_death_pose(delta,facing)

func _appearance_atlas()->Texture2D:
	var atlas:Texture2D=_atlas
	if appearance_variant>0:
		var path:="res://assets/characters/skeletons/variants/%s_%s.webp"%[_skin,BIOME_APPEARANCES[appearance_biome]]
		if not _appearance_atlases.has(path):
			_appearance_atlases[path]=load(path) as Texture2D if ResourceLoader.exists(path) else _atlas
		atlas=_appearance_atlases[path] as Texture2D
		if not atlas:atlas=_atlas
	return atlas

# Choose the visible atlas before assigning the sprite texture. Previously
# every turn assigned the original texture then rebound the variant.
# QA-only packing experiment. Keep source pixels and logical region;
# do not ship this runtime atlas or its extra memory before measurement.
static var _qa_pack_enabled:bool=OS.get_cmdline_user_args().has("--packed-atlas")
static var _qa_packs:Dictionary={}
static var _qa_regions:Dictionary={}
func _qa_build_pack()->Dictionary:
	if _qa_packs.has(_skin):return _qa_packs[_skin]
	var sources:Array[Texture2D]=[_atlas]
	for biome in BIOME_APPEARANCES.slice(1):
		var path:="res://assets/characters/skeletons/variants/%s_%s.webp"%[_skin,biome]
		if ResourceLoader.exists(path):
			var source:=load(path) as Texture2D
			if source and not source in sources:sources.append(source)
	var images:Array[Image]=[]
	var cell:=Vector2i.ZERO
	for source in sources:
		var img:=source.get_image()
		if not img or img.is_empty():return {}
		if img.is_compressed() and img.decompress()!=OK:return {}
		img.convert(Image.FORMAT_RGBA8)
		if img.has_mipmaps():img.clear_mipmaps()
		images.append(img)
		cell=cell.max(img.get_size()+Vector2i(4,4))
	var cols:=mini(3,sources.size())
	var rows:=ceili(float(sources.size())/float(cols))
	var dims:=cell*Vector2i(cols,rows)
	if dims.x>8192 or dims.y>8192:return {}
	var packed:=Image.create(dims.x,dims.y,false,Image.FORMAT_RGBA8)
	packed.fill(Color.TRANSPARENT)
	var offsets:Dictionary={}
	for i in sources.size():
		var img:=images[i]
		var offset:=Vector2i(i%cols,int(i/cols))*cell+Vector2i(2,2)
		offsets[sources[i].resource_path]=Vector2(offset)
		var size:=img.get_size()
		packed.blit_rect(img,Rect2i(Vector2i.ZERO,size),offset)
		# Preserve clamp-style outer source texels for linear sampling.
		for k in [1,2]:
			packed.blit_rect(img,Rect2i(0,0,1,size.y),offset-Vector2i(k,0))
			packed.blit_rect(img,Rect2i(size.x-1,0,1,size.y),offset+Vector2i(size.x-1+k,0))
			packed.blit_rect(img,Rect2i(0,0,size.x,1),offset-Vector2i(0,k))
			packed.blit_rect(img,Rect2i(0,size.y-1,size.x,1),offset+Vector2i(0,size.y-1+k))
		for y in [-2,-1,size.y,size.y+1]:
			for x in [-2,-1,size.x,size.x+1]:
				packed.set_pixelv(offset+Vector2i(x,y),img.get_pixel(clampi(x,0,size.x-1),clampi(y,0,size.y-1)))
	var tex:=ImageTexture.create_from_image(packed)
	# Footprint cache keys use resource_path + region, so give each QA
	# skin pack its own unique virtual path (no file is written).
	tex.resource_path="res://assets/characters/skeletons/qa_pack_%s.tres"%_skin
	var result:Dictionary={"atlas":tex,"offsets":offsets,"bytes":dims.x*dims.y*4}
	_qa_packs[_skin]=result
	print("QA_PACK skin=",_skin," dims=",dims," sources=",sources.size()," bytes=",result.bytes)
	return result
func _qa_packed_region(old:AtlasTexture,source:Texture2D)->AtlasTexture:
	if not source:return null
	var pack:=_qa_build_pack()
	if pack.is_empty() or not pack.offsets.has(source.resource_path):return null
	var logical:Rect2=old.get_meta("qa_logical_region",old.region)
	var key:="%s:%s:%s:%s"%[_skin,source.resource_path,str(logical),str(old.margin)]
	if not _qa_regions.has(key):
		var region:=AtlasTexture.new()
		region.atlas=pack.atlas
		region.region=Rect2(logical.position+Vector2(pack.offsets[source.resource_path]),logical.size)
		region.margin=old.margin
		region.filter_clip=old.filter_clip
		region.set_meta("qa_logical_region",logical)
		_qa_regions[key]=region
	return _qa_regions[key] as AtlasTexture

func _direction_texture(old:AtlasTexture)->AtlasTexture:
	if not old or not _uses_enemy_reference:return old
	var atlas:=_selected_appearance_atlas if is_instance_valid(_selected_appearance_atlas) else _atlas
	if _qa_pack_enabled:
		var packed:=_qa_packed_region(old,atlas)
		if packed:return packed
	if not atlas or old.atlas==atlas:return old
	var key:="%s:%d:%d:%s:%s"%[_skin,appearance_variant,appearance_biome,str(old.region),str(old.margin)]
	var tex:=_appearance_regions.get(key) as AtlasTexture
	if not tex:
		tex=AtlasTexture.new()
		tex.atlas=atlas
		tex.region=old.region
		tex.margin=old.margin
		tex.filter_clip=old.filter_clip
		_appearance_regions[key]=tex
	return tex

func _apply_appearance()->void:
	if not _uses_enemy_reference or not is_configured():return
	_selected_appearance_atlas=_appearance_atlas()
	for art:Sprite2D in _parts.values()+_hidden_parts.values():
		var old:=art.texture as AtlasTexture
		if not old:continue
		var tex:=_direction_texture(old)
		if tex!=old:art.texture=tex

func _set_direction(direction:int)->void:
	if not _uses_enemy_reference:
		super._set_direction(direction)
		return
	if direction==_direction:return
	var has_prev:=_direction>=0
	if has_prev:
		_prev_offsets.clear()
		_prev_rotations.clear()
		for key in _bones:
			var b:=_bones[key] as Node2D
			_prev_offsets[key]=b.position-_bases.get(key,b.position)
			_prev_rotations[key]=b.rotation
	super._set_direction(direction)
	if not trauma.is_empty():
		if has_prev:paint_trauma(trauma,true)
		else:paint_trauma()
	if has_prev:
		for key in _prev_offsets:
			var b:=_bones[key] as Node2D
			b.position=_bases[key]+_prev_offsets[key]
			b.rotation=_prev_rotations[key]

func _solve_leg(limb:String,forward:Vector2,sample:Vector3,toe:float,near:bool)->void:
	if not _uses_enemy_reference:
		super._solve_leg(limb,forward,sample,toe,near)
		return
	var thigh:="thigh_"+limb;var shin:="shin_"+limb;var foot:="foot_"+limb
	var a:=_len(shin);var b:=_len(foot)
	var hip:Vector2=_bases[thigh]
	var torso:=_bones["torso"] as Node2D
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
	_foot_contacts[limb]=(_bones[foot] as Node2D).global_position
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
		for part_name in REAR_ARM_PARTS:
			var art:=get_part(part_name)
			if art:art.z_index=4

# Persistent baked surface per segment; old marks are pixels, not
# a list. Only a new change stamps the local mask.
const SURFACE_CACHE:=preload("res://assets/characters/painted_surface_cache.gd")
var trauma:Dictionary={}
static func _decode_surface(code:int,burn:float=0.)->Vector4:
	return Vector4((code&255)/255.,((code>>8)&255)/255.,code>>16,burn)

static func _encode_surface(uv:Vector2,depth:int)->int:
	return roundi(uv.x*255.)|(roundi(uv.y*255.)<<8)|(depth<<16)

func paint_trauma(previous:Dictionary={},geometry_only:bool=false)->void:
	var burn:=int(trauma.get("burn",0))
	var has_jaw:=trauma.has("jaw") and _direction<5
	var full:=previous.is_empty() or int(previous.get("burn",0))!=burn
	var jaw_val:=0.0
	if has_jaw:
		jaw_val=1. if _direction<2 else (-1. if _direction>2 else .01)
	for i in ORDER.size():
		var key:=ORDER[i]
		var art:=get_part(key)
		if not art or not art.texture:continue
		var code:=int(trauma.get(key,0))
		var jaw:=jaw_val if key=="head" else 0.0
		if full or geometry_only:
			var rect:=art.get_rect()
			art.set_instance_shader_parameter("wound_rect",Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
			art.set_instance_shader_parameter("anatomy",Vector2(ANATOMY_BY_ORDER[i],_direction))
		if not geometry_only and (full or code!=int(previous.get(key,0))):
			art.set_instance_shader_parameter("wound",_decode_surface(code,burn+float(i%5)*.17 if burn>0 else 0.))
		var mask_key:=key+"@mask"
		var mask:PackedByteArray=trauma.get(mask_key,PackedByteArray())
		# assign() is a no-op if the pixel field has not changed, including
		# when the direction changes and the source atlas region is replaced.
		if not geometry_only and (full or mask!=previous.get(mask_key,PackedByteArray())):
			SURFACE_CACHE.assign(art,mask)
		if full or (key=="head" and (geometry_only or trauma.has("jaw")!=previous.has("jaw"))):
			art.set_instance_shader_parameter("jaw_cut",jaw)

func record_hit(state:Dictionary,part:String,point:Vector2,deep:bool,force:float)->void:
	var art:=get_part(part)
	if not art or not art.texture:return
	var rect:=art.get_rect()
	var uv:=(art.to_local(point)-rect.position)/rect.size
	if part=="head" and _direction<5 and uv.y>=.70 and uv.y<=1.05 and force>=.10:
		state["jaw"]=1
	uv=uv.clamp(Vector2(.18,.18),Vector2(.82,.82))
	var mask_key:=part+"@mask"
	var before:PackedByteArray=state.get(mask_key,PackedByteArray())
	var aspect:=rect.size/minf(rect.size.x,rect.size.y)
	var index:=ORDER.find(part)
	if index<0:return
	var x:=clampi(floori(uv.x*SURFACE_CACHE.SIZE),0,SURFACE_CACHE.SIZE-1)
	var y:=clampi(floori(uv.y*SURFACE_CACHE.SIZE),0,SURFACE_CACHE.SIZE-1)
	if before.size()==SURFACE_CACHE.STRIDE and before[(y*SURFACE_CACHE.SIZE+x)*4+3]>0:deep=true
	var baked:=SURFACE_CACHE.stamp(before,uv,deep,aspect,int(ANATOMY_BY_ORDER[index]),_direction)
	if baked!=before:state[mask_key]=baked
	# Retain the compact legacy summary for existing other presentation code;
	# it is not the source of the visible mask and never moves an old pixel.
	var old:=int(state.get(part,0))
	if old==0:state[part]=_encode_surface(uv,2 if deep else 1)
	elif deep:state[part]=(old&65535)|(2<<16)

func apply_trauma(state:Dictionary,animate:bool,dir:Vector2)->void:
	if state==trauma:return
	var jaw:=state.has("jaw") and not trauma.has("jaw")
	var burst:=state.has("burst") and not trauma.has("burst")
	if int(state.get("burn",0))>int(trauma.get("burn",0)):
		if not is_instance_valid(_cinders):
			_cinders=get_node_or_null("Cinders")
		if is_instance_valid(_cinders) and _cinders.is_queued_for_deletion():
			_cinders.name="RetiredCinders"+str(_cinders.get_instance_id())
			_cinders=null
		if not is_instance_valid(_cinders):
			_cinders=preload("res://effects/infected_cinders.gd").new()
			_cinders.name="Cinders"
			add_child(_cinders)
		_cinders.restart()
	var previous:=trauma
	trauma=state.duplicate()
	paint_trauma(previous)
	if animate and (jaw or burst) and is_inside_tree() and get_parent().get_parent().get_parent():
		var head:=get_part("head")
		if not head or not head.texture:return
		var rect:=head.get_rect()
		var origin:=head.to_global(rect.position+rect.size*Vector2(.5,.84 if jaw else .33))
		for i in range((5 if burst else 0)+int(jaw)):
			var bone:=jaw and i==0
			var piece:=Polygon2D.new()
			piece.polygon=PackedVector2Array([Vector2(-4,-2),Vector2(-1,0),Vector2(4,-2),Vector2(3,2),Vector2(-2,3)]) if bone else PackedVector2Array([Vector2(-2,0),Vector2(0,-2),Vector2(3,-1),Vector2(2,2),Vector2(-1,2)])
			piece.color=Color("c7b486") if bone else (Color("a54439") if i%2 else Color("de8970"))
			get_parent().get_parent().get_parent().add_child(piece)
			piece.global_position=origin
			piece.z_index=8
			var travel:=dir.normalized()*float(9+i*3)+Vector2((i-2)*3,0)
			var tween:=piece.create_tween()
			tween.tween_property(piece,"global_position",origin+travel*.5-Vector2(0,7+i),.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(piece,"rotation",float(i+2),.12)
			tween.tween_property(piece,"global_position",origin+travel+Vector2(0,17),.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(piece,"modulate:a",0.,.20)
			tween.tween_callback(piece.queue_free)


# Stored enemy sheets, not newly generated art: the hands lead the
# emergence and brace before the normal stance resumes. Bone lengths
# and facing-specific layer conventions are inherited from the live rig.
func apply_ground_emerge_pose(progress:float,facing:Vector2)->void:
	if not _uses_enemy_reference or not is_configured():return
	var t:=clampf(progress,0.,1.)
	var weight:=smoothstep(.10,.30,t)*(1.-smoothstep(.72,.97,t))
	var side:=1. if facing.x>=0. else -1.
	var near_limb:="left" if side>0. else "right"
	_pose_joint("torso",side*.10*weight,2)
	_pose_joint("head",-side*.12*weight,6)
	for limb in ["left","right"]:
		var front:bool=limb==near_limb
		var sign:float=-1. if limb=="left" else 1.
		var shoulder:Vector2=_bases["upper_arm_"+limb]
		var reach:=_len("forearm_"+limb)+_len("hand_"+limb)
		var phase:=smoothstep(.29 if front else .35,.74 if front else .81,t)
		var reach_up:=Vector2(sign*.40+facing.x*.16,-.80 if front else -.64)
		var brace:=Vector2(sign*.20+facing.x*.22,.82)
		if _skin=="swamper":
			# A wider, asymmetric swimming sweep before the planted stance.
			reach_up=Vector2(sign*.88+facing.x*.12,-.46 if front else -.25)
			brace=Vector2(sign*.65+facing.x*.12,.72)
		var goal:=shoulder+Vector2(sign*.08,.92).lerp(reach_up.lerp(brace,phase),weight)*reach
		_solve_arm(limb,goal,sign,front,-sign*.10*weight)
