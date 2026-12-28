class_name LobbyVietnamRoom
extends RoomBase

## Compact asymmetrical Vietnam firebase, separate painted ground, authored
## station sprites and walkable collision-safe yards. The winding laterite
## lane is the organizing element; there is no central helipad plaza.
const TEX_GROUND:Texture2D=preload("res://assets/lobby/vn14_laterite_camp_wide.jpg")
const TEX_ATLAS:Texture2D=preload("res://assets/lobby/vn12_reference_props.png")
const ROOM_RECT:=Rect2(0.,0.,704.,544.)
## The approved 1448x1086 center is retained at the same scale; the
## continuous 1936x1086 illustration adds 244px of new jungle each side.
const GROUND_SCALE:float=544.0/1086.0
const GROUND_OFFSET:=Vector2((704.0-1936.0*GROUND_SCALE)*.5,0.)
const MATTE_SHADER:Shader=preload("res://assets/lobby/decor/camp_prop_matte.gdshader")
const FOREST_SHADER:Shader=preload("res://assets/lobby/decor/forest_edge_palette.gdshader")
var _matte:ShaderMaterial
var darkness:float=0.0
var _lobby_day_elapsed:=0.0
var _host_phase_seen:=false
var _ambient_light:CanvasModulate
var _ambient_level:=-1.0
var _camp_ambience:AmbientSoundscape
const CAMP_NPC_DATA:=preload("res://scripts/camp_npc_data.gd")
const CAMP_NPC_ACTOR:=preload("res://world/rooms/camp_npc_actor.gd")
var camp_npcs:Dictionary={}

func _build_camp_npcs(root:Node2D)->void:
	for id in CAMP_NPC_DATA.ACTORS:
		var npc:=CAMP_NPC_ACTOR.new();root.add_child(npc)
		if npc.setup(id,CAMP_NPC_DATA.ACTORS[id]):camp_npcs[id]=npc
		else:npc.queue_free()

func near_camp_npc(world_pos:Vector2,max_distance:float=32.)->String:
	var best:="";var distance:=max_distance
	for id in camp_npcs:
		var a:Node2D=camp_npcs[id]
		if not is_instance_valid(a):continue
		var d:=a.global_position.distance_to(world_pos)
		if d<distance:best=id;distance=d
	return best

# Small, shared, audio-only surface image derived from the exact authored
# camp painting. No new terrain, blockers or movement/navigation changes.
static var _step_surface_image:Image

## The station crops are cut exactly along the silhouette, so without that
## margin the outline shader has no room to trace the object on the sides
## where the silhouette touches the edge of its own box.
const PROPS:Array[Dictionary]=[
	# North-west HQ: the clearing is broad enough for one larger canvas
	# command tent, a radio position at its entrance, and the watchtower.
	{"id":"tower", "region":Rect2(91,22,200,375), "width":78., "pos":Vector2(101,188)},
	{"id":"tent_hq", "region":Rect2(718,89,349,296), "width":154., "pos":Vector2(221,159)},
	{"id":"radio", "region":Rect2(82,445,226,267), "width":64., "pos":Vector2(221,211), "pad":16.},
	# The upper right is a supply apron set back from the winding lane.
	{"id":"tent_supply", "region":Rect2(1107,128,298,231), "width":113., "pos":Vector2(493,125)},
	{"id":"crates", "region":Rect2(55,775,276,256), "width":72., "pos":Vector2(558,153)},
	# Briefing station in its own worn patch on the east side of the road.
	{"id":"board", "region":Rect2(419,436,258,284), "width":67., "pos":Vector2(480,235)},
	{"id":"map_table", "region":Rect2(747,457,293,263), "width":102., "pos":Vector2(559,277), "pad":16.},
	# Southwest quarter: outfit station and armory shelter on the grass.
	{"id":"tent_green", "region":Rect2(386,129,294,227), "width":125., "pos":Vector2(123,383), "pad":16.},
	{"id":"weapon_crate", "region":Rect2(1129,452,242,263), "width":90., "pos":Vector2(225,390), "pad":16.},
	# Training yard is now in the large southeast dirt apron.
	{"id":"platform", "region":Rect2(386,797,316,218), "width":149., "pos":Vector2(521,420)},
	{"id":"ammo", "region":Rect2(1108,763,286,279), "width":63., "pos":Vector2(621,377)},
	{"id":"sandbags", "region":Rect2(732,867,336,96), "width":147., "pos":Vector2(521,447)}
]

# Physical footprints follow the actual new prop positions, not roof tops.
const BLOCKERS:Array[Dictionary]=[
	{"name":"Watchtower", "pos":Vector2(101,175), "size":Vector2(62,43)},
	{"name":"CommandTent", "pos":Vector2(221,125), "size":Vector2(127,62)},
	{"name":"RadioTable", "pos":Vector2(221,194), "size":Vector2(52,30)},
	{"name":"QuartermasterTent", "pos":Vector2(493,99), "size":Vector2(92,50)},
	{"name":"SupplyCrates", "pos":Vector2(558,132), "size":Vector2(59,43)},
	{"name":"OrderBoard", "pos":Vector2(480,212), "size":Vector2(61,33)},
	{"name":"MapTable", "pos":Vector2(559,250), "size":Vector2(84,51)},
	{"name":"SquadTent", "pos":Vector2(123,351), "size":Vector2(105,59)},
	{"name":"WeaponsCrate", "pos":Vector2(225,360), "size":Vector2(72,52)},
	{"name":"AmmoBoxes", "pos":Vector2(621,354), "size":Vector2(52,43)},
	{"name":"SandbagWall", "pos":Vector2(521,433), "size":Vector2(136,29)}
]

# Irregular edge footprints are fitted to the visible dark vegetation. Each
# is a real rectangle in Walls, so navigation, spawn clearance and LAN all
# use the same obstacles. Preserve the wide central lane and all yards.
const JUNGLE_EDGE:Array[Dictionary]=[
	{"name":"NorthCanopy", "pos":Vector2(340,22), "size":Vector2(680,44)},
	{"name":"NorthWestCanopy", "pos":Vector2(55,57), "size":Vector2(110,48)},
	{"name":"NorthMiddlePalms", "pos":Vector2(383,69), "size":Vector2(105,98)},
	{"name":"NorthEastCanopy", "pos":Vector2(614,46), "size":Vector2(130,45)},
	{"name":"WestPalms", "pos":Vector2(23,143), "size":Vector2(46,195)},
	{"name":"WestThicket", "pos":Vector2(41,267), "size":Vector2(82,86)},
	{"name":"WestLowCanopy", "pos":Vector2(21,420), "size":Vector2(42,95)},
	{"name":"EastPalms", "pos":Vector2(680,236), "size":Vector2(48,180)},
	{"name":"EastLowerCanopy", "pos":Vector2(666,420), "size":Vector2(76,120)},
	{"name":"SouthCanopy", "pos":Vector2(460,499), "size":Vector2(460,90)},
	{"name":"SouthWestCanopy", "pos":Vector2(197,513), "size":Vector2(100,62)}
]


func _ready() -> void:
	room_size = ROOM_RECT.size
	room_visual_bounds = ROOM_RECT
	super._ready()
	add_to_group("mission_atmosphere")
	add_to_group("footstep_surface_provider")
	_build_camp_scene()
	_build_collision_perimeter()


func footstep_surface_at(world_pos:Vector2)->String:
	var local:=to_local(world_pos)
	if not ROOM_RECT.has_point(local):return "gravel"
	# The grass is olive, the compacted laterite ochre. A tiny low-pass
	# sample follows the curved painted lane and irregular yard edges
	# instead of audible rectangle approximations or random rock flecks.
	if _step_surface_image==null:
		var image:=TEX_GROUND.get_image()
		if image==null or image.is_empty():return "gravel"
		if image.is_compressed() and image.decompress()!=OK:return "gravel"
		image.resize(256,144,Image.INTERPOLATE_LANCZOS)
		_step_surface_image=image
	var uv:Vector2=(local-GROUND_OFFSET)/(GROUND_SCALE*Vector2(TEX_GROUND.get_size()))
	var center:=Vector2i(uv*Vector2(_step_surface_image.get_size()))
	var tint:=Color(0,0,0,0)
	for y in range(-1,2):
		for x in range(-1,2):
			var p:=center+Vector2i(x,y)
			p.x=clampi(p.x,0,_step_surface_image.get_width()-1)
			p.y=clampi(p.y,0,_step_surface_image.get_height()-1)
			tint+=_step_surface_image.get_pixelv(p)
	tint/=9.
	return "gravel" if tint.r-tint.g>.065 and tint.r>tint.g*1.13 else "grass"


func _process(delta:float)->void:
	if is_instance_valid(_ambient_light):set_lobby_day_elapsed(_lobby_day_elapsed+delta)

func get_lobby_day_elapsed()->float:
	return _lobby_day_elapsed

func accept_host_day_phase(elapsed:float)->void:
	var first:=not _host_phase_seen
	_host_phase_seen=true
	if first or absf(DayNightCycle.difference(elapsed,_lobby_day_elapsed))>DayNightCycle.HOST_PHASE_TOLERANCE:
		set_lobby_day_elapsed(elapsed,first)

var _local_interior_lighting:=false
func set_local_interior_lighting(value:bool)->void:
	_local_interior_lighting=value
	# Local presentation only: retain actual synced outdoor phase and
	# darkness so one guest never changes another player's environment.
	if is_instance_valid(_ambient_light):
		_ambient_light.color=Color.WHITE if value else Color.WHITE.lerp(Color(.50,.59,.80),darkness)
	if is_instance_valid(_camp_ambience):_camp_ambience.set_process(not value)
	for child in _camp_ambience.get_children() if is_instance_valid(_camp_ambience) else []:
		if child is AudioStreamPlayer and value:child.stream_paused=true

func add_blue_oyster_exterior()->void:
	var tent:=pieces.get_node_or_null("Prop_tent_supply") as Sprite2D if pieces else null
	if not tent or tent.has_node("BlueOysterEntranceBadge"):return
	var sign_art:=load("res://assets/lobby/blue_oyster_runtime/entrance_sign.svg") as Texture2D
	if not sign_art:return
	var badge:=Sprite2D.new();badge.name="BlueOysterEntranceBadge"
	badge.texture=sign_art;badge.centered=true
	badge.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var original_scale:=maxf(.001,tent.scale.x)
	badge.scale=Vector2.ONE*(44./float(sign_art.get_width())/original_scale)
	badge.position=Vector2(-30.,-46.5)/original_scale
	badge.rotation=.105
	badge.z_index=1
	tent.add_child(badge)
	tent.set_meta("blue_oyster_entrance",true)

func set_lobby_day_elapsed(elapsed:float,force:bool=false)->void:
	_lobby_day_elapsed=DayNightCycle.phase(elapsed)
	var next_darkness:=DayNightCycle.darkness_at(_lobby_day_elapsed)
	var changed:=absf(_ambient_level-next_darkness)>.002
	darkness=next_darkness
	if is_instance_valid(_ambient_light) and (changed or force):
		_ambient_level=darkness
		_ambient_light.color=Color.WHITE if _local_interior_lighting else Color.WHITE.lerp(Color(.50,.59,.80),darkness)
		if is_instance_valid(_camp_ambience):_camp_ambience.set_darkness(darkness)
	GameGroundShadow.apply_phase(get_tree(),_lobby_day_elapsed,force,0.)

func get_room_bounds() -> Rect2:
	return ROOM_RECT


func get_playable_bounds() -> Rect2:
	return ROOM_RECT


func _build_monolithic_border() -> void:
	# Override RoomBase concrete slab so the lobby shows the painted camp.
	pass


## The painted ground carries the terrain and the jungle border; the props are
## placed on top of it, each standing on its own patch of ground.
func _build_camp_scene() -> void:
	if has_node("CampGround"):
		return
	var ground := Node2D.new()
	ground.name = "CampGround"
	# The far boot is drawn at -5 inside the actor (+1): -4 in world space.
	# Keep the opaque terrain below every articulated layer and ground cast.
	ground.z_index = -12
	add_child(ground)
	move_child(ground, 0)

	var ground_spr := Sprite2D.new()
	ground_spr.name = "GroundIllustration"
	ground_spr.texture = TEX_GROUND
	ground_spr.centered = false
	ground_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ground_spr.scale = Vector2(GROUND_SCALE, GROUND_SCALE)
	ground_spr.position = GROUND_OFFSET
	var blend:=ShaderMaterial.new()
	blend.shader=load("res://assets/lobby/decor/ground_fade.gdshader") as Shader
	ground_spr.material=blend
	ground.add_child(ground_spr)
	_build_outer_forest(ground)

	var props_root: Node2D = pieces if pieces else self
	if pieces:
		pieces.z_index = 0
		pieces.y_sort_enabled = true
	_matte=ShaderMaterial.new();_matte.shader=MATTE_SHADER
	_build_props(props_root)
	_build_small_decor(props_root)
	_build_camp_npcs(props_root)
	_build_boundary_vegetation(props_root)
	# The camp starts a full daytime half, then follows the gradual 5/5
	# cycle. Its native occluders work at night when
	# the operative's existing ChestFlashlight finds this atmosphere.
	_ambient_light=CanvasModulate.new();_ambient_light.name="CampAmbientLight";add_child(_ambient_light)
	_camp_ambience=AmbientSoundscape.new();add_child(_camp_ambience)
	_camp_ambience.configure("jungle",true)
	set_lobby_day_elapsed(_lobby_day_elapsed,true)
	var fire:=EnvironmentFire.new()
	fire.name="Campfire"
	fire.campfire=true
	fire.fire_size=10.0
	fire.position=Vector2(241,266)
	add_child(fire)


func _build_props(props_root: Node2D) -> void:
	for spec in PROPS:
		var content: Rect2 = spec["region"]
		var pad: float = float(spec.get("pad", 0.0))
		# The transparent margin around the cut gives the outline shader room
		# to draw the contour on every side of the silhouette.
		var region := Rect2(
			content.position - Vector2(pad, pad),
			content.size + Vector2(pad, pad) * 2.0
		)
		var width: float = spec["width"]
		var base_pos: Vector2 = spec["pos"]
		var sc := width / maxf(1.0, content.size.x)

		var spr := Sprite2D.new()
		spr.name = "Prop_%s" % str(spec["id"])
		spr.texture = TEX_ATLAS
		spr.region_enabled = true
		spr.region_rect = region
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spr.scale = Vector2(sc, sc)
		spr.offset = Vector2(0.0, -content.size.y * 0.5)
		spr.position = base_pos
		spr.material=_matte
		# Build the projected shadow from the pavilion, before adding its badge.
		if spec["id"]=="tent_supply":
			var canvas:Texture2D=preload("res://assets/lobby/blue_oyster_runtime/pavilion.svg")
			spr.region_enabled=false
			spr.texture=canvas
			spr.material=null
			spr.offset=Vector2(0,-canvas.get_height()*.5)
			spr.scale=Vector2.ONE*width/canvas.get_width()
		props_root.add_child(spr)
		_attach_lobby_ground_shadow(props_root,spr,str(spec["id"]))


# Only the equipment that belongs in this clearing, not an array of city
# blocks. The actual helicopter remains at mission landing/extraction.
const SMALL_DECOR:Array[Dictionary]=[
	{"id":"signal_mast", "asset":"radio_mast_v2", "p":Vector2(310,162),"w":46.,"block":Vector2(36,24),"offset":Vector2(0,-12)},
	{"id":"jeep", "asset":"jeep", "p":Vector2(630,146),"w":83.,"block":Vector2(66,31),"offset":Vector2(0,-18)},
	{"id":"fire_bench_near", "asset":"bench", "p":Vector2(213,247),"w":45.,"block":Vector2(40,15),"offset":Vector2(0,-6)},
	{"id":"fire_bench_far", "asset":"bench", "p":Vector2(275,273),"w":45.,"block":Vector2(40,15),"offset":Vector2(0,-6)}
]
func _build_small_decor(root:Node2D)->void:
	for d in SMALL_DECOR:
		var tex:=load("res://assets/lobby/decor/%s.svg"%str(d.asset)) as Texture2D
		if not tex:continue
		var sprite:=Sprite2D.new()
		sprite.name="Decor_"+str(d.id)
		sprite.texture=tex
		sprite.position=d.p
		sprite.scale=Vector2.ONE*float(d.w)/float(tex.get_width())
		sprite.offset=Vector2(0,-tex.get_height()*.5)
		sprite.material=_matte
		root.add_child(sprite)
		_attach_lobby_ground_shadow(root,sprite,str(d.asset))

## The jungle edge of the painting is the border of the playable area.
func _build_collision_perimeter() -> void:
	if not walls:
		return
	for c in walls.get_children():
		c.queue_free()

	var segments: Array[Dictionary] = [
		{"name": "NorthJungleWall", "pos": Vector2(352.0, 14.0), "size": Vector2(704.0, 36.0)},
		{"name": "SouthJungleWall", "pos": Vector2(352.0, 530.0), "size": Vector2(704.0, 36.0)},
		{"name": "WestJungleWall", "pos": Vector2(12.0, 272.0), "size": Vector2(34.0, 544.0)},
		{"name": "EastJungleWall", "pos": Vector2(694.0, 272.0), "size": Vector2(34.0, 544.0)}
	]
	for seg in segments:
		_add_blocker(str(seg["name"]), seg["pos"] as Vector2, seg["size"] as Vector2)
	for edge in JUNGLE_EDGE:
		_add_blocker(str(edge.name),edge.pos,edge.size)

	for blocker in BLOCKERS:
		_add_blocker(str(blocker["name"]), blocker["pos"] as Vector2, blocker["size"] as Vector2)
	for d in SMALL_DECOR:
		_add_blocker("Decor_"+str(d.id),Vector2(d.p)+Vector2(d.offset),Vector2(d.block))
	for id in CAMP_NPC_DATA.ACTORS:
		var data:Dictionary=CAMP_NPC_DATA.ACTORS[id]
		if not data.seated:_add_blocker("CampNPC_"+str(id),Vector2(data.position),Vector2(12.,9.))
	for i in BORDER_PLANTS.size():
		var plant:Dictionary=BORDER_PLANTS[i];var size:=_boundary_footprint(plant)
		_add_blocker("BorderPlant_%02d"%i,Vector2(plant.p)+Vector2(0,-size.y*.25),size)


func _add_blocker(blocker_name: String, center: Vector2, size: Vector2) -> void:
	if not walls:
		return
	var col := CollisionShape2D.new()
	col.name = blocker_name
	col.position = center
	var rect := RectangleShape2D.new()
	rect.size = size
	col.shape = rect
	walls.add_child(col)



## Native perimeter foliage, continuing the original clearing out into the
## jungle. An irregular transparent cutout preserves the paths, original
## field, collision layout and objects without a hard rectangular edge.
func _build_outer_forest(root:Node2D)->void:
	var forest:=Sprite2D.new()
	forest.name="OuterForest"
	forest.texture=load("res://assets/lobby/decor/forest_perimeter.svg") as Texture2D
	forest.centered=false
	forest.position=Vector2(-477,-327)
	forest.scale=Vector2.ONE*1.15
	forest.z_index=-1
	var palette:=ShaderMaterial.new();palette.shader=FOREST_SHADER
	forest.material=palette
	root.add_child(forest)


# Sparse, deliberately clustered real vegetation beyond the camp edges.
# Plants sit in world space with separate bases, occluders and contact casts;
# the recessed backdrop only fills the distant dark canopy. No mirroring or
# uniform repeated rows. Heights are relative to the 46px operative.
const BORDER_PLANTS:Array[Dictionary]=[
	# A few independent low understory silhouettes integrate into the newly
	# painted dense canopy. No repeated wall of oversized palm cutouts.
	{"kind":"fern","p":Vector2(-66,177),"w":41.,"flip":false},
	{"kind":"bamboo","p":Vector2(-31,243),"w":46.,"flip":true},
	{"kind":"bush","p":Vector2(-80,346),"w":53.,"flip":false},
	{"kind":"fern","p":Vector2(-8,408),"w":38.,"flip":true},
	{"kind":"palm","p":Vector2(-117,514),"w":78.,"flip":false},
	{"kind":"fern","p":Vector2(760,159),"w":39.,"flip":true},
	{"kind":"bush","p":Vector2(721,241),"w":48.,"flip":false},
	{"kind":"bamboo","p":Vector2(802,331),"w":49.,"flip":false},
	{"kind":"fern","p":Vector2(695,417),"w":37.,"flip":true},
	{"kind":"palm","p":Vector2(809,516),"w":76.,"flip":true}
]
func _boundary_texture(kind:String)->Texture2D:
	return load("res://assets/missions/foliage/approved_%s.png"%kind) as Texture2D

func _build_boundary_vegetation(parent:Node2D)->void:
	var root:=Node2D.new();root.name="BoundaryVegetation";root.y_sort_enabled=true;parent.add_child(root)
	var palette:=ShaderMaterial.new();palette.shader=FOREST_SHADER;palette.set_shader_parameter("foreground",1.0)
	for i in BORDER_PLANTS.size():
		var d:Dictionary=BORDER_PLANTS[i];var tex:=_boundary_texture(str(d.kind))
		if not tex:continue
		var spr:=Sprite2D.new();spr.name="Plant_%02d"%i;spr.texture=tex;spr.position=d.p
		spr.scale=Vector2.ONE*float(d.w)/float(tex.get_width());spr.offset=Vector2(0,-tex.get_height()*.5)
		spr.flip_h=bool(d.flip);spr.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;spr.material=palette
		root.add_child(spr)
		_attach_lobby_ground_shadow(root,spr,"bamboo_clump" if d.kind=="bamboo" else str(d.kind))

func _boundary_footprint(d:Dictionary)->Vector2:
	var w:=float(d.w)
	return Vector2(w*.22,w*.14) if d.kind=="palm" else Vector2(w*.67,w*.29)


# Keep the real alpha silhouette and shorten its directional projection
# in the compact camp. No permanent footprint blockers or black ovals.
func _attach_lobby_ground_shadow(root:Node2D,spr:Sprite2D,kind:String)->void:
	var shadow:=GameGroundShadow.attach(root,spr,kind,-3)
	var cast:=shadow.get("cast") as Polygon2D
	if not cast:return
	cast.set_meta("cast_profile",float(cast.get_meta("cast_profile",.25))*.47)
	cast.set_meta("shadow_day_alpha",float(cast.get_meta("shadow_day_alpha",.2))*.63)
	cast.set_meta("compact_lobby_projection",true)
	GameGroundShadow.refresh_cast(cast)
