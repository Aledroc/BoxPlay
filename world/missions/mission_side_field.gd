extends RefCounted
## Pure fictional field weather notebook, carried to an archive desk.
## Uses the existing ordinary cargo visual state, without changing any weapon.
const POST:=preload("res://assets/missions/side_field_post.svg")
const DIARY:=preload("res://assets/missions/side_field_diary.svg")
const RECEIVER:=preload("res://assets/missions/side_field_receiver_idle.svg")
const RECEIVED:=preload("res://assets/missions/side_field_receiver_checked.svg")
const PACK_SIZE:=15
const HOLD:=4.0
const CLOSE_HOLD:=2.0
var id:=""
var title:=""
var bonus_xp:=0
var zone:=Vector2.ZERO
var receiver_pos:=Vector2.ZERO
var book_pos:=Vector2.ZERO
# The displayed ground position stays on verified terrain while the
# carrier's last observed position also follows a blocked or wet point.
var _carrier_last_position:=Vector2.INF
var world:Node
var post:Sprite2D
var desk:Sprite2D
var book:Sprite2D
var ready:=false
var done:=false
var stage:=0
var elapsed:=0.0
var carrier:PlayerEntity
var carrier_slot:=0
# Real pack UID on authority, -1 sentinel on replica. The diary is never copied.
var courier_id:=0
var ignore_player:PlayerEntity
var layout_retry:=0.0
var state:Dictionary={}

# The weather notebook is actual cargo, not a generic terminal puzzle.
# Each intent has a stable token; a repeated press cannot advance a different stage.
func field_terminal_offer()->Dictionary:return {}

func physical_offer(index:int)->Dictionary:
	if not ready or done or not world.field_terminal_enabled():return {}
	if index==0 and stage==0 and not bool(state.get("field_terminal_started",false)):
		return {"pos":zone,"radius":42.,"caption":"ОСМОТРЕТЬ ПОГОДНЫЙ ПОСТ"}
	if index==1 and stage==1 and carrier_slot==0:
		return {"pos":book_pos,"radius":32.,"caption":"ПОДОБРАТЬ ЖУРНАЛ"}
	if index==2 and stage==1 and carrier_slot>0:
		var radius:=42.
		if courier_id!=0 and is_instance_valid(world.field_packs):
			var uid:int=world.field_packs._owned(carrier_slot)
			radius+=world.field_packs.courier.delivery_bonus(uid)
		return {"pos":receiver_pos,"radius":radius,"caption":"ПЕРЕДАТЬ ЖУРНАЛ ИЗ СВЯЗКИ" if courier_id!=0 else "ПЕРЕДАТЬ ЖУРНАЛ","cargo_slot":carrier_slot,"packed":courier_id!=0}
	return {}

func perform_physical(index:int,actor:PlayerEntity)->bool:
	if world._is_lan_client() or not is_instance_valid(actor):return false
	var offer:=physical_offer(index)
	if offer.is_empty() or actor.global_position.distance_to(Vector2(offer.pos))>float(offer.radius):return false
	if index==2:
		if carrier!=actor or carrier_slot!=actor.player_index:return false
		if courier_id!=0:
			if not world.field_packs.courier.owns_diary(courier_id,self,actor):return false
		elif not actor.carrying_cargo or actor.cargo_texture!=DIARY:return false
		_deliver(true)
	elif actor.carrying_cargo:return false
	elif index==0:
		state["field_terminal_started"]=true
		world._notify("ПОГОДНЫЙ ПОСТ · ОСМОТР")
	elif index==1:
		_pick_up(actor)
	else:return false
	_update_art()
	return true

func courier_candidate(player:PlayerEntity)->bool:
	return ready and not done and stage==1 and carrier_slot==0 and courier_id==0 and is_instance_valid(book) and book.visible and not book.is_queued_for_deletion() and (world._is_lan_client() or not is_instance_valid(carrier) and ignore_player!=player)

func pack_for_courier(player:PlayerEntity,id:int)->bool:
	if world._is_lan_client() or id<=0 or not courier_candidate(player) or not player.carrying_cargo or player.carrying_shell or player.global_position.distance_to(book_pos)>42.:return false
	carrier=player;carrier_slot=player.player_index;courier_id=id;ignore_player=null
	_observe_carrier_position();_update_art()
	return true

func release_courier(id:int,player:PlayerEntity)->void:
	if courier_id!=id or id<=0:
		world.field_packs.courier.clear_diary(id,self);return
	var point:=player.global_position if is_instance_valid(player) else _carrier_last_position
	# A dropped pack and its diary must not compete for the same E prompt.
	# Prefer a nearby, connected dry point; fall back to the original safe anchor.
	if is_instance_valid(player) and world.mission_cargo_ground_valid(point):
		for i in 12:
			var candidate:=point+Vector2.from_angle(TAU*float(i)/12.)*58.
			if world.mission_cargo_ground_valid(candidate) and world._trophy_drop_reachable(point,candidate):
				point=candidate;break
	_restore_ground_position(point if point.is_finite() else book_pos)
	world.field_packs.courier.clear_diary(id,self)
	carrier=null;carrier_slot=0;ignore_player=player
	_update_art()

func transfer_courier(id:int,receiver:PlayerEntity)->bool:
	if world._is_lan_client() or courier_id!=id or not world.field_packs.courier.owns_diary(id,self,carrier) or not is_instance_valid(receiver) or receiver.carrying_cargo:return false
	world.field_packs.courier.clear_diary(id,self)
	_pick_up(receiver);_update_art();return true

func _pick_up(player:PlayerEntity)->void:
	ignore_player=null
	carrier=player;carrier_slot=player.player_index
	_observe_carrier_position()
	world.set_carrying(player,true);player.carrying_shell=false;player.cargo_texture=DIARY

func _deliver(physical:bool)->void:
	if courier_id>0:world.field_packs.courier.clear_diary(courier_id,self)
	else:world.set_carrying(carrier,false)
	carrier=null;carrier_slot=0
	book_pos=receiver_pos+Vector2(-9.,4.);stage=2;elapsed=0.
	if physical:state["field_terminal_received"]=true
	world._notify("ПОЛЕВОЙ ЖУРНАЛ: записи переданы · ПРИЁМКА" if physical else "ПОЛЕВОЙ ЖУРНАЛ: записи доставлены, подтвердите приём")

func setup(owner:Node,entry:Dictionary)->void:
	world=owner
	id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos)
	receiver_pos=zone+Vector2(105.,55.);book_pos=zone+Vector2(-20.,25.)
	var site:Dictionary=world.plan.get("mission_side_sites",{}).get(int(entry.index),{})
	var authored:Array=site.get("parcel_points",[])
	if authored.size()==2 and authored.all(func(point):return world.is_spawn_pos_walkable(Vector2(point))):
		book_pos=Vector2(authored[0]);receiver_pos=Vector2(authored[1])
	post=_sprite(POST,zone,.28);desk=_sprite(RECEIVER,receiver_pos,.30);book=_sprite(DIARY,book_pos,31./DIARY.get_width())
	book.offset.y=-DIARY.get_height()*.28
	_update_art()

func _sprite(tex:Texture2D,pos:Vector2,s:float)->Sprite2D:
	var a:=Sprite2D.new();a.texture=tex;a.position=pos;a.scale=Vector2(s,s);a.z_index=2
	world.add_child(a);GameGroundShadow.attach(a,a,"samples",-2);return a

func _accessible(desired:Vector2,nav:RID,avoid:=Vector2.INF,min_separation:=0.)->Vector2:
	for radius in [0.,20.,40.,70.,100.,140.]:
		for i in 8:
			var p:=NavigationServer2D.map_get_closest_point(nav,desired+Vector2.RIGHT.rotated(TAU*float(i)/8.)*float(radius))
			if not world.rescue_point_walkable(p):continue
			if avoid.is_finite() and p.distance_to(avoid)<min_separation:continue
			var route:=NavigationServer2D.map_get_path(nav,world.landing_pos,p,true)
			if route.size()>1 and route[-1].distance_to(p)<3.:return p
	return Vector2.INF

func _ensure_layout()->bool:
	if ready:return true
	if not is_instance_valid(world.current_room) or not is_instance_valid(world.current_room.nav_region):return false
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav)==0 or NavigationServer2D.map_get_closest_point(nav,world.landing_pos).distance_to(world.landing_pos)>140.:return false
	var source:=_accessible(zone,nav)
	if not source.is_finite():return false
	var target:=_accessible(receiver_pos,nav,source,85.)
	var paper:=_accessible(book_pos,nav)
	if not target.is_finite() or not paper.is_finite():return false
	zone=source;receiver_pos=target;book_pos=paper;ready=true
	_update_art();return true

func _restore_ground_position(desired:Vector2)->void:
	var point:Vector2=world.mission_cargo_drop_position(desired,book_pos)
	if point.is_finite():book_pos=point
	_carrier_last_position=Vector2.INF

func _observe_carrier_position()->void:
	if not is_instance_valid(carrier):return
	_carrier_last_position=carrier.global_position
	if world.mission_cargo_ground_valid(_carrier_last_position):book_pos=_carrier_last_position

func put_down(player:PlayerEntity)->void:
	if courier_id!=0 or not is_instance_valid(carrier) or carrier!=player:return
	_restore_ground_position(player.global_position)
	world.set_carrying(player,false)
	carrier=null;carrier_slot=0;ignore_player=player
	_update_art()

func cleanup()->void:
	if courier_id>0:release_courier(courier_id,carrier if is_instance_valid(carrier) else null)
	elif is_instance_valid(carrier):put_down(carrier)

func tick(delta:float)->void:
	if done or world._is_lan_client():return
	if not ready:
		layout_retry=maxf(0.,layout_retry-delta)
		if layout_retry>0.:return
		if not _ensure_layout():layout_retry=.4;return
	match stage:
		0:
			var terminal:bool=world.field_terminal_enabled()
			if terminal and not bool(state.get("field_terminal_started",false)):return
			if terminal or world._any_player_near_pos(zone,42.):
				elapsed=minf(HOLD,elapsed+delta)
				if elapsed>=HOLD:
					stage=1;elapsed=0.
					world._notify("ПОЛЕВОЙ ЖУРНАЛ: найдены записи о погоде, доставьте их архивисту")
		1:
			var alive:Array=world.get_alive_players()
			if is_instance_valid(ignore_player) and ignore_player.global_position.distance_to(book_pos)>32.:ignore_player=null
			if carrier_slot>0 and (not is_instance_valid(carrier) or carrier not in alive):
				if courier_id>0:release_courier(courier_id,carrier if is_instance_valid(carrier) else null)
				elif is_instance_valid(carrier):put_down(carrier)
				else:
					_restore_ground_position(_carrier_last_position)
					carrier_slot=0;carrier=null
			if not is_instance_valid(carrier):
				if not world.field_terminal_enabled():
					for player in alive:
						if player==ignore_player and player.global_position.distance_to(book_pos)>32.:ignore_player=null
						if player.carrying_cargo or player==ignore_player or player.global_position.distance_to(book_pos)>32.:continue
						_pick_up(player)
						break
			else:
				_observe_carrier_position()
				if not world.field_terminal_enabled() and carrier.global_position.distance_to(receiver_pos)<=42.:
					_deliver(false)

		2:
			var terminal:bool=world.field_terminal_enabled()
			if terminal and not bool(state.get("field_terminal_received",false)):return
			if terminal or world._any_player_near_pos(receiver_pos,42.):
				elapsed=minf(CLOSE_HOLD,elapsed+delta)
				if elapsed>=CLOSE_HOLD:
					stage=3;done=true
					world._notify("ПОБОЧНАЯ ЦЕЛЬ: полевой журнал принят · +%d XP при эвакуации"%bonus_xp)
	_update_art()

func _update_art()->void:
	if not is_instance_valid(post):return
	post.visible=ready;post.global_position=zone
	desk.visible=ready;desk.global_position=receiver_pos;desk.texture=RECEIVED if done else RECEIVER
	book.visible=ready and stage>0 and carrier_slot==0;book.global_position=book_pos
	book.scale=Vector2.ONE*((20. if stage>=2 else 31.)/DIARY.get_width())

func progress()->float:
	match stage:
		0:return .35*elapsed/HOLD
		1:return .55 if carrier_slot>0 else .35
		2:return .75+.25*elapsed/CLOSE_HOLD
	return 1.

func status()->String:
	match stage:
		0:return "E · ОСМОТРЕТЬ ПОСТ" if world.field_terminal_enabled() and not bool(state.get("field_terminal_started",false)) else "ОСМОТР %d%%"%roundi(elapsed/HOLD*100.)
		1:return ("СВЯЗКА · "+("E У СТОЛА" if world.field_terminal_enabled() else "ДОСТАВКА")) if courier_id!=0 else ("ДОСТАВКА · E У СТОЛА" if world.field_terminal_enabled() else "ДОСТАВКА") if carrier_slot>0 else ("E · ПОДОБРАТЬ ЖУРНАЛ" if world.field_terminal_enabled() else "ПОДБОР")
		2:return "ПРИЁМ %d%%"%roundi(elapsed/CLOSE_HOLD*100.)
	return "ГОТОВО"

func background_processing()->bool:
	return world.field_terminal_enabled() and not done and ((stage==0 and bool(state.get("field_terminal_started",false))) or stage==2)

func map_guidance(_observer:Vector2)->Dictionary:
	var label:="ПОГОДНЫЙ ПОСТ" if stage==0 else "ЖУРНАЛ" if stage==1 and carrier_slot==0 else "АРХИВ"
	return {"pos":pin(),"codename":label if not done else "ПОЛЕВОЙ ЖУРНАЛ","delivery_active":stage==1 and carrier_slot>0}

func pin()->Vector2:
	if stage==0:return zone
	if stage==1 and carrier_slot==0:return book_pos
	return receiver_pos
func map_label()->String:return "ПОЛЕВОЙ ЖУРНАЛ"
func ring_label(_point:Vector2)->String:return "ЗАПИСИ" if stage==1 and carrier_slot==0 else "ЖУРНАЛ"
func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if not ready or done:return result
	var p:=pin()
	var radius:=32. if stage==1 and carrier_slot==0 else 42.
	var ratio:=elapsed/HOLD if stage==0 else elapsed/CLOSE_HOLD if stage==2 else 0.
	result.append(Vector4(p.x,p.y,radius,ratio))
	return result

func wire_size()->int:return PACK_SIZE
func pack()->PackedByteArray:
	var b:=PackedByteArray();b.resize(PACK_SIZE)
	b[0]=stage|(128 if ready else 0);b[1]=roundi(clampf(elapsed/(CLOSE_HOLD if stage>=2 else HOLD),0.,1.)*255.);b[2]=carrier_slot|(128 if courier_id!=0 else 0)
	for i in 3:
		var p:Vector2=[zone,receiver_pos,book_pos][i]
		b.encode_u16(3+i*4,roundi(p.x*4.));b.encode_u16(5+i*4,roundi(p.y*4.))
	return b
func unpack(b:PackedByteArray)->void:
	if b.size()!=PACK_SIZE:return
	stage=b[0]&127;ready=bool(b[0]&128);done=stage==3;carrier_slot=int(b[2])&7;courier_id=-1 if bool(b[2]&128) else 0
	elapsed=float(b[1])*(CLOSE_HOLD if stage>=2 else HOLD)/255.
	var locations:Array[Vector2]=[]
	for i in 3:locations.append(Vector2(b.decode_u16(3+i*4),b.decode_u16(5+i*4))*.25)
	zone=locations[0];receiver_pos=locations[1];book_pos=locations[2];_update_art()
