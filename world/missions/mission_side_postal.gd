extends RefCounted
## Fictional civilian post office: two physical bags have different designated receiving bins.
## No new terminal, weapon, network message or reward currency. Existing host-owned cargo/trophy rules.
const ROOT:="res://assets/missions/sites/"
const BAG_ART:Array[Texture2D]=[preload("res://assets/missions/sites/postal_bag_ochre.svg"),preload("res://assets/missions/sites/postal_bag_blue.svg")]
const BIN_ART:Array[Texture2D]=[preload("res://assets/missions/sites/postal_bin_ochre.svg"),preload("res://assets/missions/sites/postal_bin_blue.svg")]
const DESK_IDLE:=preload("res://assets/missions/sites/postal_desk_idle.svg")
const DESK_SEALED:=preload("res://assets/missions/sites/postal_desk_sealed.svg")
const LABELS:Array[String]=["ОХРА","СИНЯЯ"]
const PACK_SIZE:=22
const DELIVERED:=5
const DESK_RADIUS:=42.
const PICK_RADIUS:=32.
const BIN_RADIUS:=35.
var world:Node
var id:=""
var title:=""
var bonus_xp:=0
var zone:=Vector2.ZERO
var site_index:=-1
var points:Array[Vector2]=[]
var bins:Array[Vector2]=[]
var bin_surfaces:Array[Vector2]=[]
var ownership:Array[int]=[0,0]
var carriers:Array[PlayerEntity]=[null,null]
var last_seen:Array[Vector2]=[Vector2.INF,Vector2.INF]
var stage:=0
var ready:=false
var done:=false
var authored_site:=false
var state:Dictionary={}
var desk:Sprite2D
var markers:Array[Sprite2D]=[]
var fallback_bins:Array[Sprite2D]=[]
var note:Label
var retry:=0.
func setup(owner:Node,entry:Dictionary)->void:
	world=owner;id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos);site_index=int(entry.index)
	points.assign([zone+Vector2(-94.,-40.),zone+Vector2(94.,-40.)])
	bins.assign([zone+Vector2(-94.,105.),zone+Vector2(94.,105.)])
	var site:Dictionary=world.plan.get("mission_side_sites",{}).get(site_index,{})
	var authored:Array=site.get("parcel_points",[])
	if authored.size()==4 and authored.all(func(point):return world.is_spawn_pos_walkable(Vector2(point))):
		points.assign(authored.slice(0,2));bins.assign(authored.slice(2,4));authored_site=true
		for i in 2:
			var part:Dictionary=site.parts[i+2]
			bin_surfaces.append(Vector2(part.pos)+Vector2(0.,-13.))
	else:
		for i in 2:
			bin_surfaces.append(bins[i]+Vector2(0.,-12.))
			fallback_bins.append(_sprite(BIN_ART[i],bins[i]+Vector2(0.,-24.),57.))
	desk=_sprite(DESK_IDLE,zone+Vector2(0.,-17.),82.)
	for i in 2:markers.append(_sprite(BAG_ART[i],points[i],35.))
	note=Label.new();note.z_index=8;note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;note.size=Vector2(160,20)
	note.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	note.add_theme_font_size_override("font_size",12);note.add_theme_color_override("font_color",Color("#e4d09a"));note.add_theme_color_override("font_outline_color",Color("#14180f"));note.add_theme_constant_override("outline_size",3)
	world.add_child(note);_update_art()
func _sprite(tex:Texture2D,pos:Vector2,width:float)->Sprite2D:
	var sprite:=Sprite2D.new();sprite.texture=tex;sprite.position=pos;sprite.scale=Vector2.ONE*(width/tex.get_width());sprite.z_index=2
	world.add_child(sprite);GameGroundShadow.attach(sprite,sprite,"samples",-2);return sprite
func _accessible(desired:Vector2,nav:RID,previous:Array[Vector2])->Vector2:
	for radius in [0.,20.,40.,70.,100.,140.]:
		for i in 8:
			var p:=NavigationServer2D.map_get_closest_point(nav,desired+Vector2.RIGHT.rotated(TAU*float(i)/8.)*float(radius))
			if not world.rescue_point_walkable(p):continue
			if previous.any(func(v):return p.distance_to(v)<65.):continue
			if not world.archive_relay_reachable(world.landing_pos,p):continue
			return p
	return Vector2.INF
func _ensure_layout()->bool:
	if ready:return true
	if not is_instance_valid(world.current_room) or not is_instance_valid(world.current_room.nav_region):return false
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav)==0 or NavigationServer2D.map_get_closest_point(nav,world.landing_pos).distance_to(world.landing_pos)>140.:return false
	var locations:Array[Vector2]=[]
	for desired in [zone]+points+bins:
		var candidate:=_accessible(desired,nav,locations)
		if not candidate.is_finite():return false
		locations.append(candidate)
	zone=locations[0];points.assign(locations.slice(1,3));bins.assign(locations.slice(3,5))
	if not authored_site:
		for i in 2:bin_surfaces[i]=bins[i]+Vector2(0.,-12.)
	ready=true;_update_art();return true
func record_art(i:int)->Texture2D:return BAG_ART[i]
func field_terminal_offer()->Dictionary:return {}
func background_processing()->bool:return false
func physical_offer(choice:int)->Dictionary:
	if not ready or done:return {}
	if choice==0 and stage==0:return {"pos":zone,"radius":DESK_RADIUS,"caption":"ОТКРЫТЬ ПОЧТОВЫЙ РЕЕСТР"}
	if choice in [1,2] and stage==1 and ownership[choice-1]==0:
		return {"pos":points[choice-1],"radius":PICK_RADIUS,"caption":"ВЗЯТЬ МЕШОК · "+LABELS[choice-1]}
	if choice==3 and stage==2:return {"pos":zone,"radius":DESK_RADIUS,"caption":"ОПЕЧАТАТЬ ВЕДОМОСТЬ"}
	return {}
func perform_physical(choice:int,actor:PlayerEntity)->bool:
	if world._is_lan_client() or not is_instance_valid(actor) or actor.is_dead or actor.airlift_active or actor.carrying_cargo:return false
	var offer:=physical_offer(choice)
	if offer.is_empty() or actor.global_position.distance_to(Vector2(offer.pos))>float(offer.radius):return false
	if choice==0:
		stage=1
		world._notify("ПОЧТА С-7 · МЕШКИ В ДВА ЯЩИКА С ТАКИМИ ЖЕ МЕТКАМИ")
	elif choice in [1,2]:
		var i:=choice-1;var slot:=actor.player_index
		if slot<1 or slot>4 or ownership.has(slot):return false
		ownership[i]=slot;carriers[i]=actor;last_seen[i]=actor.global_position
		world.set_carrying(actor,true);actor.carrying_shell=false;actor.cargo_texture=BAG_ART[i]
		world._notify("ПОЧТА · МЕШОК "+LABELS[i]+" · К СООТВЕТСТВУЮЩЕМУ ЯЩИКУ")
	elif choice==3:
		if count()!=2:return false
		# Exactly one real optional collectible; existing pickup/extraction is the only award path.
		stage=3;done=true
		var place:Vector2=world.mission_cargo_drop_position(zone+Vector2(37.,27.),zone)
		if not place.is_finite():place=zone
		var reward:TrophyPickup=world.spawn_trophy("intel",place,"postal_receipt_%d"%site_index)
		if is_instance_valid(reward):reward.map_discovered=true
		world._notify("ПОЧТА: ВЕДОМОСТЬ ОПЕЧАТАНА · +%d XP ПРИ ЭВАКУАЦИИ · ЗАБЕРИТЕ АРХИВНУЮ КАРТОЧКУ"%bonus_xp)
	else:return false
	_update_art();return true
func _restore_ground(i:int,desired:Vector2)->void:
	var point:Vector2=world.mission_cargo_drop_position(desired,points[i])
	if point.is_finite():points[i]=point
	ownership[i]=0;carriers[i]=null;last_seen[i]=Vector2.INF
func put_down(player:PlayerEntity)->void:
	if not is_instance_valid(player):return
	for i in 2:
		if carriers[i]!=player:continue
		_restore_ground(i,player.global_position)
		if player.carrying_cargo and player.cargo_texture==BAG_ART[i]:world.set_carrying(player,false)
		_update_art();return
func cleanup()->void:
	for i in 2:
		if is_instance_valid(carriers[i]):put_down(carriers[i])
func tick(delta:float)->void:
	if done or world._is_lan_client():return
	if not ready:
		retry=maxf(0.,retry-delta)
		if retry>0.:return
		if not _ensure_layout():retry=.4;return
	if stage!=1:return
	var alive:Array=world.get_alive_players()
	for i in 2:
		if ownership[i]<1 or ownership[i]>4:continue
		var actor:=carriers[i]
		if not is_instance_valid(actor) or actor not in alive:
			if is_instance_valid(actor):put_down(actor)
			else:_restore_ground(i,last_seen[i] if last_seen[i].is_finite() else points[i])
			continue
		if not actor.carrying_cargo or actor.cargo_texture!=BAG_ART[i]:
			_restore_ground(i,actor.global_position);continue
		last_seen[i]=actor.global_position
		if world.mission_cargo_ground_valid(last_seen[i]):points[i]=last_seen[i]
		# Matching designated physical bin only; another receiving point never consumes the bag.
		if actor.airlift_active or actor.global_position.distance_to(bins[i])>BIN_RADIUS:continue
		world.set_carrying(actor,false);ownership[i]=DELIVERED;carriers[i]=null;last_seen[i]=Vector2.INF
		points[i]=bins[i]
		world._notify("ПОЧТА · ПРИНЯТ МЕШОК "+LABELS[i]+" · %d/2"%count())
	if count()==2:
		stage=2;world._notify("ПОЧТА · ОБА МЕШКА НА МЕСТЕ · ОПЕЧАТАТЬ ВЕДОМОСТЬ")
	_update_art()
func count()->int:return ownership.count(DELIVERED)
func carried_count()->int:return int(ownership[0]>0 and ownership[0]<DELIVERED)+int(ownership[1]>0 and ownership[1]<DELIVERED)
func progress()->float:
	match stage:
		0:return 0.
		1:return .15+.35*count()+.075*carried_count()
		2:return .85
	return 1.
func benefit_description()->String:return "Одна архивная карточка (разведданные); забрать и эвакуироваться"
func status()->String:
	match stage:
		0:return "E · ОТКРЫТЬ РЕЕСТР"
		1:return "%d/2 ПРИНЯТО · %d В РУКАХ"%[count(),carried_count()]
		2:return "E · ОПЕЧАТАТЬ ВЕДОМОСТЬ"
	return "ГОТОВО · КАРТОЧКА ВЫДАНА"
func pin()->Vector2:
	if stage==1:
		for i in 2:
			if ownership[i]==0:return points[i]
		for i in 2:
			if ownership[i]>0 and ownership[i]<DELIVERED:return bins[i]
	return zone
func map_label()->String:return "ПОЧТА С-7"
func map_guidance(observer:Vector2)->Dictionary:
	if stage!=1:return {"pos":zone,"codename":map_label()}
	var local:PlayerEntity=world._get_local_player()
	if is_instance_valid(local):
		for i in 2:
			if ownership[i]==local.player_index:return {"pos":bins[i],"codename":"СДАТЬ · "+LABELS[i],"delivery_active":true}
	var best:=INF;var target:=zone;var caption:="РЕЕСТР"
	for i in 2:
		if ownership[i]==DELIVERED:continue
		var p:Vector2=points[i] if ownership[i]==0 else bins[i]
		var d:=observer.distance_squared_to(p)
		if d<best:best=d;target=p;caption=("МЕШОК · " if ownership[i]==0 else "ЯЩИК · ")+LABELS[i]
	return {"pos":target,"codename":caption}
func ring_label(point:Vector2)->String:
	if stage==1:
		for i in 2:
			if ownership[i]==0 and point.distance_to(points[i])<1.:return "МЕШОК · "+LABELS[i]
			if ownership[i]>0 and ownership[i]<DELIVERED and point.distance_to(bins[i])<1.:return "ЯЩИК · "+LABELS[i]
	return "ПОЧТОВЫЙ РЕЕСТР"
func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if not ready or done:return result
	if stage==1:
		for i in 2:
			if ownership[i]==0:result.append(Vector4(points[i].x,points[i].y,PICK_RADIUS,0.))
			elif ownership[i]<DELIVERED:result.append(Vector4(bins[i].x,bins[i].y,BIN_RADIUS,0.))
	else:result.append(Vector4(zone.x,zone.y,DESK_RADIUS,0.))
	return result
func _update_art()->void:
	if not is_instance_valid(desk):return
	desk.visible=ready;desk.global_position=zone+Vector2(0.,-17.);desk.texture=DESK_SEALED if done else DESK_IDLE
	note.visible=ready and stage>0;note.global_position=zone+Vector2(-80.,-63.);note.text="ОПЕЧАТАНО" if done else "ПОЧТА · %d/2"%count()
	if not authored_site:
		for i in fallback_bins.size():
			fallback_bins[i].visible=ready;fallback_bins[i].global_position=bins[i]+Vector2(0.,-24.)
			bin_surfaces[i]=bins[i]+Vector2(0.,-12.)
	for i in markers.size():
		var marker:=markers[i];var filed:=ownership[i]==DELIVERED
		marker.visible=ready and stage>0 and (ownership[i]==0 or filed)
		marker.global_position=bin_surfaces[i] if filed else points[i]
		marker.z_index=3 if filed else 2
		marker.scale=Vector2.ONE*((29. if filed else 35.)/marker.texture.get_width())
func wire_size()->int:return PACK_SIZE
func pack()->PackedByteArray:
	var b:=PackedByteArray();b.resize(PACK_SIZE)
	b[0]=stage|(128 if ready else 0);b[1]=ownership[0]|(ownership[1]<<3)
	for i in 5:
		var p:Vector2=([zone]+points+bins)[i]
		b.encode_u16(2+i*4,roundi(p.x*4.));b.encode_u16(4+i*4,roundi(p.y*4.))
	return b
func unpack(b:PackedByteArray)->void:
	if b.size()!=PACK_SIZE:return
	stage=mini(3,b[0]&127);ready=bool(b[0]&128);done=stage==3
	for i in 2:ownership[i]=mini(DELIVERED,(b[1]>>(i*3))&7)
	var coords:Array[Vector2]=[]
	for i in 5:coords.append(Vector2(b.decode_u16(2+i*4),b.decode_u16(4+i*4))*.25)
	zone=coords[0];points.assign(coords.slice(1,3));bins.assign(coords.slice(3,5))
	_update_art()
