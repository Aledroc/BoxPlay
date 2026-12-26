class_name BlueOysterRoom
extends Node2D
# A separate spatial instance in the same LAN hub. No separate SceneTree,
# no duplicate player nodes, no shared warp and no game state of its own.
const ROOT := "res://assets/lobby/blue_oyster_proposal/"
const INDEX := ROOT+"anchors.json"
const RIG := preload("res://world/rooms/blue_oyster_npc_rig.gd")
const ORIGIN := Vector2(4096,4096)
const CAMP_ENTRY := Vector2(469,150)
const CAMP_EXIT_SPOTS := [Vector2(469,151),Vector2(504,153),Vector2(469,176),Vector2(442,155),Vector2(506,177),Vector2(437,181)]
const DOOR_RADIUS := 29.0
const FLOOR_SIZE := Vector2(232,177)
const INDOOR_BOUNDS := Rect2(-185,-79,425,291)
const DOOR := Vector2(-25.0,150.5) # 138,163 = approved mat
const JUKEBOX_AXES:=Vector2(216.,24.)
const JUKEBOX_APPROACH:=Vector2(168.,108.)
const JUKEBOX_RADIUS:=24.
# Native social guests have separate positions; they never occupy the four
# multiplayer seats or participate in the host's seat mask.
const STORY_NPCS:Dictionary={
	"mai_lan":{"skin":"oyster_ripple","name":"Ripple","axes":Vector2(66.,169.),"dir":1,"sitting":false},
	"filing":{"skin":"oyster_filing","name":"Filing","axes":Vector2(205.,166.),"dir":1,"sitting":true},
	"seam":{"skin":"oyster_seam","name":"Seam","axes":Vector2(33.,107.),"dir":3,"sitting":false}
}
const STORY_TALK_RADIUS:=38.
const INDOOR_COLOR := Color(.060,.079,.075,1)
# First four are proven pairwise-separated reserved arrival points,
# independent of network arrival order. The remainder are fallback.
const SPAWN_AXES := [Vector2(90,150),Vector2(123,115),Vector2(168,155),Vector2(89,122),Vector2(101,143),Vector2(144,144),Vector2(130,152),Vector2(153,119)]
var anchors:Dictionary={}
var draw_anchors:Array[Dictionary]=[]
var collider:StaticBody2D
var solids:Array[PackedVector2Array]=[]
var npc_rigs:Array[Node2D]=[]
var seat_measurements:Array[Dictionary]=[]
var player_seats:Array[Dictionary]=[]
const WALK_CELL:=6.
var _door_reachable:Dictionary={}
const CHAIR_SCALE:=.72
const CHAIR_SEAT_HEIGHT:=16.6*CHAIR_SCALE
const STOOL_SEAT_HEIGHT:=20.7
const STOOL_FOOTREST_HEIGHT:=5.0
# Measured projected centroid of the actual authored seat top polygon,
# in world units after the existing .72 chair-art scale. Correct the chair
# artwork anchor, not the seated character or its limbs.
const CHAIR_SEAT_CENTERS:Dictionary={1:Vector2(0.,-CHAIR_SEAT_HEIGHT),3:Vector2(0.,-CHAIR_SEAT_HEIGHT),5:Vector2(0.,-CHAIR_SEAT_HEIGHT),7:Vector2(0.,-CHAIR_SEAT_HEIGHT)}
static func chair_anchor_correction(direction:int)->Vector2:
	return Vector2(0.,-CHAIR_SEAT_HEIGHT)-Vector2(CHAIR_SEAT_CENTERS.get(direction,Vector2(0.,-CHAIR_SEAT_HEIGHT)))
var room_ready:=false

class DecorativeNPC extends Node2D:
	var is_dead := false

static func iso(x:float,y:float,z:float=0.)->Vector2:
	return Vector2(x-y,(x+y)*.5-z)

static func logical_at(local:Vector2)->Vector2:
	return Vector2(local.y+local.x*.5,local.y-local.x*.5)

func contains_world(p:Vector2)->bool:
	return INDOOR_BOUNDS.grow(12.).has_point(p-global_position)

func world_bounds()->Rect2:
	return Rect2(global_position+INDOOR_BOUNDS.position,INDOOR_BOUNDS.size)

func _ready()->void:
	name="BlueOysterInterior"
	position=ORIGIN
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	if not parsed is Dictionary:
		push_error("Blue Oyster art index unavailable")
		return
	anchors=parsed
	collider=StaticBody2D.new();collider.name="InteriorWallsAndFurniture";collider.collision_layer=1;collider.collision_mask=0;add_child(collider)
	_build_shell()
	_build_furniture()
	_build_walkable_floor()
	_build_lamps()
	room_ready=true

func _sprite(key:String,local:Vector2,scale_value:float=1.,parent_node:Node2D=null,layer:int=0)->Sprite2D:
	if not anchors.has(key):
		push_error("Missing Blue Oyster prop "+key)
		return null
	var info:Dictionary=anchors[key]
	var tex:=load(ROOT+str(info.file)) as Texture2D
	if not tex:return null
	var sprite:=Sprite2D.new();sprite.name=key;sprite.texture=tex;sprite.centered=false
	sprite.offset=-Vector2(float(info.pixel_anchor[0]),float(info.pixel_anchor[1]))
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale=Vector2.ONE*scale_value
	# Universal HiDPI SVG density support (keeps exact world anchor and bounds).
	var bounds_w := maxf(1.0, float(info.draw_bounds[2]) - float(info.draw_bounds[0]))
	var density := float(tex.get_width()) / bounds_w
	if density > 1.05:
		sprite.scale /= density
		sprite.offset *= density
	sprite.position=local
	sprite.z_index=layer
	sprite.modulate=Color(0.88, 0.87, 0.82)
	var parent := parent_node if parent_node else self
	parent.add_child(sprite)
	return sprite

func _decor(key:String,x:float,y:float,z:float=0.,scale_value:float=1.,layer:int=-70)->Sprite2D:
	return _sprite(key,iso(x,y,z),scale_value,null,layer)

func _group(name_value:String,foot:Vector2)->Node2D:
	var node:=Node2D.new();node.name=name_value;node.position=foot;add_child(node)
	draw_anchors.append({"node":node,"depth":foot.y})
	return node

func _item(node:Node2D,key:String,x:float,y:float,z:float=0.,scale_value:float=1.,layer:int=0)->Sprite2D:
	return _sprite(key,iso(x,y,z)-node.position,scale_value,node,layer)

func _box_vertices(x:float,y:float,rx:float,ry:float)->PackedVector2Array:
	return PackedVector2Array([iso(x-rx,y-ry),iso(x+rx,y-ry),iso(x+rx,y+ry),iso(x-rx,y+ry)])

func _solid(vertices:PackedVector2Array)->void:
	var shape:=ConvexPolygonShape2D.new();shape.points=vertices
	var c:=CollisionShape2D.new();c.shape=shape;collider.add_child(c)
	solids.append(vertices)

func _box_collision(x:float,y:float,rx:float,ry:float)->void:
	_solid(_box_vertices(x,y,rx,ry))

func _edge(a:Vector2,b:Vector2)->void:
	var direction:=b-a
	var c:=CollisionShape2D.new()
	var shape:=RectangleShape2D.new();shape.size=Vector2(direction.length()+4.,4.)
	c.position=(a+b)*.5;c.rotation=direction.angle();c.shape=shape;collider.add_child(c)

func _build_shell()->void:
	_decor("floorboards",0,0,0,1.,-110)
	for i in range(3):_decor("canvas_patched_west" if i==1 else "canvas_wall_west",0,i*59.,0.,1.,-95)
	for i in range(4):_decor("canvas_patched_north" if i==2 else "canvas_wall_north",i*58.,0.,0.,1.,-94)
	for y in [0.,59.,118.,177.]:_decor("bamboo_post",0.,y,0.,1.,-93)
	for x in [58.,116.,174.,232.]:_decor("bamboo_post",x,0.,0.,1.,-93)
	for i in range(4):_decor("north_rolled_fly",i*58.,0,0.,1.,-92)
	for i in range(3):_decor("west_rolled_fly",0.,i*59.,0.,1.,-92)
	_decor("ridge_canvas",0.,0.,0.,1.,-91)
	_decor("tied_entrance_flap",0.,173.,0.,1.,-90)
	_decor("tied_entrance_flap",228.,1.,0.,1.,-90)
	_decor("oyster_sign",100.,2.6,33.,1.03,-89)
	_decor("bottle_shelf",34.,6.,20.,.99,-88)
	_decor("crew_photographs",186.,3.8,21.,1.,-88)
	_decor("darts_board",2.4,106.,28.,1.07,-88)
	_decor("chalk_tally",2.,135.,31.,.82,-88)
	_decor("field_pendant",24.,35.5,41.4,1.,-86)
	_decor("lantern_hook",154.,2.7,37.,1.,-88)
	_decor("hurricane_lamp",154.,11.3,22.,.90,-86)
	var cord:=Line2D.new();cord.name="PendantCord";cord.width=.9;cord.default_color=Color("#545848")
	cord.points=PackedVector2Array([iso(2,41,57.3),iso(11,39,55.8),iso(21,35.6,58.8),iso(24,35.5,53.8)])
	cord.z_index=-87;add_child(cord)
	_decor("rush_mat",138.,163.,0.,1.,-87)
	var points:=PackedVector2Array([iso(0,0),iso(232,0),iso(232,177),iso(0,177)])
	for i in range(points.size()):_edge(points[i],points[(i+1)%points.size()])

func _build_furniture()->void:
	for spec in [[11.,30.,.91],[15.,49.,.8]]:
		var unit:=_group("Cask",iso(spec[0]+5.,spec[1]+5.))
		_item(unit,"cask",spec[0],spec[1],0.,spec[2]);_box_collision(spec[0],spec[1],5.,5.)
	# Counter is a long isometric prop. Sort it at the nearest projected
	# left/front edge rather than its midpoint: the two left stools have
	# smaller world Y than the midpoint even though they are in front.
	# All artwork and collision coordinates remain in their original places;
	# the bartender behind the counter still sorts below this edge.
	var bar:=_group("BoatCounter",iso(21.,74.))
	_item(bar,"counter",96.,60.)
	_item(bar,"draft_taps",38.,55.,32.2,1.08,1)
	_item(bar,"beer_mug_amber",40.8,60.,32.3,1.,2)
	_item(bar,"names_ledger",75.,57.,32.3,.77,1)
	_item(bar,"enamel_mug",79.5,65.,32.3,1.,2)
	_item(bar,"bar_towel",96.,74.,28.2,1.1,2)
	_item(bar,"beer_mug_tidal",118.,61.,32.3,1.,2)
	_item(bar,"beer_mug_amber",156.,68.,32.3,1.,2)
	_item(bar,"hurricane_lamp",137.,56.,32.3,1.,2)
	_item(bar,"beer_mug_tidal",145.,58.,32.3,.93,2)
	_item(bar,"beer_amberdelta",171.,58.,32.3,.91,2)
	_item(bar,"beer_lowtide",165.5,56.2,32.3,.93,2)
	_solid(PackedVector2Array([iso(24,47),iso(162,47),iso(174,56),iso(173,70),iso(161,74),iso(21,74),iso(17,63)]))
	_add_npc("BartenderPreview","oyster_counter",2,64.,23.,false)
	for x in [34.,70.,106.,144.]:
		var stool:=_group("PlayerStool",iso(x,91.)+Vector2(0,-1.))
		_item(stool,"stool",x,91.)
		_box_collision(x,91.,4.7,4.7)
	var game:=_group("DraughtsTable",iso(35.,155.))
	_item(game,"game_table",35.,142.)
	_item(game,"draughts_board",35.,142.,20.05,.95,1)
	_box_collision(35.,142.,12.8,11.8)
	_add_player_chair("LoungeChair",5,61.,142.)
	_add_player_chair("LoungeNorthChair",3,35.,116.)
	# Shift the archive table downward in the isometric image. A wide
	# connected aisle now reaches the far right corner (jukebox).
	var archive:=_group("ArchiveTable",iso(210.,144.))
	_item(archive,"archive_table",210.,130.)
	_item(archive,"names_ledger",207.,130.,20.2,1.05,1)
	_item(archive,"hurricane_lamp",219.,123.,20.2,.83,2)
	_item(archive,"beer_mug_amber",221.,135.,20.2,.86,2)
	_box_collision(210.,130.,15.4,12.5)
	_add_player_chair("ArchiveSouthChair",3,210.,104.)
	_add_player_chair("ArchiveWestChair",1,183.,130.)
	# Four table seats retain indices 0..3. The four existing stools are
	# additional independent playable places, not duplicate furniture.
	for x in [34.,70.,106.,144.]:
		player_seats.append({"position":iso(x,91.),"direction":7,"kind":"counter","height":STOOL_SEAT_HEIGHT,"footrest":STOOL_FOOTREST_HEIGHT})
	var jukebox:=_group("Jukebox",iso(JUKEBOX_AXES.x,JUKEBOX_AXES.y))
	var radio_art:=Sprite2D.new()
	radio_art.texture=preload("res://assets/lobby/blue_oyster_runtime/jukebox.svg")
	radio_art.centered=false
	radio_art.offset=Vector2(-45.,-112.)
	radio_art.scale=Vector2.ONE*.42
	radio_art.modulate=Color(.86,.85,.77)
	jukebox.add_child(radio_art)
	_box_collision(JUKEBOX_AXES.x,JUKEBOX_AXES.y,7.5,6.)
	for id in STORY_NPCS:
		var rec:Dictionary=STORY_NPCS[id]
		var axes:Vector2=rec.axes
		if rec.sitting:
			var foot:=iso(axes.x,axes.y)
			var chair:=_group(str(rec.name)+"StoryChair",foot+Vector2(0,-1.))
			_chair_sprite(chair,int(rec.dir),false,foot)
		_add_npc(str(rec.name),str(rec.skin),int(rec.dir),axes.x,axes.y,bool(rec.sitting))

func _chair_sprite(parent_node:Node2D,direction:int,back:bool,at:Vector2)->void:
	var path:="res://assets/lobby/blue_oyster_runtime/field_chair_%d_%s.svg"%[direction,"backrest" if back else "base"]
	var tex:=load(path) as Texture2D
	if not tex:return
	var spr:=Sprite2D.new();spr.name="ChairBack" if back else "ChairBase"
	spr.texture=tex;spr.centered=false;spr.offset=Vector2(-20.,-47.);spr.scale=Vector2.ONE*CHAIR_SCALE
	var density := tex.get_width()/40.
	spr.scale /= density
	spr.offset *= density
	spr.position=at-parent_node.position+chair_anchor_correction(direction);spr.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	spr.modulate=Color(.74,.77,.76);spr.z_index=1 if back else 0;parent_node.add_child(spr)

func _add_player_chair(n:String,d:int,x:float,y:float)->void:
	var foot:=iso(x,y)
	var chair:=_group(n+"Chair",foot+Vector2(0,-1.))
	_chair_sprite(chair,d,false,foot)
	player_seats.append({"position":foot,"direction":d,"kind":"table","height":CHAIR_SEAT_HEIGHT,"footrest":0.})
	_box_collision(x,y,5.3,5.3)
	if d in [5,7]:
		# Rear camera: backrest plus physically nearer rear legs and
		# side crossbar. Far legs and actual seat remain behind actor.
		var fabric_mask:=_group(n+"ChairBackrest",foot+Vector2(0,3.8))
		_chair_sprite(fabric_mask,d,true,foot)

const SEATED_VISUAL:=preload("res://assets/characters/lobby_seated_visual.gd")
func _align_seated_pose(rig:Node2D,npc:Node2D,direction:int)->void:
	seat_measurements.append(SEATED_VISUAL.apply(rig,npc,direction))

# Tiny indoor contact tint directly at the two measured soles. It is not
# an occluder, cast shadow, or extra floor light blocker.
func add_seated_sole_contacts(npc:Node2D,measurement:Dictionary)->void:
	for pt:Vector2 in measurement.sole_contacts:
		var sp:=Sprite2D.new();sp.name="SoleContact"
		sp.texture=load("res://assets/lobby/blue_oyster_runtime/seated_sole_contact.svg")
		sp.centered=true;sp.scale=Vector2.ONE*.72;sp.z_index=-28
		npc.add_child(sp);sp.global_position=pt+Vector2(0.,-.08)

func _add_npc(n:String,skin:String,direction:int,x:float,y:float,sitting:bool)->void:
	var npc:=DecorativeNPC.new();npc.name=n;npc.position=iso(x,y);add_child(npc)
	var visual:=Node2D.new();npc.add_child(visual)
	var rig:=RIG.new();visual.add_child(rig)
	if not rig.configure_social(skin):return
	var facing:=Vector2.from_angle(float(direction)*PI/4.)
	rig.update_pose(direction,facing,Vector2.ZERO,false,false,.035,Color(.84,.86,.84))
	rig.fix_elbow_layers()
	if sitting:
		_align_seated_pose(rig,npc,direction)
		add_seated_sole_contacts(npc,seat_measurements.back())
	draw_anchors.append({"node":npc,"depth":npc.position.y+2. if sitting else npc.position.y})
	npc_rigs.append(rig)
	_box_collision(x,y,5.5,5.5)

func _build_lamps()->void:
	var colors:=Gradient.new()
	colors.offsets=PackedFloat32Array([0.,.26,.62,1.])
	colors.colors=PackedColorArray([Color(1.,.96,.79,.64),Color(1.,.91,.73,.43),Color(1.,.77,.48,.16),Color(1.,.70,.40,0.)])
	var tex:=GradientTexture2D.new();tex.width=128;tex.height=128;tex.fill=GradientTexture2D.FILL_RADIAL;tex.fill_from=Vector2(.5,.5);tex.fill_to=Vector2(.5,0.);tex.gradient=colors
	for spec in [[iso(24,35.5,42.6),65.,.53],[iso(137,56,39.3),60.,.60],[iso(154,11.3,28.3),46.,.48],[iso(219,123,25.9),48.,.50]]:
		var l:=PointLight2D.new();l.texture=tex;l.texture_scale=float(spec[1])/64.;l.position=spec[0]
		l.color=Color(1.,.78,.47);l.energy=float(spec[2]);l.shadow_enabled=false
		l.range_z_min=-200;l.range_z_max=2048;add_child(l)

func _distance_to_polygon(pt:Vector2,poly:PackedVector2Array)->float:
	if Geometry2D.is_point_in_polygon(pt,poly):return 0.
	var nearest:=INF
	for i in range(poly.size()):
		nearest=minf(nearest,pt.distance_to(Geometry2D.get_closest_point_to_segment(pt,poly[i],poly[(i+1)%poly.size()])))
	return nearest

func is_clear_local(pt:Vector2,radius:float=12.8)->bool:
	var boundary:=PackedVector2Array([iso(0,0),iso(232,0),iso(232,177),iso(0,177)])
	if not Geometry2D.is_point_in_polygon(pt,boundary):return false
	for i in range(4):
		if pt.distance_to(Geometry2D.get_closest_point_to_segment(pt,boundary[i],boundary[(i+1)%4]))<radius+2.:return false
	for poly in solids:
		if _distance_to_polygon(pt,poly)<radius:return false
	return true

func _arrival_clear(point:Vector2,player:Node2D,players:Array)->bool:
	if not is_clear_local(point):return false
	var candidate:=global_position+point
	for p in players:
		if p!=player and is_instance_valid(p) and p.global_position.distance_to(candidate)<27.5:return false
	return true

func find_entry_slot(player:Node2D,players:Array)->Vector2:
	for off in range(SPAWN_AXES.size()):
		# Prefer the immutable one-to-one arrival allotment for slots 1..4.
		# If someone walked across it, use the actual free-space fallback.
		var i:=posmod(int(player.get("player_index"))-1+off,SPAWN_AXES.size())
		var axes:Vector2=SPAWN_AXES[i]
		var point:=iso(axes.x,axes.y)
		if _arrival_clear(point,player,players):return global_position+point
	# A player may intentionally stand on another arrival pad: search the
	# central aisle, nearest to mat first, avoiding all real colliders.
	var extra:Array[Vector2]=[]
	for x in range(80,177,6):
		for y in range(105,166,6):
			var point:=iso(x,y)
			if _arrival_clear(point,player,players):extra.append(point)
	if not extra.is_empty():
		extra.sort_custom(func(a:Vector2,b:Vector2)->bool:return a.distance_squared_to(DOOR)<b.distance_squared_to(DOOR))
		return global_position+extra[0]
	return Vector2(INF,INF)

func seat_world(index:int)->Vector2:
	return global_position+Vector2(player_seats[index].position) if index>=0 and index<player_seats.size() else Vector2(INF,INF)

func seat_direction(index:int)->int:
	return int(player_seats[index].direction) if index>=0 and index<player_seats.size() else -1

func is_counter_seat(index:int)->bool:
	return index>=0 and index<player_seats.size() and player_seats[index].get("kind","")=="counter"

func seat_height(index:int)->float:
	return float(player_seats[index].get("height",CHAIR_SEAT_HEIGHT)) if index>=0 and index<player_seats.size() else CHAIR_SEAT_HEIGHT

func seat_footrest(index:int)->float:
	return float(player_seats[index].get("footrest",0.)) if index>=0 and index<player_seats.size() else 0.


# Interaction is outside the solid cabinet, on a door-connected floor cell.
func near_jukebox(player:Node2D)->bool:
	return is_instance_valid(player) and contains_world(player.global_position) and player.global_position.distance_to(global_position+JUKEBOX_APPROACH)<=JUKEBOX_RADIUS

func story_npc_world(id:String)->Vector2:
	if not STORY_NPCS.has(id):return Vector2(INF,INF)
	var axes:Vector2=STORY_NPCS[id].axes
	return global_position+iso(axes.x,axes.y)

func near_story_npc(player:Node2D)->String:
	if not is_instance_valid(player) or not contains_world(player.global_position):return ""
	var chosen:=""
	var best:=STORY_TALK_RADIUS
	for id in STORY_NPCS:
		var dist:=player.global_position.distance_to(story_npc_world(id))
		if dist<=best:best=dist;chosen=id
	return chosen

func nearest_open_seat(player:Node2D,players:Array,radius:float=32.)->int:
	var chosen:=-1;var best:=radius*radius
	for i in range(player_seats.size()):
		var busy:=false
		for p in players:
			if is_instance_valid(p) and p!=player and int(p.get_meta("lobby_bar_seat",-1))==i:busy=true;break
		if busy:continue
		var ds:=player.global_position.distance_squared_to(seat_world(i))
		if ds<=best:best=ds;chosen=i
	return chosen

# Static local accessibility from the real door. This prevents a visually
# empty but isolated pocket between furniture from becoming a stand point.
# Once per room; no navigation recomputation per physics frame.
func _build_walkable_floor()->void:
	_door_reachable.clear()
	var start:=Vector2i(round(DOOR.x/WALK_CELL),round(DOOR.y/WALK_CELL))
	var queue:Array[Vector2i]=[start];_door_reachable[start]=true
	var cursor:=0
	while cursor<queue.size():
		var q:=queue[cursor];cursor+=1
		for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var cell:Vector2i=q+offset
			if _door_reachable.has(cell) or not is_clear_local(Vector2(cell)*WALK_CELL):continue
			_door_reachable[cell]=true;queue.append(cell)

func seat_release_point(player:Node2D,players:Array,index:int)->Vector2:
	if index<0 or index>=player_seats.size():return Vector2(INF,INF)
	var local:=Vector2(player_seats[index].position)
	var face:=SEATED_VISUAL.facing_for(seat_direction(index))
	var possible:Array[Dictionary]=[]
	for cell in _door_reachable:
		var candidate:=Vector2(cell)*WALK_CELL;var delta:=candidate-local;var distance:=delta.length()
		if distance<17. or distance>49. or not _arrival_clear(candidate,player,players):continue
		# Prefer the closest connected side/rear approach, but never a
		# narrow isolated pocket. Search a little farther if guests block it.
		var overlap_penalty:=30. if candidate.distance_to(DOOR)<=DOOR_RADIUS or (candidate.distance_to(JUKEBOX_APPROACH)<=JUKEBOX_RADIUS and distance>26.) else 0.
		possible.append({"pos":candidate,"rank":distance+maxf(0.,face.dot(delta.normalized()))*6.+overlap_penalty})
	if possible.is_empty():return Vector2(INF,INF)
	possible.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.rank)<float(b.rank))
	return global_position+Vector2(possible[0].pos)

func update_depth(players:Array)->void:
	var items:Array[Dictionary]=draw_anchors.duplicate()
	for p in players:
		if is_instance_valid(p) and contains_world(p.global_position):
			items.append({"node":p,"depth":p.global_position.y-global_position.y+(2. if int(p.get_meta("lobby_bar_seat",-1))>=0 else 0.)})
	items.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		if is_equal_approx(float(a.depth),float(b.depth)):return a.node.get_instance_id()<b.node.get_instance_id()
		return float(a.depth)<float(b.depth))
	for i in range(items.size()):
		var node:Node2D=items[i].node
		node.z_index=24+i*24
