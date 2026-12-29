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
var follow_owner:=0
var follow_owner_instance:=0
var follow_running:=false
var confirmed_pos:=Vector2.ZERO
var layout_retry:=0.0
var state:Dictionary={}

func field_terminal_offer()->Dictionary:
	if not ready or done:return {}
	if stage==0 and not bool(state.get("mia_terminal_started",false)):
		return {"key":"mia_record","kind":"inspect","pos":trace,"title":"ПОСТ СПАСЕНИЯ  /  ОСМОТР ВЕЩЕЙ ПАТРУЛЯ","stage":0,"inspect_profile":"patrol"}
	if stage==3 and not bool(state.get("mia_terminal_received",false)):
		return {"key":"mia_receipt","kind":"audit","pos":meeting,"title":"ПОСТ СПАСЕНИЯ  /  РЕВИЗИЯ ТАБЕЛЯ","stage":3}
	return {}

func confirm_field_terminal(key:String)->bool:
	var offer:=field_terminal_offer()
	if offer.is_empty() or key!=str(offer.key):return false
	if key=="mia_record":
		state["mia_terminal_started"]=true
		world._notify("ЗАПИСЬ ПАТРУЛЯ · ОБРАБОТКА")
	else:state["mia_terminal_received"]=true
	return true

func setup(owner:Node,entry:Dictionary)->void:
	world=owner
	id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos)
	trace=zone+Vector2(-55.,-20.);found_at=zone+Vector2(70.,-22.);meeting=zone+Vector2(-54.,51.)
	var site:Dictionary=world.plan.get("mission_side_sites",{}).get(int(entry.index),{})
	var authored:Array=site.get("parcel_points",[])
	if authored.size()==2 and authored.all(func(point):return world.is_spawn_pos_walkable(Vector2(point))):
		trace=Vector2(authored[0]);meeting=Vector2(authored[1])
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

func claimable(actor:PlayerEntity)->bool:
	if not ready or done or stage not in [1,2] or not is_instance_valid(scout) or scout.has_meta("medical_transport_car") or not world._rescue_claim_eligible(actor):return false
	if actor.global_position.distance_to(scout.global_position)>CONTACT_RADIUS:return false
	if world._is_lan_client():return follow_owner<=0
	return not is_instance_valid(world.rescue_owner(follow_owner,follow_owner_instance))

func claim(actor:PlayerEntity)->bool:
	if world._is_lan_client() or not claimable(actor):return false
	follow_owner=actor.player_index;follow_owner_instance=actor.get_instance_id();follow_running=false;follow_state.clear()
	stage=2;elapsed=0.
	scout.set_meta("rescue_owner_slot",follow_owner);scout.set_meta("rescue_running",false)
	world._notify("ПОИСК ПРОПАВШИХ: выживший под сопровождением")
	return true

func tick(delta:float)->void:
	if done or world._is_lan_client():return
	if not ready:
		layout_retry=maxf(0.,layout_retry-delta)
		if layout_retry>0.:return
		if not _ensure_layout():layout_retry=.4;return
	match stage:
		0:
			var terminal:bool=world.field_terminal_enabled()
			if terminal and not bool(state.get("mia_terminal_started",false)):return
			if terminal or world._any_player_near_pos(trace,TRACE_RADIUS):
				elapsed=minf(HOLD,elapsed+delta)
				if elapsed>=HOLD:
					stage=1;elapsed=0.
					world._notify("ПОИСК ПРОПАВШИХ: дневник указывает на выжившего")
		1:
			# Wait for the ordinary explicit E interaction.
			pass
		2:
			var owner:PlayerEntity=world.rescue_owner(follow_owner,follow_owner_instance)
			if not is_instance_valid(owner):
				follow_owner=0;follow_owner_instance=0;follow_running=false;follow_state.clear()
			else:
				var at_meeting:=owner.global_position.distance_to(meeting)<=36.
				var target:=meeting if at_meeting else owner.global_position
				follow_state["prefer_direct"]=true
				scout.global_position=world.rescue_follow_owner(follow_state,scout.global_position,owner,delta,target,0. if at_meeting else 52.,scout)
				follow_running=bool(follow_state.get("running",false))
				walk_ratio=maxf(walk_ratio,1.-scout.global_position.distance_to(meeting)/maxf(1.,found_at.distance_to(meeting)))
				if at_meeting and not scout.has_meta("medical_transport_car") and scout.global_position.distance_to(meeting)<6.:
					scout.global_position=meeting;walk_ratio=1.;stage=3;follow_owner=0;follow_owner_instance=0;follow_running=false
					if world.field_terminal_enabled():world._notify("ВЫЖИВШИЙ ДОСТАВЛЕН · ВОССТАНОВИТЕ ПОРЯДОК ТАБЕЛЯ")
					else:
						done=true
						world._notify("ПОБОЧНАЯ ЦЕЛЬ: выживший найден · +%d XP при эвакуации"%bonus_xp)
			scout.set_meta("rescue_owner_slot",follow_owner);scout.set_meta("rescue_running",follow_running)
		3:
			if bool(state.get("mia_terminal_received",false)):
				done=true
				world._notify("ПОБОЧНАЯ ЦЕЛЬ: выживший найден · +%d XP при эвакуации"%bonus_xp)
	_update_art()

func _update_art()->void:
	if not is_instance_valid(scout):return
	clue.visible=ready;clue.global_position=trace
	sign.visible=ready;sign.global_position=meeting
	sign.texture=DONE_SIGN if done else IDLE_SIGN
	scout.visible=ready and stage>0 and not scout.has_meta("medical_transport_car")

func progress()->float:
	match stage:
		0:return .25*elapsed/HOLD
		1:return .25+.25*elapsed/HOLD
		2:return .5+(.45 if world.field_terminal_enabled() else .5)*walk_ratio
	return 1.0 if done else .97

func status()->String:
	match stage:
		0:return "E · ОСМОТР ВЕЩЕЙ ПАТРУЛЯ" if world.field_terminal_enabled() and not bool(state.get("mia_terminal_started",false)) else "СЛЕД %d%%"%roundi(elapsed/HOLD*100.)
		1:return "E · ВЫЖИВШИЙ"
		2:return "В САЛОНЕ · ВЫСАДИТЕ У ПОСТА" if scout.has_meta("medical_transport_car") else ("E · ВЫЖИВШИЙ" if follow_owner<=0 else "К ПУНКТУ · %d%%"%roundi(walk_ratio*100.))
	return "ГОТОВО" if done else ("ПРИЁМ ТАБЕЛЯ" if bool(state.get("mia_terminal_received",false)) else "E · ТАБЕЛЬ: РЕВИЗИЯ")

# Navigation leads to the next action, not the current position of a
# survivor who is already following. Retain the survivor's own scene ring.
func _scout_position()->Vector2:
	return confirmed_pos if world._is_lan_client() else scout.global_position

func pin()->Vector2:
	if stage==0:return trace
	if stage==1 or (stage==2 and follow_owner<=0):return _scout_position()
	return meeting

func map_label()->String:
	match stage:
		0:return "СЛЕД ПАТРУЛЯ"
		1:return "ВЫЖИВШИЙ"
		2:return "ВЫЖИВШИЙ" if follow_owner<=0 else "ПУНКТ ВСТРЕЧИ"
	return "ТАБЕЛЬ" if not done else "ПРОПАВШИЙ"
func ring_label(point:Vector2)->String:
	match stage:
		0:return "СЛЕД ПАТРУЛЯ"
		1:return "E · ВЫЖИВШИЙ"
		2:return "ПУНКТ ВСТРЕЧИ" if point.distance_to(meeting)<1. else ("E · ВЫЖИВШИЙ" if follow_owner<=0 else "СОПРОВОЖДЕНИЕ")
		3:return "ПРИЁМ ТАБЕЛЯ" if bool(state.get("mia_terminal_received",false)) else "E · ТАБЕЛЬ: РЕВИЗИЯ"
	return ""

func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if not ready or done:return result
	var p:=pin()
	match stage:
		0:result.append(Vector4(p.x,p.y,TRACE_RADIUS,elapsed/HOLD))
		1:result.append(Vector4(p.x,p.y,CONTACT_RADIUS,elapsed/HOLD))
		2:
			var survivor_pos:=_scout_position()
			if not scout.has_meta("medical_transport_car"):result.append(Vector4(survivor_pos.x,survivor_pos.y,CONTACT_RADIUS if follow_owner<=0 else 52.,walk_ratio if follow_owner>0 else 0.))
			result.append(Vector4(meeting.x,meeting.y,24.,0.))
		3:result.append(Vector4(meeting.x,meeting.y,24.,.97))
	return result

func wire_size()->int:return PACK_SIZE

func pack()->PackedByteArray:
	var b:=PackedByteArray();b.resize(PACK_SIZE)
	# Stage three is arrival, not completion when a receipt is still
	# required. During stage two, bit six means the actual NPC is in the car.
	b[0]=stage|(clampi(follow_owner,0,4)<<2)|(32 if follow_running else 0)|(64 if (stage==3 and not done) or (stage==2 and scout.has_meta("medical_transport_car")) else 0)|(128 if ready else 0)
	b[1]=roundi(clampf(walk_ratio if stage>=2 else elapsed/HOLD,0.,1.)*255.)
	for i in 4:
		var p:Vector2=[trace,found_at,meeting,scout.global_position][i]
		b.encode_u16(2+i*4,roundi(p.x*4.));b.encode_u16(4+i*4,roundi(p.y*4.))
	return b

func unpack(b:PackedByteArray)->void:
	if b.size()!=PACK_SIZE:return
	stage=b[0]&3;ready=bool(b[0]&128);done=stage==3 and not bool(b[0]&64)
	follow_owner=clampi((b[0]>>2)&7,0,4);follow_running=bool(b[0]&32)
	if stage==2 and bool(b[0]&64):scout.set_meta("medical_transport_car",true)
	elif scout.has_meta("medical_transport_car"):scout.remove_meta("medical_transport_car")
	scout.set_meta("rescue_owner_slot",follow_owner);scout.set_meta("rescue_running",follow_running)
	if stage<2:elapsed=float(b[1])*HOLD/255.
	else:walk_ratio=float(b[1])/255.
	var points:Array[Vector2]=[]
	for i in 4:points.append(Vector2(b.decode_u16(2+i*4),b.decode_u16(4+i*4))*.25)
	trace=points[0];found_at=points[1];meeting=points[2];confirmed_pos=points[3]
	var visual:=scout.get_node("RescueWalkerVisual")
	visual.apply_network_position(points[3])
	_update_art()
