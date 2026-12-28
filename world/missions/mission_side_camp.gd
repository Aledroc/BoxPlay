extends RefCounted
## Fictional optional infestation; independent from all mandatory stations.
const NESTS: Array[Texture2D]=[preload("res://assets/missions/nest_crown.svg"),preload("res://assets/missions/nest_pods.svg"),preload("res://assets/missions/nest_roots.svg")]
const HUSK:=preload("res://assets/missions/side_camp_husk.svg")
const HUT:=preload("res://assets/missions/foliage/approved_hut.png")
const EARTH:=preload("res://assets/missions/side_camp_earth.svg")
const LOG:=preload("res://assets/missions/foliage/approved_log.png")
const PARCEL:=preload("res://assets/missions/side_cache_parcel.svg")
const GAME_HITS:=3
const CAMP_RANGE:=280.0
# Finite optional lull for the fictional roaming wave director only.
# Existing NPCs, objective queues and every other region stay active.
const REST_DURATION:=35.0
const REST_RADIUS:=320.0
const REST_LAMP:=preload("res://assets/missions/support_lantern_checked.svg")
var rest_remaining:=0.
var rest_lamp:Sprite2D

var world:Node
var id:=""
var title:=""
var bonus_xp:=0
var zone:=Vector2.ZERO
var points:Array[Vector2]=[]
var remaining:Array[int]=[]
var growths:Array[Sprite2D]=[]
var artwork:Array[Texture2D]=[]
var hut:Sprite2D
var seen_hits:Dictionary={}
var done:=false
var state:Dictionary={}
# Local map selection only; not part of task progress or snapshots.
var _route_index:=-1

func setup(owner:Node,entry:Dictionary)->void:
	world=owner;id=str(entry.id);title=str(entry.title);bonus_xp=int(entry.bonus_xp);zone=Vector2(entry.pos)
	# Small fictional abandoned rest site. Distinct growth silhouettes and
	# fallen husks are composed with the approved native village hut.
	var site:Dictionary=world.plan.get("mission_side_sites",{}).get(int(entry.index),{})
	var authored:Array=site.get("parcel_points",[])
	var has_site:bool=authored.size()==3 and authored.all(func(point):return world.is_spawn_pos_walkable(Vector2(point)))
	if not has_site:
		var soil:=Sprite2D.new();soil.texture=EARTH;soil.position=zone+Vector2(0,15);soil.scale=Vector2.ONE*(265./EARTH.get_width());soil.z_index=0;world.add_child(soil)
		hut=_sprite(HUT,zone+Vector2(-1,-39.),106.)
		hut.modulate=Color(.85,.82,.72)
		_sprite(LOG,zone+Vector2(-91.,-23.),57.)
		_sprite(PARCEL,zone+Vector2(67.,-26.),24.)
	var choice:=posmod(int(entry.get("index",0)),3)
	var offsets:Array[Vector2]=[Vector2(-76.,36.),Vector2(78.,12.),Vector2(22.,88.)]
	for i in offsets.size():
		var pos:=Vector2(authored[i]) if has_site else zone+offsets[i]
		points.append(pos);remaining.append(GAME_HITS)
		artwork.append(NESTS[posmod(i+choice,3)])
		growths.append(_sprite(artwork.back(),pos,66. if i<2 else 78.))
	rest_lamp=_sprite(REST_LAMP,zone+Vector2(-10.,42.),30.)
	_update_art()

func _sprite(tex:Texture2D,point:Vector2,width:float)->Sprite2D:
	var sprite:=Sprite2D.new();sprite.texture=tex;sprite.scale=Vector2.ONE*(width/tex.get_width());sprite.position=point;sprite.z_index=2
	world.add_child(sprite);GameGroundShadow.attach(sprite,sprite,"samples",-2)
	return sprite

# Each existing simulated game projectile can mark one growth once.
# This is a purely abstract objective counter, not a weapon model.
func tick(delta:float)->void:
	if world._is_lan_client():return
	if done:
		if rest_remaining>0.:
			rest_remaining=maxf(0.,rest_remaining-delta)
			if not rest_available():_update_art()
		return
	if not world._any_player_near_pos(zone,CAMP_RANGE):return
	var active_hits:Dictionary={}
	if is_instance_valid(world.projectiles):
		for item in world.projectiles.get_children():
			if not item is ProjectileBase or item.is_queued_for_deletion():continue
			var token:int=item.get_instance_id();active_hits[token]=true
			if seen_hits.has(token):continue
			for i in points.size():
				if remaining[i]>0 and item.global_position.distance_to(points[i])<=30.:
					seen_hits[token]=true;mark_growth(i);break
	for token in seen_hits.keys():
		if not active_hits.has(token):seen_hits.erase(token)

func mark_growth(index:int)->void:
	if done or index<0 or index>=remaining.size() or remaining[index]<=0:return
	remaining[index]-=1
	if remaining[index]==0:world._notify("ОЧАГ ПОГАС · %d/%d"%[count(),points.size()])
	if count()==remaining.size():
		done=true;rest_remaining=REST_DURATION;seen_hits.clear();world._notify("ПРИВАЛ ОЧИЩЕН · ПЕРЕДЫШКА %dс · +%d XP"%[ceili(REST_DURATION),bonus_xp])
	_update_art()

func rest_available()->bool:return done and rest_remaining>0.
func benefit_description()->String:return "35с передышки у привала"
func rest_seconds()->int:return ceili(rest_remaining) if rest_available() else 0
func contains_rest_position(point:Vector2)->bool:
	return rest_available() and point.distance_squared_to(zone)<=REST_RADIUS*REST_RADIUS

func _update_art()->void:
	if is_instance_valid(rest_lamp):rest_lamp.visible=rest_available()
	if growths.size()!=remaining.size():return
	for i in growths.size():
		var sprite:=growths[i]
		if not is_instance_valid(sprite):continue
		if remaining[i]<=0:
			sprite.texture=HUSK;sprite.scale=Vector2.ONE*(64./HUSK.get_width());sprite.modulate=Color.WHITE
		else:
			sprite.texture=artwork[i];sprite.scale=Vector2.ONE*((66. if i<2 else 78.)/artwork[i].get_width())
			sprite.modulate=Color.WHITE.lerp(Color("#887a58"),float(GAME_HITS-remaining[i])/float(GAME_HITS)*.5)

func count()->int:
	return remaining.count(0)
func progress()->float:
	if remaining.is_empty():return 0.
	var sum:=0
	for left in remaining:sum+=GAME_HITS-left
	return float(sum)/float(remaining.size()*GAME_HITS)
func status()->String:
	return "ПЕРЕДЫШКА %dс"%rest_seconds() if rest_available() else ("ГОТОВО" if done else "%d/%d ОЧАГОВ"%[count(),points.size()])
func pin()->Vector2:
	return zone

# Keep the distant camp landmark and mission cues unchanged. At the
# site, route to an unfinished prop rather than the empty camp centre.
func map_guidance(observer:Vector2)->Dictionary:
	if rest_available():return {"pos":zone,"codename":"ПЕРЕДЫШКА %dс"%rest_seconds()}
	if done or observer.distance_to(zone)>CAMP_RANGE:
		_route_index=-1
		return {"pos":zone,"codename":map_label()}
	var best:=-1
	var distance:=INF
	for i in points.size():
		if remaining[i]<=0:continue
		var candidate:=observer.distance_to(points[i])
		if candidate<distance:
			distance=candidate;best=i
	if best<0:return {"pos":zone,"codename":map_label()}
	if _route_index>=0 and _route_index<points.size() and remaining[_route_index]>0 and observer.distance_to(points[_route_index])<=distance+12.:
		best=_route_index
	_route_index=best
	return {"pos":points[best],"codename":"ОЧАГ ПРИВАЛА"}

func rings()->Array[Vector4]:
	var result:Array[Vector4]=[]
	if done:return result
	for i in points.size():
		if remaining[i]>0:result.append(Vector4(points[i].x,points[i].y,34.,float(GAME_HITS-remaining[i])/GAME_HITS))
	return result
func map_label()->String:return "ПРИВАЛ"
func ring_label(_point:Vector2)->String:return "ОЧАГ"
func wire_size()->int:return 3
func pack()->PackedByteArray:
	var record:=PackedByteArray(remaining)
	if not record.is_empty():
		# Three objective counters already use two bits each. Encode the
		# integer countdown in the remaining six bits of the first byte.
		record[0]=(int(record[0])&3)|(clampi(rest_seconds(),0,ceili(REST_DURATION))<<2)
	return record
func unpack(record:PackedByteArray)->void:
	if record.size()!=remaining.size():return
	for i in record.size():remaining[i]=clampi(int(record[i])&3,0,GAME_HITS)
	done=count()==remaining.size()
	rest_remaining=float(clampi(int(record[0])>>2,0,ceili(REST_DURATION))) if done else 0.
	_update_art()
