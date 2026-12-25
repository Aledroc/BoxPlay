extends RefCounted
## Missing patrol: fictional clue, locate a survivor, accompany to a safe sign.
const KIT:=preload("res://assets/missions/search_cache.svg")
const IDLE_SIGN:=preload("res://assets/missions/side_mia_rendezvous_idle.svg")
const DONE_SIGN:=preload("res://assets/missions/side_mia_rendezvous_checked.svg")
const WALKER:=preload("res://world/missions/rescue_walker_visual.gd")
const PACK_SIZE:=18
const HOLD:=3.0
const TRACE_RADIUS:=42.
const CONTACT_RADIUS:=38.
const ESCORT_RADIUS:=100.
var id:=""
var title:=""
var bonus_xp:=0
var zone:=Vector2.ZERO
var trace:=Vector2.ZERO
var found_at:=Vector2.ZERO
var meeting:=Vector2.ZERO
var ready:=false
var done:=false
var stage:=0
var elapsed:=0.0
var walk_ratio:=0.0
var world:Node
var clue:Sprite2D
var sign:Sprite2D
var scout:Node2D
var follow_state:Dictionary={}
var confirmed_pos:=Vector2.ZERO
var layout_retry:=0.0

func setup(owner:Node,entry:Dictionary)->void:
	world=owner
	id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos)
	trace=zone+Vector2(-55.,-20.);found_at=zone+Vector2(70.,-22.);meeting=zone+Vector2(-54.,51.)
	clue=_sprite(KIT,trace,.19)
	sign=_sprite(IDLE_SIGN,meeting,.25)
	scout=Node2D.new();scout.name="MissingPatrolSurvivor";scout.position=found_at;scout.z_index=3;world.add_child(scout)
	var portrait:=Sprite2D.new();portrait.name="Portrait";scout.add_child(portrait)
	var visual:=WALKER.new();visual.variant=1;visual.name="RescueWalkerVisual";scout.add_child(visual)
	GameGroundShadow.contact_only(scout,Vector2(0,9.),23.,10.)
	_update_art()

func _sprite(tex:Texture2D,point:Vector2,sc:float)->Sprite2D:
	var sprite:=Sprite2D.new()
	sprite.texture=tex;sprite.scale=Vector2(sc,sc);sprite.position=point;sprite.z_index=2
	world.add_child(sprite);GameGroundShadow.attach(sprite,sprite,"samples",-2)
	return sprite

func _accessible(desired:Vector2,nav:RID)->Vector2:
	for radius in [0.,20.,40.,70.,100.,140.]:
		for i in 8:
			var candidate:=desired+Vector2.RIGHT.rotated(TAU*float(i)/8.)*float(radius)
			var point:=NavigationServer2D.map_get_closest_point(nav,candidate)
			if not world.rescue_point_walkable(point):continue
			var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
			if path.size()>1 and path[-1].distance_to(point)<3.:return point
	return Vector2.INF

func _dry_route(nav:RID,from:Vector2,to:Vector2)->bool:
	var path:=NavigationServer2D.map_get_path(nav,from,to,true)
	if path.size()<2 or path[-1].distance_to(to)>3.:return false
	for i in range(1,path.size()):
		var start:=path[i-1];var finish:=path[i]
		var count:=maxi(1,ceili(start.distance_to(finish)/9.))
		for j in range(count+1):
			if not world.rescue_point_walkable(start.lerp(finish,float(j)/count)):return false
	return true

func _ensure_layout()->bool:
	if ready:return true
	if not is_instance_valid(world.current_room) or not is_instance_valid(world.current_room.nav_region):return false
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav)==0 or NavigationServer2D.map_get_closest_point(nav,world.landing_pos).distance_to(world.landing_pos)>140.:return false
	var t:=_accessible(trace,nav);var f:=_accessible(found_at,nav);var m:=_accessible(meeting,nav)
	if not t.is_finite() or not f.is_finite() or not m.is_finite():return false
	# Choose an actual dry route for the walking survivor; nav may also
	# contain shallow passable water intended for players. Never strand
	# an optional NPC on the opposite side of one of those areas.
	if not _dry_route(nav,f,m):
		m=Vector2.INF
		for radius in [80.,60.,45.,30.]:
			for i in 8:
				var candidate:=_accessible(f+Vector2.RIGHT.rotated(TAU*float(i)/8.)*float(radius),nav)
				if candidate.is_finite() and candidate.distance_to(f)>20. and _dry_route(nav,f,candidate):
					m=candidate;break
			if m.is_finite():break
		if not m.is_finite():m=f
	trace=t;found_at=f;meeting=m;scout.global_position=found_at;ready=true
	_update_art()
	return true

func tick(delta:float)->void:
	if done or world._is_lan_client():return
	if not ready:
		layout_retry=maxf(0.,layout_retry-delta)
		if layout_retry>0.:return
		if not _ensure_layout():layout_retry=.4;return
	match stage:
		0:
			if world._any_player_near_pos(trace,TRACE_RADIUS):
				elapsed=minf(HOLD,elapsed+delta)
				if elapsed>=HOLD:
					stage=1;elapsed=0.
					world._notify("ПОИСК ПРОПАВШИХ: дневник указывает на выжившего")
		1:
			if world._any_player_near_pos(scout.global_position,CONTACT_RADIUS):
				elapsed=minf(HOLD,elapsed+delta)
				if elapsed>=HOLD:
					stage=2;elapsed=0.
					world._notify("ПОИСК ПРОПАВШИХ: сопроводите выжившего к знаку")
		2:
			if world._any_player_near_pos(scout.global_position,ESCORT_RADIUS):
				scout.global_position=world.rescue_follow_step(follow_state,scout.global_position,meeting,delta*.55)
				walk_ratio=maxf(walk_ratio,1.-scout.global_position.distance_to(meeting)/maxf(1.,found_at.distance_to(meeting)))
				if scout.global_position.distance_to(meeting)<6.:
					scout.global_position=meeting;walk_ratio=1.;stage=3;done=true
					world._notify("ПОБОЧНАЯ ЦЕЛЬ: выживший найден · +%d XP при эвакуации"%bonus_xp)
	_update_art()

func _update_art()->void:
	if not is_instance_valid(scout):return
	clue.visible=ready;clue.global_position=trace
	sign.visible=ready;sign.global_position=meeting
	sign.texture=DONE_SIGN if done else IDLE_SIGN
	scout.visible=ready and stage>0

func progress()->float:
	match stage:
		0:return .25*elapsed/HOLD
		1:return .25+.25*elapsed/HOLD
		2:return .5+.5*walk_ratio
	return 1.0

func status()->String:
	match stage:
		0:return "СЛЕД %d%%"%roundi(elapsed/HOLD*100.)
		1:return "ОТКЛИК %d%%"%roundi(elapsed/HOLD*100.)
		2:return "СОПРОВ. %d%%"%roundi(walk_ratio*100.)
	return "ГОТОВО"

func pin()->Vector2:
	if stage==0:return trace
	if stage in [1,2]:return confirmed_pos if world._is_lan_client() else scout.global_position
	return meeting

func map_label()->String:return "ПРОПАВШИЙ"
func ring_label(point:Vector2)->String:
	match stage:
		0:return "СЛЕД ПАТРУЛЯ"
		1:return "ВЫЖИВШИЙ"
		2:return "ПУНКТ ВСТРЕЧИ" if point.distance_to(meeting)<1. else "СОПРОВОЖДЕНИЕ"
	return ""

func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if not ready or done:return result
	var p:=pin()
	match stage:
		0:result.append(Vector4(p.x,p.y,TRACE_RADIUS,elapsed/HOLD))
		1:result.append(Vector4(p.x,p.y,CONTACT_RADIUS,elapsed/HOLD))
		2:
			result.append(Vector4(p.x,p.y,ESCORT_RADIUS,walk_ratio))
			result.append(Vector4(meeting.x,meeting.y,24.,0.))
	return result

func wire_size()->int:return PACK_SIZE

func pack()->PackedByteArray:
	var b:=PackedByteArray();b.resize(PACK_SIZE)
	b[0]=stage|(128 if ready else 0)
	b[1]=roundi(clampf(walk_ratio if stage>=2 else elapsed/HOLD,0.,1.)*255.)
	for i in 4:
		var p:Vector2=[trace,found_at,meeting,scout.global_position][i]
		b.encode_u16(2+i*4,roundi(p.x*4.));b.encode_u16(4+i*4,roundi(p.y*4.))
	return b

func unpack(b:PackedByteArray)->void:
	if b.size()!=PACK_SIZE:return
	stage=b[0]&127;ready=bool(b[0]&128);done=stage==3
	if stage<2:elapsed=float(b[1])*HOLD/255.
	else:walk_ratio=float(b[1])/255.
	var points:Array[Vector2]=[]
	for i in 4:points.append(Vector2(b.decode_u16(2+i*4),b.decode_u16(4+i*4))*.25)
	trace=points[0];found_at=points[1];meeting=points[2];confirmed_pos=points[3]
	var visual:=scout.get_node("RescueWalkerVisual")
	visual.apply_network_position(points[3])
	_update_art()
