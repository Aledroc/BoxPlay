extends Node
## Visual-only geometry and actual draw callbacks; no combat/AI actions.
const ART=preload("res://ui/objective_zone_visual.gd")
const MISSION=preload("res://world/missions/mission_world.tscn")
var n:=0
var bad:=0
var draws:=0
func ck(ok:bool,label:String)->void:
	n+=1;print("ZONE_ART ",label," = ",ok)
	if not ok:bad+=1
func _ready()->void:call_deferred("run")
func frames()->void:
	for i in 5:await get_tree().process_frame
func effective_depth(item:CanvasItem)->int:
	var total:=0
	var node:CanvasItem=item
	while is_instance_valid(node):
		total+=node.z_index
		if not node.z_as_relative:break
		node=node.get_parent() as CanvasItem
	return total

func sprite_art(root:Node)->Array[CanvasItem]:
	var out:Array[CanvasItem]=[]
	if not is_instance_valid(root):return out
	for node:Node in root.find_children("*","CanvasItem",true,false):
		if not (node is Sprite2D or node is MultiMeshInstance2D):continue
		if node.has_meta("ground_shadow") or "shadow" in str(node.name).to_lower() or "silhouette" in str(node.name).to_lower():continue
		if node.has_meta("ground_receiver") or str(node.name)=="ErodedRidgeSurface":continue
		if not node.is_visible_in_tree():continue
		out.append(node as CanvasItem)
	return out

func check_above(items:Array[CanvasItem],label:String)->bool:
	var min_depth:=100
	for node in items:min_depth=mini(min_depth,effective_depth(node))
	print("ZONE_DEPTH ",label," count=",items.size()," min=",min_depth)
	return not items.is_empty() and min_depth>=ART.OBJECT_MIN_Z and min_depth>ART.GROUND_Z

func check_depths(mission:MissionWorld)->void:
	var room:=mission.current_room as MissionStripRoom
	var categories:Dictionary={
		"jungle foliage":room._foliage_root,
		"clearing props and structures":room._props_root,
		"rice plants":room._paddies_root,
		"swamp reeds/lotus":room._marsh_root,
		"rock props":room._rocky_root,
		"shore drift/plants":room._shore_margin_root}
	var observed:Dictionary={}
	for y in range(120,MissionGenerator.MAP_HEIGHT,160):
		for x in range(120,MissionGenerator.MAP_WIDTH,160):
			observed[room.get_biome_at(Vector2(x,y))]=true
	ck(observed.size()==6,"six actual generated biomes sampled: "+str(observed.keys()))
	for label in categories:
		ck(check_above(sprite_art(categories[label]),str(label)),str(label)+" above reserved ground plane")
	var waters:=sprite_art(room._ponds_root)
	waters.append_array(sprite_art(room._rivers_root))
	ck(check_above(waters,"pond/river vegetation"),"pond/river vegetation above ground marks")
	var bridges:Array[CanvasItem]=[]
	for holder:Node in room._rivers_root.find_children("Bridge_*","Node2D",true,false):
		# The built deck and posts are polygons/mesh, not just sprite props.
		for child:Node in holder.find_children("*","CanvasItem",true,false):
			if child is Polygon2D or child is MeshInstance2D or child is Sprite2D:
				if child.is_visible_in_tree():bridges.append(child)
	ck(check_above(bridges,"actual bridge deck and posts"),"all actual bridge pieces above mark")
	var fords:Array[CanvasItem]=[]
	for pebble in room._rivers_root.find_children("FordPebble_*","Polygon2D",true,false):fords.append(pebble)
	# Fords aren't guaranteed in every seed; if present every pebble is above.
	if not fords.is_empty():ck(check_above(fords,"ford pebbles"),"ford pebbles above mark")
	var boards:Array[CanvasItem]=[]
	for holder:Node in room._marsh_root.find_children("RaisedDryBoardwalk","Node2D",true,false):
		for child in holder.find_children("*","MeshInstance2D",true,false):
			if child.is_visible_in_tree():boards.append(child)
	ck(check_above(boards,"raised boardwalk structure"),"actual boardwalk structure above mark")
	# Static objects and actors are independent of room art ownership.
	var actors:Array[CanvasItem]=[]
	for player in mission.players:
		# Inspect the actual authored body layers at their normal base z,
		# even though insertion temporarily hides/renders the body higher.
		# No game movement or firing takes place in this presentation check.
		player.z_index=0
		actors.append(player as CanvasItem)
		for node:Node in player.find_children("*","CanvasItem",true,false):
			if not (node is Sprite2D or node is AnimatedSprite2D):continue
			if node.has_meta("ground_shadow") or "shadow" in str(node.name).to_lower():continue
			actors.append(node)
	ck(actors.size()>1 and check_above(actors,"actor sprites"),"complete actors and actual art above reserved ground plane")
	var structures:Array[CanvasItem]=[]
	for node:Node in mission.entities.find_children("*","Sprite2D",true,false):
		if node.is_visible_in_tree() and not node.has_meta("ground_shadow") and "shadow" not in str(node.name).to_lower():
			structures.append(node)
	if not structures.is_empty():ck(check_above(structures,"mission entities"),"mission entity images above marks")
	# Ground receiver children at the reserved or lower depth.
	var ground_ok:=true
	var ground_count:=0
	for node:Node in room.find_children("*","CanvasItem",true,false):
		if node.has_meta("ground_receiver") or str(node.name) in ["TerrainGround","SharedTerraceEarth","ContinuousGroveFloor","ErodedRidgeSurface"]:
			ground_ok=ground_ok and effective_depth(node as CanvasItem)<=ART.GROUND_Z
			ground_count+=1
	ck(ground_count>=4 and ground_ok and room.get_index()<mission._markers.get_index(),"actual ground receivers are underneath marks, including same-depth soil")
	var cast_count:=0
	var cast_ok:=true
	for node:Node in room.find_children("*","CanvasItem",true,false):
		if node.has_meta("ground_shadow") and node.is_visible_in_tree():
			cast_count+=1;cast_ok=cast_ok and effective_depth(node as CanvasItem)>ART.GROUND_Z
	ck(cast_count>0 and cast_ok,"visible dynamic world casts cover dirt marks")
	var water_count:=0
	var water_ok:=true
	for river in room.get_rivers():
		var pts:PackedVector2Array=river.get("points",PackedVector2Array())
		if pts.is_empty():continue
		water_count+=1;water_ok=water_ok and not room.is_ground_mark_surface(room.to_global(pts[pts.size()>>1]),6.)
	for pond in room._ponds:
		water_count+=1;water_ok=water_ok and not room.is_ground_mark_surface(room.to_global(Vector2(pond.pos)),6.)
	ck(water_count>0 and water_ok,"actual river and pond surface excluded from earth painting")

func run()->void:
	var radii:=[22.,30.,32.,43.,55.,60.,70.,78.,95.,140.,165.,180.]
	var geometry:=true
	for r:float in radii:
		var g:Dictionary=ART.zone_layout(r,.73)
		geometry=geometry and g.radius==r and is_equal_approx(g.progress,.73) and g.depth<r and g.count>=8
	ck(geometry,"all representative authoritative radii unchanged; inner decoration only")
	var within:=true
	var segmented:=true
	var unique:=true
	var asymmetry:=true
	var chip_count:=0
	for r:float in radii:
		var patches:Array=ART.patch_geometry(r)
		var spans:Array[float]=[]
		var steps:Array[float]=[]
		var depths:Array[float]=[]
		var insets:Array[float]=[]
		var end:=-PI/2.
		for patch:Dictionary in patches:
			for vertex:Vector2 in patch.patch:within=within and vertex.length()<=r+.001
			for vertex:Vector2 in patch.cap:within=within and vertex.length()<=r+.001
			for vertex:Vector2 in patch.chip:within=within and vertex.length()<=r+.001
			if not patch.chip.is_empty():chip_count+=1
			segmented=segmented and patch.slot_span<patch.slot_step*.78 and patch.left>end and patch.right<patch.slot_start+patch.slot_step
			end=patch.right
			spans.append(patch.slot_span);steps.append(patch.slot_step);depths.append(patch.depth);insets.append(patch.inset)
		unique=unique and not is_equal_approx(spans[0],spans[1])
		asymmetry=asymmetry and steps.max()/steps.min()>1.65 and depths.max()/depths.min()>1.35 and insets.max()>1. and ART.patch_geometry(r,1)!=patches
	ck(within and segmented and unique,"irregular discrete dirt shapes, no full circle or widened radius")
	ck(asymmetry and chip_count>0,"asymmetric angular gaps, lengths, depths, insets and scattered chips; stable optional variant")
	# Exact geometry export for the native-project-art diagnostic.
	for r in [32.,43.,78.,95.]:
		var data:Array=[]
		for patch:Dictionary in ART.patch_geometry(r):
			var item:Dictionary={"fraction":patch.fraction,"slot_fraction":patch.slot_fraction,"variation":patch.variation}
			for key in ["patch","cap","chip"]:
				var coords:Array=[]
				for q:Vector2 in patch[key]:coords.append([q.x,q.y])
				item[key]=coords
			data.append(item)
		print("ZONE_GEOMETRY ",JSON.stringify({"radius":r,"patches":data}))

	var colors:Dictionary={}
	for id in ["jungle","clearing","rice_paddy","swamp","rocks","shore"]:colors[ART.biome_palette(id)[1]]=id
	ck(colors.size()==6,"six terrain-specific pigment palettes")

	ck(ART.zone_layout(0.,1.).is_empty() and ART.zone_layout(32.,-1.).progress==0. and ART.zone_layout(70.,2.).progress==1.,"empty regions and bounded progress")
	ck(ART.RING!=Color.WHITE and ART.PROGRESS!=Color.WHITE and ART.MAP_ACTIVE!=Color.WHITE and ART.MAP_EVAC!=Color.WHITE,"no white emission in objective palette")
	ck(ART.MAP_ACTIVE!=ART.MAP_IDLE and ART.MAP_IDLE!=ART.MAP_DONE and ART.MAP_COOP!=ART.MAP_OPTIONAL and ART.MAP_FAILED!=ART.MAP_DONE,"map states have distinct colors")
	for dims in [Vector2i(800,600),Vector2i(1280,720)]:
		var vp:=SubViewport.new();vp.size=dims;add_child(vp)
		var mission:=MISSION.instantiate() as MissionWorld
		mission.mission_seed=777 if dims.x==800 else 103
		mission.difficulty_index=3;vp.add_child(mission)
		await frames()
		mission.set_process(false);mission.set_physics_process(false)
		ck(mission._markers.z_index==ART.GROUND_Z and ART.GROUND_Z==-7 and ART.OBJECT_MIN_Z==-6 and mission._markers.get_index()>mission.current_room.get_index(),"dedicated ground slot drawn after terrain, before all object depth")

		for p in mission.players:p.set_process(false);p.set_physics_process(false)
		check_depths(mission)
		var original:=mission._collect_objective_rings().duplicate()
		mission._markers.queue_redraw()
		await frames()
		ck(mission._collect_objective_rings()==original,"%s actual marker redraw doesn't change region collection"%dims)
		mission.phase="extraction"
		mission.extraction_state="holding"
		var rings:=mission._collect_objective_rings()
		ck(rings.size()==1 and rings[0].z==140.,"%s pre-arrival 140 retained"%dims)
		mission.extraction_state="landed"
		rings=mission._collect_objective_rings()
		ck(rings.size()==1 and rings[0].z==95.,"%s landed 95 retained"%dims)
		mission._markers.queue_redraw()
		var marker:=Node2D.new();vp.add_child(marker)
		marker.draw.connect(func():
			ART.draw_world_zone(marker,Vector2(120,100),22.,.0)
			ART.draw_world_zone(marker,Vector2(230,150),78.,.7)
			ART.draw_world_zone(marker,Vector2(450,300),165.,1.,true)
			draws+=1)
		marker.queue_redraw()
		var map=mission._hud.tactical_map
		var m:=MissionHud.MissionMinimap.new();m.size=Vector2(320,320);vp.add_child(m);m.show_labels=true
		var sample:Array[Dictionary]=[
			{"pos":Vector2(400,1000),"active":true,"codename":"A"},
			{"pos":Vector2(1300,900),"done":true,"codename":"B"},
			{"pos":Vector2(2200,800),"failed":true,"codename":"C"},
			{"pos":Vector2(1600,2000),"coop":true,"codename":"D"},
			{"pos":Vector2(600,2800),"optional":true,"codename":"E"}]
		m.set_data(Vector2(3600,3600),[],sample,Vector2(3000,2700),true,[])
		await frames()
		ck(m.objective_data==sample and m.extract_pos==Vector2(3000,2700),"%s actual map state and position unchanged"%dims)
		ck(draws>0,"%s actual world marker draw callbacks run"%dims)
		vp.queue_free();await frames()
	print("ZONE_ART_RESULT ",n-bad,"/",n)
	get_tree().quit(1 if bad else 0)
