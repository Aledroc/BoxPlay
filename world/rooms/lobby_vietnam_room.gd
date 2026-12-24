class_name LobbyVietnamRoom
extends RoomBase

## Vietnam firebase camp used as the playable Boxhead lobby.
##
## The ground is one painted 2K illustration (vn13_ground.jpg) that covers
## the room exactly. Every prop of the camp is a separate sprite cut out of
## one 2K atlas (vn12_atlas.png) that was drawn from the very same picture,
## so the props and the ground share a single art style, and each prop can
## be highlighted along its own silhouette when the player comes close.
##
## The props are the places of the camp: radio console at the command post
## (north), order board (north-east), map table (east), weapons crate
## (south), firing range platform (south-east), landing zone in the middle.

const TEX_GROUND: Texture2D = preload("res://assets/lobby/vn13_ground.jpg")
const TEX_ATLAS: Texture2D = preload("res://assets/lobby/vn12_atlas.png")

const ROOM_RECT: Rect2 = Rect2(0.0, 0.0, 704.0, 544.0)

## The ground illustration is 2368x1760. It is scaled to cover the room and
## centred, so picture pixels map into room pixels through these constants.
const GROUND_SCALE: float = 0.309091
const GROUND_OFFSET := Vector2(-13.99, 0.0)

## Every prop of the camp: the atlas region it was cut from, its width on
## screen and the point where it stands on the ground.
## `pad` is a transparent margin added around the cut of a station.
## The station crops are cut exactly along the silhouette, so without that
## margin the outline shader has no room to trace the object on the sides
## where the silhouette touches the edge of its own box.
const PROPS: Array[Dictionary] = [
	{"id": "tower", "region": Rect2(184.0, 79.0, 277.0, 566.0), "width": 104.0, "pos": Vector2(165.0, 205.0)},
	{"id": "tent_green", "region": Rect2(642.0, 218.0, 525.0, 307.0), "width": 116.0, "pos": Vector2(112.0, 405.0), "pad": 16.0},
	{"id": "tent_hq", "region": Rect2(1210.0, 190.0, 519.0, 417.0), "width": 132.0, "pos": Vector2(363.0, 176.0)},
	{"id": "radio", "region": Rect2(209.0, 730.0, 253.0, 321.0), "width": 60.0, "pos": Vector2(352.0, 208.0), "pad": 16.0},
	{"id": "board", "region": Rect2(709.0, 718.0, 388.0, 376.0), "width": 78.0, "pos": Vector2(524.0, 226.0), "pad": 16.0},
	{"id": "map_table", "region": Rect2(1246.0, 732.0, 460.0, 382.0), "width": 100.0, "pos": Vector2(585.0, 295.0), "pad": 16.0},
	{"id": "weapon_crate", "region": Rect2(1880.0, 728.0, 327.0, 371.0), "width": 78.0, "pos": Vector2(213.0, 420.0), "pad": 16.0},
	{"id": "crates", "region": Rect2(240.0, 1256.0, 290.0, 359.0), "width": 80.0, "pos": Vector2(124.0, 282.0)},
	{"id": "platform", "region": Rect2(651.0, 1270.0, 511.0, 345.0), "width": 134.0, "pos": Vector2(552.0, 452.0)},
	{"id": "sandbags", "region": Rect2(1208.0, 1402.0, 530.0, 92.0), "width": 150.0, "pos": Vector2(235.0, 476.0)},
	{"id": "ammo", "region": Rect2(1838.0, 1223.0, 409.0, 426.0), "width": 56.0, "pos": Vector2(650.0, 394.0)}
]

## Solid props, in room coordinates: they block movement so the player walks
## around the camp instead of through it.
const BLOCKERS: Array[Dictionary] = [
	{"name": "Watchtower", "pos": Vector2(165.0, 190.0), "size": Vector2(84.0, 60.0)},
	{"name": "SquadTent", "pos": Vector2(112.0, 372.0), "size": Vector2(92.0, 58.0)},
	{"name": "CommandTent", "pos": Vector2(363.0, 142.0), "size": Vector2(108.0, 62.0)},
	{"name": "RadioTable", "pos": Vector2(352.0, 192.0), "size": Vector2(50.0, 30.0)},
	{"name": "OrderBoard", "pos": Vector2(524.0, 201.0), "size": Vector2(70.0, 36.0)},
	{"name": "MapTable", "pos": Vector2(585.0, 266.0), "size": Vector2(84.0, 54.0)},
	{"name": "WeaponsCrate", "pos": Vector2(213.0, 394.0), "size": Vector2(64.0, 50.0)},
	{"name": "SupplyCrates", "pos": Vector2(124.0, 254.0), "size": Vector2(65.0, 47.0)},
	{"name": "AmmoBoxes", "pos": Vector2(650.0, 370.0), "size": Vector2(48.0, 48.0)},
	{"name": "SandbagWall", "pos": Vector2(235.0, 458.0), "size": Vector2(140.0, 30.0)}
]


func _ready() -> void:
	room_size = ROOM_RECT.size
	room_visual_bounds = ROOM_RECT
	super._ready()
	_build_camp_scene()
	_build_collision_perimeter()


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
	ground.z_index = -3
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
	_build_props(props_root)
	_build_small_decor(props_root)
	var ambience:=AmbientSoundscape.new()
	add_child(ambience)
	ambience.configure("jungle",true)
	var fire:=EnvironmentFire.new()
	fire.name="Campfire"
	fire.campfire=true
	fire.fire_size=11.0
	fire.position=Vector2(310,443)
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
		_contact_shadow(props_root,base_pos,width)
		props_root.add_child(spr)


# Only the equipment that belongs in this clearing, not an array of city
# blocks. The actual helicopter remains at mission landing/extraction.
const SMALL_DECOR:Array[Dictionary]=[
	{"id":"jeep", "asset":"jeep", "p":Vector2(579,126),"w":86.,"block":Vector2(69,32),"offset":Vector2(0,-18)},
	{"id":"fuel", "asset":"fuel_drum", "p":Vector2(78,285),"w":24.,"block":Vector2(22,20),"offset":Vector2(0,-9)},
	{"id":"fire_bench_near", "asset":"bench", "p":Vector2(287,478),"w":47.,"block":Vector2(41,15),"offset":Vector2(0,-6)},
	{"id":"fire_bench_far", "asset":"bench", "p":Vector2(320,400),"w":47.,"block":Vector2(41,15),"offset":Vector2(0,-6)}
]
func _contact_shadow(root:Node2D,p:Vector2,w:float)->void:
	var shadow:=Sprite2D.new()
	shadow.texture=load("res://assets/lobby/decor/contact_shadow.svg") as Texture2D
	if not shadow.texture:
		shadow.free()
		return
	shadow.position=p+Vector2(0,-2)
	shadow.scale=Vector2(w*.86/180.,w*.19/58.)
	shadow.z_index=-1
	root.add_child(shadow)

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
		_contact_shadow(root,d.p,float(d.w))
		root.add_child(sprite)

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

	for blocker in BLOCKERS:
		_add_blocker(str(blocker["name"]), blocker["pos"] as Vector2, blocker["size"] as Vector2)
	for d in SMALL_DECOR:
		_add_blocker("Decor_"+str(d.id),Vector2(d.p)+Vector2(d.offset),Vector2(d.block))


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
	forest.position=Vector2(-368,-248)
	forest.z_index=-1
	root.add_child(forest)
