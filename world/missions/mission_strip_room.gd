class_name MissionStripRoom
extends RoomBase

const MissionChunksScript = preload("res://world/missions/mission_chunks.gd")
const RiverGenerator = preload("res://world/missions/river_generator.gd")
const FoliageScatter = preload("res://world/missions/foliage_scatter.gd")
const AtmosphereLayerScript = preload("res://world/missions/atmosphere_layer.gd")

## Huge 6x6 modular Vietnam operation sector (4800 x 4800 px, Helldivers 1 style).
## Assembles 36 cells from 24 seamless hand-drawn 1024x1024 Vietnam tiles
## (rivers, marsh, trenches, jungle bands, rock ridges, logs, ruins, huts,
## craters, paddy fields), attaches accurate physics colliders for every
## placed tile, carves obstacles out of the NavigationPolygon so zombies weave
## around logs/trees/rocks, and draws the landing (H) and extraction (E) pads.

var landing_pos: Vector2 = Vector2(400.0, 400.0)
var extract_pos: Vector2 = Vector2(4400.0, 4400.0)
var _biome: String = "jungle"
var _mission_seed: int = 12345
var _noise_data: Dictionary = {}
var _chunk_grid: Array = []
var _sector_tex: String = ""
var _chunk_colliders: Array = []
var _props: Array = []
var _dirt_patches: Array = []
var _trails: Array = []
var _site_trails:Array=[]
var _foot_trails:Array=[]
var _ecology_plan:Dictionary={}
var _wildlife
var _groundcover_count:=0
var _fringe_count:=0
var _fringe_trees:=0
const Ecology:=preload("res://world/missions/field_ecology.gd")
var _site_terraces:Array=[]
var _water_bodies: Array = []
var _ponds: Array = []
var _rice_paddies:Array=[]
var _marsh_districts:Array=[]
var _marsh_root:MarshDistricts
var _rocky_districts:Array=[]
var _rocky_root:RockyDistricts
const HighGround := preload("res://world/missions/high_ground.gd")
var _plateaus: Array = []
var _heights: Node2D
var _shore_margins:Array=[]
var _shore_margin_root:RiverMargins
var _paddies_root:RicePaddyFields
var _jungle_massifs:Array=[]
var _jungle_root:JungleThickets
var _forest_hazards:ForestHazards
const FOLIAGE_VARIANTS:=preload("res://world/missions/foliage_variants.gd")
var _foliage_gate_indices:Dictionary={}
var _foliage_first_indices:Dictionary={}
var _foliage_meshes:Dictionary={}
var _cleared_foliage:Dictionary={}
var _last_brush_audio_msec:=-1000
var _dense_foliage_count:int=0
var _loose_tree_nav:Array[Dictionary]=[]
var _near_tree_grid:Dictionary={}
var _tree_draw_records:Dictionary={}
var _front_trees:Dictionary={}
var _tree_front:Node2D
var _tree_update_timer:=0.
var _rivers: Array = []
var _trenches: Array = []
var _clearings: Array = []
const PROP_VIS_CELL := 512.0
var _prop_vis_cells: Dictionary = {}
var _prop_vis_groups: Dictionary = {}
var _prop_vis_timer: float = 0.0
var _prop_vis_last_cam: Vector2 = Vector2(INF, INF)
var _chunks_root: Node2D = null
var _ponds_root: Node2D = null
var _rivers_root: Node2D = null
var _foliage_root: Node2D = null
var _foliage_count: int = 0
var _atmosphere: AtmosphereLayer = null
var _rain_enabled: bool = false
var _fog_enabled:bool=false
var _sky_cloudiness:=0.0
var _last_shadow_phase:=-1.0
var _props_root: Node2D = null
var _canopy_entries: Array = []
var _colliders_root: Node2D = null
var _pads_root: Node2D = null
var _tex_cache: Dictionary = {}
var _moon_level:float=-1
const REACTIVE_CELL:=96.0
var _reaction_grid:Dictionary={}
# Four immutable cosmetic reaction states per byte. The procedural layout
# signature ensures a differing map can never recolor an unrelated object.
var _reaction_entries:Array[Dictionary]=[]
var _reaction_packet:=PackedByteArray()
var _reaction_layout_signature:=0
var _reaction_has_changes:=false
var _airlift_materials:Array[ShaderMaterial]=[]
var _wind_materials:Array[ShaderMaterial]=[]
var _shore_airlift_mat:ShaderMaterial
var _last_airlift_center:=Vector2.INF
var _last_airlift_amount:=-1.0
var _last_wind_dir:=Vector2.INF
var _last_wind_strength:=-1.0
var _last_wind_phase:=-1.0
const REACTION_HEADER:=8
const MAX_FIRE_SPREAD_CLUSTERS:=6
var _fire_spread_clusters:Array[Dictionary]=[]

func set_airlift_wind(center:Vector2,amount:float)->void:
	if center==_last_airlift_center and amount==_last_airlift_amount:return
	_last_airlift_center=center;_last_airlift_amount=amount
	for mat in _airlift_materials:
		if is_instance_valid(mat):
			if mat.get_shader_parameter("airlift_center")!=center:
				mat.set_shader_parameter("airlift_center",center)
			if mat.get_shader_parameter("airlift_strength")!=amount:
				mat.set_shader_parameter("airlift_strength",amount)

func _register_reactive(p:Vector2,e:Dictionary)->void:
	var has_sprite:=e.has("sprite")
	if has_sprite and e["sprite"] is Sprite2D:
		var spr:Sprite2D=e["sprite"]
		if spr.material==null:
			if not is_instance_valid(_shore_airlift_mat):
				_shore_airlift_mat=ShaderMaterial.new();_shore_airlift_mat.shader=preload("res://world/missions/foliage_sway.gdshader")
				_shore_airlift_mat.set_shader_parameter("sway_strength",1.2)
				_airlift_materials.append(_shore_airlift_mat)
				_wind_materials.append(_shore_airlift_mat)
			spr.material=_shore_airlift_mat
		elif spr.material is ShaderMaterial and spr.material.shader==GameGroundShadow.ILLUSTRATION_LIGHT and not _airlift_materials.has(spr.material):
			_airlift_materials.append(spr.material)
	var cell:=Vector2i(floori(p.x/REACTIVE_CELL),floori(p.y/REACTIVE_CELL))
	var rid:=_reaction_entries.size()
	e["pos"]=p
	e["rid"]=rid
	_reaction_entries.append(e)
	if _reaction_packet.size()<REACTION_HEADER:_reaction_packet.resize(REACTION_HEADER)
	if (rid & 3)==0:_reaction_packet.append(0)
	var shape_tag:=1 if has_sprite else 0
	_reaction_layout_signature=int((_reaction_layout_signature*16777619) ^ (roundi(p.x*4.)+(roundi(p.y*4.)<<16)+(shape_tag<<30)))&0x7fffffff
	if _reaction_grid.has(cell):
		(_reaction_grid[cell] as Array).append(e)
	else:
		_reaction_grid[cell]=[e]

# Reaction states are permanent until the room is rebuilt. Keep their IDs
# for network snapshots, but retire already changed entries from spatial
# queries. Compact in registration order after each query, never during it.
func _compact_reaction_cell(cell:Vector2i)->void:
	var bucket:Array=_reaction_grid.get(cell,[])
	var write:=0
	for entry in bucket:
		if bool(entry.get("damaged",false)):continue
		bucket[write]=entry
		write+=1
	if write==0:_reaction_grid.erase(cell)
	else:bucket.resize(write)

func react_vegetation(world_pos:Vector2,radius:float,reaction:String,allow_spread:bool=true)->void:
	var nm:=get_node_or_null("/root/NetworkManager")
	if nm and nm.is_client():return
	if reaction not in ["fire","poison"] or not world_pos.is_finite() or not is_finite(radius) or radius<=0.:return
	var p:=to_local(world_pos)
	var lo:=Vector2i(floori((p.x-radius)/REACTIVE_CELL),floori((p.y-radius)/REACTIVE_CELL))
	var hi:=Vector2i(floori((p.x+radius)/REACTIVE_CELL),floori((p.y+radius)/REACTIVE_CELL))
	var ignited_any:=false
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			var cell:=Vector2i(x,y)
			var changed:=false
			for e in _reaction_grid.get(cell,[]):
				if bool(e.get("damaged",false)) or p.distance_squared_to(e["pos"])>radius*radius:continue
				var state:=1 if reaction=="fire" else 2
				if state==1 and is_instance_valid(e.get("sprite")) and get_tree().get_node_count_in_group("burning_vegetation")>=16:state=3
				_apply_reactive_presentation(e,state)
				var id:=int(e.rid);var byte:=REACTION_HEADER+(id>>2);var shift:=(id&3)*2
				_reaction_packet[byte]=int(_reaction_packet[byte])|(state<<shift)
				_reaction_has_changes=true
				ignited_any=true;changed=true
			if changed:_compact_reaction_cell(cell)
	if reaction=="fire" and allow_spread and ignited_any and _fire_spread_clusters.size()<MAX_FIRE_SPREAD_CLUSTERS:
		var merged:=false
		for c in _fire_spread_clusters:
			if (c["origin"] as Vector2).distance_to(p)<64.0:
				merged=true
				break
		if not merged:
			_fire_spread_clusters.append({
				"origin":p,
				"max_radius":clampf(radius+140.0,165.0,230.0),
				"steps_left":2,
				"timer":randf_range(0.35,0.65),
				"props_budget":5,
				"grass_budget":12,
			})

func _apply_reactive_presentation(e:Dictionary,state:int)->void:
	e["damaged"]=true
	var prop:=e.get("sprite") as Sprite2D
	if is_instance_valid(prop):
		if state==1 and get_tree().get_node_count_in_group("burning_vegetation")<16:
			var fire:=EnvironmentFire.new()
			fire.target_sprite=prop
			fire.fire_size=24.0 if bool(e.get("palm",false)) else 14.0
			fire.burn_duration=9.5
			fire.smolder_duration=12.0
			fire.position=e["pos"]
			fire.add_to_group("burning_vegetation")
			add_child(fire)
		else:prop.modulate=Color(.40,.39,.27,prop.modulate.a)
	else:
		var mm:=e.get("multimesh") as MultiMesh
		if mm and not _cleared_foliage.has("%d:%d"%[mm.get_instance_id(),int(e["index"])]):
			var id:="%d:%d"%[mm.get_instance_id(),int(e["index"])]
			var tint:=Color(.40,.35,.22,.85) if state==2 else Color(.27,.24,.18,.84)
			if _front_trees.has(id):
				_tree_draw_records[id].base=tint
				_front_trees[id].modulate=Color(tint.r,tint.g,tint.b,tint.a*.48)
			else:mm.set_instance_color(int(e["index"]),tint)
			if state==1 and is_inside_tree():
				var patches:=get_tree().get_nodes_in_group("burning_grass_patch")
				if patches.size()<10:
					var pos:Vector2=e["pos"]
					var too_close:=false
					for gp in patches:
						if is_instance_valid(gp) and gp is Node2D and (gp as Node2D).position.distance_squared_to(pos)<42.0*42.0:
							too_close=true
							break
					if not too_close:
						var gfire:=EnvironmentFire.new()
						gfire.ground_patch=true
						gfire.fire_size=10.5
						gfire.burn_duration=5.5
						gfire.smolder_duration=9.0
						gfire.position=pos
						gfire.add_to_group("burning_grass_patch")
						add_child(gfire)

func get_reaction_packet()->PackedByteArray:
	if not _reaction_has_changes or _reaction_packet.size()<REACTION_HEADER:return PackedByteArray()
	_reaction_packet.encode_u32(0,_reaction_entries.size())
	_reaction_packet.encode_u32(4,_reaction_layout_signature)
	return _reaction_packet

func apply_reaction_packet(packet:PackedByteArray)->void:
	if packet.size()<REACTION_HEADER or packet.size()!=_reaction_packet.size():return
	if packet.decode_u32(0)!=_reaction_entries.size() or packet.decode_u32(4)!=_reaction_layout_signature:return
	if packet==_reaction_packet:return
	# Compare bytes in native packed arrays; only changed 2-bit entries
	# invoke sprite/instance updates, never reanimate previously changed plants.
	var changed_cells:Dictionary={}
	for i in range(REACTION_HEADER,packet.size()):
		if packet[i]==_reaction_packet[i]:continue
		for j in 4:
			var id:=(i-REACTION_HEADER)*4+j
			if id>=_reaction_entries.size():break
			var s:=(int(packet[i])>>(j*2))&3
			var previous:=(int(_reaction_packet[i])>>(j*2))&3
			if s!=0 and s!=previous:
				var entry:=_reaction_entries[id]
				_apply_reactive_presentation(entry,s)
				var p:Vector2=entry.pos
				changed_cells[Vector2i(floori(p.x/REACTIVE_CELL),floori(p.y/REACTIVE_CELL))]=true
	for cell:Vector2i in changed_cells:_compact_reaction_cell(cell)
	_reaction_packet=packet;_reaction_has_changes=true



func _ready() -> void:
	y_sort_enabled = true
	room_size = Vector2(MissionGenerator.MAP_WIDTH, MissionGenerator.MAP_HEIGHT)
	room_visual_bounds = Rect2(0.0, 0.0, MissionGenerator.MAP_WIDTH, MissionGenerator.MAP_HEIGHT)
	super._ready()
	add_to_group("environment_reactive_room")
	add_to_group("footstep_surface_provider")
	if background:
		background.visible = false
	_build_collision_perimeter()
	if not _chunk_grid.is_empty():
		_rebuild_all_from_plan()
	else:
		_build_navigation()


## Applies the generated 6x6 chunk plan, biome tint, colliders, pads and navmesh.
func configure_from_plan(plan: Dictionary) -> void:
	_blood_height_cache.clear()
	_biome = str(plan.get("biome", "jungle"))
	_mission_seed = int(plan.get("seed", plan.get("mission_seed", 12345)))
	var passed_noise = plan.get("noise_data", null)
	if passed_noise is Dictionary and not passed_noise.is_empty():
		_noise_data = passed_noise
	else:
		_noise_data = MapNoise.generate(_mission_seed, 256)
	var lp = plan.get("landing_pos", null)
	if lp is Vector2:
		landing_pos = lp
	var ep = plan.get("extract_pos", null)
	if ep is Vector2:
		extract_pos = ep
	_chunk_grid = plan.get("chunk_grid", [])
	_sector_tex = str(plan.get("sector_tex", ""))
	_chunk_colliders = plan.get("chunk_colliders", [])
	_props = plan.get("props", [])
	_dirt_patches = plan.get("dirt_patches", [])
	_trails = plan.get("trails", [])
	_site_trails=plan.get("site_trails",[])
	_foot_trails=plan.get("foot_trails",[])
	_ecology_plan=plan
	_site_terraces=plan.get("site_terraces",[])
	_water_bodies = plan.get("water_bodies", [])
	_ponds = plan.get("ponds", [])
	_rice_paddies=plan.get("rice_paddies",[])
	_marsh_districts=plan.get("marsh_districts",[])
	_rocky_districts=plan.get("rocky_districts",[])
	_shore_margins=plan.get("shore_margins",[])
	_jungle_massifs=plan.get("jungle_massifs",[])
	_rivers = plan.get("rivers", [])
	_trenches = plan.get("trenches", [])
	var mods: Array = plan.get("modifiers", [])
	_rain_enabled = str(plan.get("weather", "")) == "rain" or mods.has("rain") or mods.has("monsoon")
	_fog_enabled=mods.has("rice_fog")
	_sky_cloudiness=_weather_cloud_target()
	_last_shadow_phase=-1.
	_plateaus = plan.get("plateaus", [])
	_index_ground()
	# Always reserve both surveyed clearings so a choice cannot change
	# scattered scenery, collision footprints or the navigation layout.
	_clearings = Array(plan.get("landing_sites",[landing_pos])).duplicate()
	_clearings.append(extract_pos)
	for hill in _plateaus:
		_clearings.append(hill.pos)
	for st in plan.get("stations", []):
		if st is Dictionary:
			var spos = st.get("pos", null)
			if spos is Vector2:
				_clearings.append(spos)
	for site in plan.get("mission_sites",{}).values():
		_clearings.append(Vector2(site.anchor))
	if is_node_ready():
		_rebuild_all_from_plan()


# The baked navigation polygon exists before the first physics tick.
# Certify a connected component through shared edges, not just a local
# dry patch. No second nav bake or navigation-server synchronization.
func insertion_component_contains(points:Array[Vector2])->bool:
	if not is_instance_valid(nav_region) or not nav_region.navigation_polygon:return false
	var mesh:=nav_region.navigation_polygon
	var vertices:=mesh.vertices
	var edge_owner:Dictionary={}
	var links:Dictionary={}
	var locations:Array[int]=[]
	for point in points:locations.append(-1)
	for i in mesh.get_polygon_count():
		var indices:=mesh.get_polygon(i)
		var outline:=PackedVector2Array()
		for j in indices.size():
			var a:=indices[j];var b:=indices[(j+1)%indices.size()]
			outline.append(vertices[a])
			var edge:=Vector2i(mini(a,b),maxi(a,b))
			if edge_owner.has(edge):
				var peer:int=edge_owner[edge]
				if not links.has(i):links[i]=[]
				if not links.has(peer):links[peer]=[]
				links[i].append(peer);links[peer].append(i)
			else:edge_owner[edge]=i
		for j in points.size():
			if locations[j]<0 and Geometry2D.is_point_in_polygon(points[j],outline):locations[j]=i
	if -1 in locations:return false
	var visited:Dictionary={locations[0]:true}
	var queue:Array[int]=[locations[0]]
	var cursor:=0
	while cursor<queue.size():
		var id:=queue[cursor];cursor+=1
		for neighbor in links.get(id,[]):
			if visited.has(neighbor):continue
			visited[neighbor]=true;queue.append(neighbor)
	for id in locations:
		if not visited.has(id):return false
	return true

func _rebuild_all_from_plan() -> void:
	_reaction_grid.clear();_reaction_entries.clear()
	_reaction_packet=PackedByteArray();_reaction_packet.resize(REACTION_HEADER)
	_reaction_layout_signature=0;_reaction_has_changes=false
	_build_sector_sprite()
	_build_ponds()
	_build_rivers()
	_build_shore_margins()
	_build_paddies()
	_build_marshes()
	_build_rocky_districts()
	if is_instance_valid(_heights):
		remove_child(_heights)
		_heights.queue_free()
	_heights = HighGround.new()
	_heights.name = "HighGround"
	add_child(_heights)
	_heights.build(_plateaus)
	_build_jungle_thickets()
	_build_foliage()
	_rebuild_prop_vis_grid()
	_build_atmosphere()
	_build_chunk_colliders()
	_build_pads()
	_build_navigation()
	if is_instance_valid(_wildlife):
		remove_child(_wildlife);_wildlife.queue_free()
	_wildlife=Ecology.new();_wildlife.name="Wildlife";add_child(_wildlife)
	_wildlife.configure(self,_ecology_plan,_foot_trails)


func elevation_at(world_pos: Vector2) -> float:
	var local:=to_local(world_pos)
	var natural:=HighGround.height_at(_plateaus,local)
	if absf(natural)>.001:return natural
	return preload("res://world/missions/mission_site_dressing.gd").height_at(_site_terraces,local)


# Static terrain broad phase. Exact polygon and segment tests remain authoritative.
const GROUND_CELL := 256.0
var _grove_cells := {}
var _road_cells := {}
var _ground_layers := {}
var _bridge_rects: Array[Dictionary] = []
enum GroundLayer { RICE=1, MARSH=2, ROCK=4, SHORE=8, BRIDGE=16 }

func _mark_layer(bounds:Rect2, layer:int)->void:
	var lo:=_ground_key(bounds.position)
	var hi:=_ground_key(bounds.end)
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key:=Vector2i(x,y)
			_ground_layers[key]=int(_ground_layers.get(key,0)) | layer

func _ground_key(pos:Vector2)->Vector2i:
	return Vector2i((pos / GROUND_CELL).floor())

func _index_bounds(index:Dictionary, bounds:Rect2, item:Variant)->void:
	var lo:=_ground_key(bounds.position)
	var hi:=_ground_key(bounds.end)
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key:=Vector2i(x,y)
			if not index.has(key):index[key]=[]
			index[key].append(item)

func _index_ground()->void:
	_grove_cells.clear()
	_road_cells.clear()
	_ground_layers.clear()
	_bridge_rects.clear()
	for rice in _rice_paddies:
		_mark_layer(JungleMassifs.bounds(RicePaddyFields._bounds(rice,5.)),GroundLayer.RICE)
	for marsh in _marsh_districts:
		_mark_layer(Rect2(marsh.bounds).grow(30.),GroundLayer.MARSH)
	for rocks in _rocky_districts:
		_mark_layer(rocks.bounds,GroundLayer.ROCK)
	for shore in _shore_margins:
		_mark_layer(shore.bounds,GroundLayer.SHORE)
	for river in _rivers:
		for f in river.get("fords",[]):
			if not f.get("is_bridge",false):continue
			var center:=Vector2(f.get("bridge_center",f.get("pos",Vector2.ZERO)))
			var span:=float(f.get("bridge_span",float(f.get("width",150.))+30.))
			var deck:=float(f.get("deck_width",86.))
			var axis:=Vector2(f.get("bridge_dir",Vector2(f.get("dir",Vector2.RIGHT)).orthogonal())).normalized()
			_bridge_rects.append({
				"center": center,
				"axis": axis,
				"ortho": axis.orthogonal(),
				"half_span": span * 0.5,
				"half_deck": deck * 0.5,
			})
			var radius:=Vector2(span,deck).length()*.5
			_mark_layer(Rect2(center,Vector2.ZERO).grow(radius+1.),GroundLayer.BRIDGE)
	for grove in _jungle_massifs:
		_index_bounds(_grove_cells,grove.bounds,grove)
	for trail in _trails+_site_trails:
		for i in range(trail.size()-1):
			var a:Vector2=trail[i]
			var b:Vector2=trail[i+1]
			# Include the largest search radius (firefly exclusion).
			_index_bounds(_road_cells,Rect2(a,Vector2.ZERO).expand(b).grow(55.),[a,b])

func _near_road(pos:Vector2,radius_squared:float)->bool:
	for segment in _road_cells.get(_ground_key(pos),[]):
		if Geometry2D.get_closest_point_to_segment(pos,segment[0],segment[1]).distance_squared_to(pos)<radius_squared:
			return true
	return false

# Query the actual procedural path/bridge footprint, not the biome tint.
func footstep_surface_at(world_pos:Vector2)->String:
	var elevation := elevation_at(world_pos)
	if elevation > 0.0:
		return "gravel" if elevation > 0.95 else "grass"
	var pos:=to_local(world_pos)
	var layers:=int(_ground_layers.get(_ground_key(pos),0))
	if layers & GroundLayer.MARSH and is_instance_valid(_marsh_root):
		var wet:=_marsh_root.surface_at(world_pos)
		if not wet.is_empty():return "grass" if wet=="mud" else wet
	if layers & GroundLayer.RICE and is_instance_valid(_paddies_root) and _paddies_root.is_flooded_at(world_pos):return "water"
	if layers & GroundLayer.ROCK and is_instance_valid(_rocky_root) and _rocky_root.surface_at(world_pos)=="gravel":return "gravel"
	if layers & GroundLayer.BRIDGE and _on_bridge(pos):return "wood"
	if _near_road(pos,2025.):return "gravel"
	if layers & GroundLayer.SHORE and is_instance_valid(_shore_margin_root):
		var shore:=_shore_margin_root.surface_at(world_pos)
		if not shore.is_empty():return shore
	return "grass"

func _on_bridge(pos:Vector2)->bool:
	for b in _bridge_rects:
		var offset:Vector2=pos-(b["center"] as Vector2)
		if absf(offset.dot(b["axis"] as Vector2))<=float(b["half_span"]) and absf(offset.dot(b["ortho"] as Vector2))<=float(b["half_deck"]):
			return true
	return false

# Visual ground-mark clipping only; no navigation/interaction rule.
# The generous margin keeps an entire irregular pigment fragment off
# surface water, including its rotated ends, rather than a floating ring.
# Blood pools all sample the same immutable 3 px terrain lattice. Keep
# one bounded cache per room (not one terrain scan per new puddle).
const BLOOD_HEIGHT_CACHE_LIMIT:=32768
const BLOOD_RELIEF:=preload("res://world/missions/surface_relief.gd")
var _blood_height_cache:Dictionary[Vector2i,float]={}

func blood_cell_height(cell:Vector2i)->float:
	if _blood_height_cache.has(cell):return _blood_height_cache[cell]
	var point:=Vector2(cell)*BloodPoolEffect.STEP
	var h:=BLOOD_RELIEF.height(point)*1.25+elevation_at(point)*36.
	if not is_ground_mark_surface(point,0.):h=10000.
	if _blood_height_cache.size()>=BLOOD_HEIGHT_CACHE_LIMIT:_blood_height_cache.clear()
	_blood_height_cache[cell]=h
	return h

func is_ground_mark_surface(world_pos:Vector2,extent:float)->bool:
	var p:=to_local(world_pos)
	var r:=maxf(0.,extent)
	if not Rect2(Vector2(r,r),Vector2(MissionGenerator.MAP_WIDTH-r*2.,MissionGenerator.MAP_HEIGHT-r*2.)).has_point(p):return false
	if RiverGenerator.is_in_river_corridor(_rivers,p,12.+r):return false
	for pond in _ponds:
		var pr:float=float(pond.get("radius",120.))+9.+r
		if p.distance_squared_to(Vector2(pond.get("pos",Vector2.ZERO)))<pr*pr:return false
	# Actual authored terrain classification on the patch envelope.
	var samples:Array[Vector2]=[world_pos]
	if r>0.:
		samples.append_array([world_pos+Vector2(r,0),world_pos+Vector2(-r,0),world_pos+Vector2(0,r),world_pos+Vector2(0,-r)])
	for sample:Vector2 in samples:
		if is_instance_valid(_paddies_root) and _paddies_root.is_flooded_at(sample):return false
		if is_instance_valid(_marsh_root) and _marsh_root.surface_at(sample) in ["wood","water"]:return false
		if is_instance_valid(_shore_margin_root) and _shore_margin_root.surface_at(sample)=="water":return false
	return true


func get_rivers() -> Array:
	return _rivers


func get_foliage_count() -> int:
	return _foliage_count


func get_atmosphere() -> AtmosphereLayer:
	return _atmosphere


func set_rain_enabled(enabled: bool) -> void:
	if _rain_enabled==enabled:return
	_rain_enabled = enabled
	if is_instance_valid(_atmosphere):
		_atmosphere.set_rain_enabled(enabled)


func set_fog_enabled(enabled: bool) -> void:
	if _fog_enabled == enabled:
		return
	_fog_enabled=enabled
	if is_instance_valid(_atmosphere) and _atmosphere.has_method("set_fog_enabled"):
		_atmosphere.set_fog_enabled(enabled)


func _weather_cloud_target()->float:
	if _rain_enabled and _fog_enabled:return .88
	if _rain_enabled:return .68
	if _fog_enabled:return .48
	return 0.

func get_shadow_cloudiness()->float:
	return _sky_cloudiness

func set_day_night(elapsed: float,force:bool=false) -> void:
	if is_instance_valid(_atmosphere):
		_atmosphere.set_day_night(elapsed)
		var target:=_weather_cloud_target()
		var step:=DayNightCycle.difference(elapsed,_last_shadow_phase)
		# Normal weather changes ease over approximately one second; a load
		# or explicit large day-phase seek initializes the right atmosphere.
		if force or _last_shadow_phase<0. or absf(step)>6.:_sky_cloudiness=target
		else:_sky_cloudiness=move_toward(_sky_cloudiness,target,maxf(0.,step)*.82)
		_last_shadow_phase=elapsed
		GameGroundShadow.apply_phase(get_tree(),elapsed,force,_sky_cloudiness)
		var v:=DayNightCycle.darkness_at(elapsed)
		if absf(v-_moon_level)>.01:
			_moon_level=v
			for r in [_ponds_root,_rivers_root]:
				if is_instance_valid(r):
					_set_moon(r,v)
			if is_instance_valid(_paddies_root):_paddies_root.set_moonlight(v)
			if is_instance_valid(_marsh_root):_marsh_root.set_moonlight(v)
			if is_instance_valid(_shore_margin_root):_shore_margin_root.set_moonlight(v)

func _set_moon(node:Node,value:float)->void:
	if node is CanvasItem and node.material is ShaderMaterial:
		var mat:=node.material as ShaderMaterial
		if mat.shader and mat.shader.resource_path in ["res://world/missions/pond.gdshader","res://world/missions/river.gdshader"]:
			if mat.get_shader_parameter("moonlight")!=value:
				mat.set_shader_parameter("moonlight",value)
	for child in node.get_children():
		_set_moon(child,value)

func set_night_enabled(enabled: bool) -> void:
	if is_instance_valid(_atmosphere) and _atmosphere.has_method("set_night_enabled"):
		_atmosphere.set_night_enabled(enabled)
		GameGroundShadow.apply_phase(get_tree(),450.0 if enabled else 150.0,true,_sky_cloudiness)


func _build_atmosphere() -> void:
	if is_instance_valid(_atmosphere):
		_atmosphere.queue_free()
	_atmosphere = AtmosphereLayerScript.new()
	_atmosphere.name = "Atmosphere"
	add_child(_atmosphere)
	_atmosphere.configure(
		_ponds,
		_biome,
		MissionGenerator.MAP_WIDTH,
		MissionGenerator.MAP_HEIGHT,
		_mission_seed,
		_rain_enabled
	)
	_sync_biome_wind()


func get_canopy_count() -> int:
	return _canopy_entries.size()


func set_canopy_faded(index: int, faded: bool) -> void:
	if index < 0 or index >= _canopy_entries.size():
		return
	var entry: Dictionary = _canopy_entries[index]
	var spr := entry.get("sprite") as Sprite2D
	if spr == null or not is_instance_valid(spr):
		return
	var old_tween = entry.get("tween")
	if old_tween is Tween and is_instance_valid(old_tween):
		old_tween.kill()
	var target_a := 0.38 if faded else 1.0
	var tw := create_tween()
	tw.tween_property(spr, "modulate:a", target_a, 0.18)
	entry["tween"] = tw
	_canopy_entries[index] = entry


func _is_player_body(body: Node) -> bool:
	if body == null:
		return false
	return body.is_in_group("players") or body.is_in_group("player") or body.name.begins_with("Player")


func _build_paddies()->void:
	if is_instance_valid(_paddies_root):
		remove_child(_paddies_root);_paddies_root.queue_free()
	_paddies_root=RicePaddyFields.new();_paddies_root.name="RicePaddyFields";add_child(_paddies_root)
	_paddies_root.configure(_rice_paddies)


func _build_marshes()->void:
	if is_instance_valid(_marsh_root):remove_child(_marsh_root);_marsh_root.queue_free()
	_marsh_root=MarshDistricts.new();_marsh_root.name="MarshDistricts";add_child(_marsh_root);_marsh_root.configure(_marsh_districts)


func _build_shore_margins()->void:
	if is_instance_valid(_shore_margin_root):remove_child(_shore_margin_root);_shore_margin_root.queue_free()
	_shore_margin_root=RiverMargins.new();_shore_margin_root.name="RiverMargins";add_child(_shore_margin_root);_shore_margin_root.configure(_shore_margins)


func _build_rocky_districts()->void:
	if is_instance_valid(_rocky_root):remove_child(_rocky_root);_rocky_root.queue_free()
	_rocky_root=RockyDistricts.new();_rocky_root.name="RockyDistricts";add_child(_rocky_root);_rocky_root.configure(_rocky_districts)


func _build_jungle_thickets()->void:
	if is_instance_valid(_jungle_root):
		remove_child(_jungle_root);_jungle_root.queue_free()
	_jungle_root=JungleThickets.new();_jungle_root.name="JungleThickets";add_child(_jungle_root)
	_jungle_root.configure(_jungle_massifs)
	_jungle_root.gate_changed.connect(_on_jungle_gate_changed)

func get_brush_packet()->PackedByteArray:
	return _jungle_root.progress_packet() if is_instance_valid(_jungle_root) else PackedByteArray()

func apply_brush_packet(packet:PackedByteArray)->void:
	if is_instance_valid(_jungle_root):_jungle_root.apply_packet(packet)

func get_forest_hazard_packet()->PackedByteArray:
	return _forest_hazards.progress_packet() if is_instance_valid(_forest_hazards) else PackedByteArray()

func apply_forest_hazard_packet(packet:PackedByteArray)->void:
	if is_instance_valid(_forest_hazards):_forest_hazards.apply_packet(packet)

func get_biome_at(world_pos:Vector2)->String:
	var pos:=to_local(world_pos)
	var layers:=int(_ground_layers.get(_ground_key(pos),0))
	if layers & GroundLayer.RICE and is_instance_valid(_paddies_root) and _paddies_root.is_flooded_at(world_pos):return "rice_paddy"
	for grove in _grove_cells.get(_ground_key(pos),[]):
		if Rect2(grove.bounds).has_point(pos) and Geometry2D.is_point_in_polygon(pos,grove.poly):
			return _biome if grove.border else "jungle"
	if layers & GroundLayer.MARSH and MarshDistricts.contains(_marsh_districts,pos):return "swamp"
	if layers & GroundLayer.ROCK and RockyDistricts.contains(_rocky_districts,pos):return "rocks"
	if layers & GroundLayer.SHORE and RiverMargins.contains(_shore_margins,pos):return "shore"
	if _noise_data.is_empty():return _biome
	match MapNoise.sample_biome(_noise_data,pos):
		MapNoise.Biome.JUNGLE:return "jungle"
		MapNoise.Biome.RICE_PADDY:return "rice_paddy"
		MapNoise.Biome.SWAMP:return "swamp"
		MapNoise.Biome.ROCKS:return "rocks"
		_:return "clearing"

# Firefly habitats are derived from actual generation geometry, never just
# random positions or biome tint. Keep road/bridge/mission clearings and
# deep water clear; wet shore vegetation can still host the small clusters.
func is_firefly_habitat(world_pos:Vector2)->bool:
	var p:=to_local(world_pos)
	if not Rect2(Vector2(130.,130.),Vector2(MissionGenerator.MAP_WIDTH-260.,MissionGenerator.MAP_HEIGHT-260.)).has_point(p):return false
	if get_biome_at(world_pos) not in ["jungle","swamp","shore"]:return false
	for c in _clearings:
		if p.distance_squared_to(c)<14400.:return false
	if RiverGenerator.is_in_river_corridor(_rivers,p,12.):return false
	for pond in _ponds:
		var pr:float=float(pond.get("radius",120.))+9.
		if p.distance_squared_to(Vector2(pond.get("pos",Vector2.ZERO)))<pr*pr:return false
	if is_instance_valid(_paddies_root) and _paddies_root.is_flooded_at(world_pos):return false
	if is_instance_valid(_marsh_root) and _marsh_root.surface_at(world_pos) in ["wood","water"]:return false
	if is_instance_valid(_shore_margin_root) and _shore_margin_root.surface_at(world_pos)=="water":return false
	return not _near_road(p,3025.)

func _on_jungle_gate_changed(gate_id:int,progress:int,actor:PlayerEntity)->void:
	var types:Dictionary=(_foliage_first_indices if progress<JungleThickets.CUTS_REQUIRED else _foliage_gate_indices).get(gate_id,{})
	for kind in types:
		var meshes:Dictionary=_foliage_meshes.get(kind,{})
		var mm:MultiMesh=meshes.get("art",null)
		var shadow:MultiMesh=meshes.get("shadow",null)
		var indices:PackedInt32Array=types[kind]
		for k in indices.size():
			# First cut opens the surface visually but the root barrier
			# persists until the second. The host state is idempotent.
			var idx:int=indices[k]
			if mm and idx<mm.instance_count:
				_cleared_foliage["%d:%d"%[mm.get_instance_id(),idx]]=true
				var xf:=mm.get_instance_transform_2d(idx)
				mm.set_instance_transform_2d(idx,Transform2D(0.,xf.origin).scaled_local(Vector2.ONE*.0001))
				mm.set_instance_color(idx,Color(0,0,0,0))
			if shadow and idx<shadow.instance_count:
				var xf:=shadow.get_instance_transform_2d(idx)
				shadow.set_instance_transform_2d(idx,Transform2D(0.,xf.origin).scaled_local(Vector2.ONE*.0001))
	# A rustle is a separate contact sound, never played for an empty swing.
	# Nearby clients hear new cut events, but a reconnect with old state
	# does not unleash hundreds of sounds in a frame.
	if has_node("/root/SoundManager") and Time.get_ticks_msec()-_last_brush_audio_msec>105:
		var sec:Dictionary=_jungle_root._gates.get(gate_id,{})
		var listener:Vector2=Vector2.INF
		var nm:=get_node_or_null("/root/NetworkManager")
		var slot:int=nm.get_local_player_index() if nm and nm.is_network_active() else 1
		for player in get_tree().get_nodes_in_group("players"):
			if player is PlayerEntity and player.player_index==slot:listener=player.global_position;break
		if not sec.is_empty() and listener!=Vector2.INF:
			var source:=_jungle_root.to_global(sec.center)
			if listener.distance_to(source)<270.:
				get_node("/root/SoundManager").play_sound_positional("brush/leaves_%d.ogg"%posmod(gate_id,3),listener,source,340.,.76)
				_last_brush_audio_msec=Time.get_ticks_msec()

func get_dense_foliage_count()->int:return _dense_foliage_count

func is_cleared_brush_plant(kind:String,index:int)->bool:
	var mm:MultiMesh=_foliage_meshes.get(kind,{}).get("art",null)
	return mm!=null and _cleared_foliage.has("%d:%d"%[mm.get_instance_id(),index])

# The forest remains batched. Only the few individual canopies covering
# a local operative are temporarily promoted in front with a soft fade.
# This avoids the illusion that a character walks on treetops.
func _register_tree_draw(mm:MultiMesh,index:int,xf:Transform2D,base:Color,tex:Texture2D,hh:float,hw:float,material:Material)->void:
	var id:="%d:%d"%[mm.get_instance_id(),index]
	var sc:=xf.get_scale().abs()
	var record:Dictionary={"mm":mm,"index":index,"xf":xf,"base":base,"tex":tex,"hh":hh,"hw":hw,"material":material,"cover_height":hh*sc.y*.91,"cover_width":hw*sc.x+17.}
	_tree_draw_records[id]=record
	var p:=xf.origin
	var cell:=Vector2i(floori(p.x/128.),floori(p.y/128.));var entries:Array=_near_tree_grid.get(cell,[]);entries.append(id);_near_tree_grid[cell]=entries

func _sync_biome_wind() -> void:
	if not is_instance_valid(_atmosphere):
		return
	var wind := _atmosphere.get_wind_fx()
	if not is_instance_valid(wind):
		return
	var dir: Vector2 = wind.get_wind_direction()
	var strength: float = float(wind.get_wind_strength())
	var phase: float = float(wind.get_wind_phase())
	if dir == _last_wind_dir and strength == _last_wind_strength and phase == _last_wind_phase:
		return
	var dir_changed := dir != _last_wind_dir
	var str_changed := strength != _last_wind_strength
	var phase_changed := phase != _last_wind_phase
	_last_wind_dir = dir
	_last_wind_strength = strength
	_last_wind_phase = phase
	for mat in _wind_materials:
		if is_instance_valid(mat):
			if dir_changed: mat.set_shader_parameter("wind_dir", dir)
			if str_changed: mat.set_shader_parameter("wind_strength", strength)
			if phase_changed: mat.set_shader_parameter("wind_phase", phase)
	if is_instance_valid(_paddies_root) and _paddies_root.has_method("set_wind"):
		_paddies_root.set_wind(dir, strength, phase)

func _step_fire_spread(delta:float)->void:
	if _fire_spread_clusters.is_empty():
		return
	var nm:=get_node_or_null("/root/NetworkManager")
	if nm and nm.is_client():
		_fire_spread_clusters.clear()
		return
	var wind_dir:=Vector2(0.92,0.39)
	if is_instance_valid(_atmosphere):
		var wind:=_atmosphere.get_wind_fx()
		if is_instance_valid(wind):
			wind_dir=wind.get_wind_direction()
	var i:=_fire_spread_clusters.size()-1
	while i>=0:
		var c:Dictionary=_fire_spread_clusters[i]
		c["timer"]=float(c["timer"])-delta
		if float(c["timer"])<=0.0:
			var origin:Vector2=c["origin"]
			var max_r:float=float(c["max_radius"])
			var rand_angle:=randf_range(0.0,TAU)
			var center:=origin+wind_dir*18.0+Vector2.from_angle(rand_angle)*randf_range(24.0,62.0)
			var lo:=Vector2i(floori((center.x-max_r)/REACTIVE_CELL),floori((center.y-max_r)/REACTIVE_CELL))
			var hi:=Vector2i(floori((center.x+max_r)/REACTIVE_CELL),floori((center.y+max_r)/REACTIVE_CELL))
			var props_left:=mini(3,int(c["props_budget"]))
			var grass_left:=mini(6,int(c["grass_budget"]))
			var props_used:=0
			var grass_used:=0
			for x in range(lo.x,hi.x+1):
				for y in range(lo.y,hi.y+1):
					var cell:=Vector2i(x,y)
					var changed:=false
					for e in _reaction_grid.get(cell,[]):
						if bool(e.get("damaged",false)):continue
						var ep:Vector2=e["pos"]
						if ep.distance_squared_to(origin)>max_r*max_r:continue
						var is_prop:=is_instance_valid(e.get("sprite"))
						if is_prop:
							if props_used>=props_left:continue
							props_used+=1
						else:
							if grass_used>=grass_left:continue
							grass_used+=1
						var state:=1
						if is_prop and get_tree().get_node_count_in_group("burning_vegetation")>=16:state=3
						_apply_reactive_presentation(e,state)
						var id:=int(e.rid);var byte:=REACTION_HEADER+(id>>2);var shift:=(id&3)*2
						_reaction_packet[byte]=int(_reaction_packet[byte])|(state<<shift)
						_reaction_has_changes=true;changed=true
					if changed:_compact_reaction_cell(cell)
			c["props_budget"]=int(c["props_budget"])-props_used
			c["grass_budget"]=int(c["grass_budget"])-grass_used
			c["steps_left"]=int(c["steps_left"])-1
			c["timer"]=randf_range(0.40,0.70)
			if int(c["steps_left"])<=0 or (int(c["props_budget"])<=0 and int(c["grass_budget"])<=0):
				_fire_spread_clusters.remove_at(i)
		i-=1

const WIND_SYNC_INTERVAL := 0.10
var _wind_sync_timer: float = 0.0

func _process(delta:float)->void:
	_wind_sync_timer -= delta
	if _wind_sync_timer <= 0.0:
		_wind_sync_timer = WIND_SYNC_INTERVAL
		_sync_biome_wind()
	_step_fire_spread(delta)
	_update_prop_visibility(delta)
	if DisplayServer.get_name()=="headless" or _tree_draw_records.is_empty():return
	_tree_update_timer-=delta
	if _tree_update_timer>0.:return
	_tree_update_timer=.12
	var local_player:PlayerEntity=null
	var room_bounds:=get_room_bounds()
	var nm:=get_node_or_null("/root/NetworkManager")
	var slot:int=nm.get_local_player_index() if nm and nm.is_network_active() else 1
	for actor in get_tree().get_nodes_in_group("players"):
		if actor is PlayerEntity and actor.player_index==slot and not actor.is_dead and room_bounds.has_point(to_local(actor.global_position)):
			local_player=actor;break
	if local_player==null:
		_restore_unselected_canopies({})
		return
	var p:=to_local(local_player.global_position);var grid:=Vector2i(floori(p.x/128.),floori(p.y/128.));var selected:Dictionary={}
	for x in range(grid.x-2,grid.x+3):
		for y in range(grid.y-2,grid.y+3):
			for id in _near_tree_grid.get(Vector2i(x,y),[]):
				var rec:Dictionary=_tree_draw_records[id];var xf:Transform2D=rec.xf;var base_pos:=xf.origin
				if base_pos.y>p.y+4. and base_pos.y-p.y<float(rec.cover_height) and absf(base_pos.x-p.x)<float(rec.cover_width):
					selected[id]=true
					if not _front_trees.has(id):
						var mm:MultiMesh=rec.mm;var base_color:=mm.get_instance_color(int(rec.index));rec.base=base_color
						mm.set_instance_color(int(rec.index),Color(base_color.r,base_color.g,base_color.b,0.))
						var spr:=Sprite2D.new();spr.texture=rec.tex;spr.centered=false;spr.offset=Vector2(-spr.texture.get_width()*.5,-spr.texture.get_height()*.91)
						spr.transform=xf.scaled_local(Vector2.ONE*(float(rec.hh)/maxf(1.,spr.texture.get_height())))
						spr.modulate=Color(base_color.r,base_color.g,base_color.b,.48*base_color.a);spr.material=rec.material;spr.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
						_tree_front.add_child(spr);_front_trees[id]=spr
	_restore_unselected_canopies(selected)

func _restore_unselected_canopies(selected:Dictionary)->void:
	if _front_trees.is_empty():return
	for id in _front_trees.keys():
		if selected.has(id):continue
		var rec:Dictionary=_tree_draw_records[id];var mm:MultiMesh=rec.mm;mm.set_instance_color(int(rec.index),rec.base)
		var spr:Sprite2D=_front_trees[id]
		if is_instance_valid(spr):spr.queue_free()
		_front_trees.erase(id)

# Cluster holders keep their children in world-coordinate space. Their own
# position may be (0,0) even when the visible rock ridge is kilometres away.
func _prop_group_bounds(node:Node2D)->Rect2:
	var bounds:=Rect2()
	if node is Sprite2D and node.texture:
		bounds=node.global_transform*node.get_rect()
	for child in node.get_children():
		if not child is Node2D:continue
		var b:=_prop_group_bounds(child)
		if b.has_area():bounds=bounds.merge(b) if bounds.has_area() else b
	return bounds

func _rebuild_prop_vis_grid() -> void:
	_prop_vis_cells.clear()
	_prop_vis_groups.clear()
	_prop_vis_last_cam = Vector2(INF, INF)
	for container in [_props_root, _jungle_root, _paddies_root, _marsh_root, _shore_margin_root, _rocky_root]:
		if not is_instance_valid(container):
			continue
		for child in container.get_children():
			if child is Node2D:
				var n := child as Node2D
				if not n is Sprite2D:
					var bounds:=_prop_group_bounds(n)
					if bounds.has_area():_prop_vis_groups[n]=bounds
					else:n.show() # no reliable visual extent; never hide by origin
					continue
				var key := Vector2i(floori(n.global_position.x / PROP_VIS_CELL), floori(n.global_position.y / PROP_VIS_CELL))
				if not _prop_vis_cells.has(key):
					_prop_vis_cells[key] = []
				(_prop_vis_cells[key] as Array).append(n)

func _update_prop_visibility(delta: float) -> void:
	if _prop_vis_cells.is_empty() and _prop_vis_groups.is_empty():
		return
	var vp := get_viewport()
	var cam := vp.get_camera_2d() if vp else null
	if not is_instance_valid(cam):
		return
	var center := cam.get_screen_center_position()
	_prop_vis_timer -= delta
	if _prop_vis_timer > 0.0 and center.distance_squared_to(_prop_vis_last_cam) < 25600.0:
		return
	_prop_vis_timer = 0.35
	_prop_vis_last_cam = center
	var half := (vp.get_visible_rect().size / cam.zoom.max(Vector2(0.01, 0.01))) * 0.5 + Vector2(640.0, 640.0)
	var cam_rect := Rect2(center - half, half * 2.0)
	var cell_size := Vector2(PROP_VIS_CELL, PROP_VIS_CELL)
	for key in _prop_vis_cells.keys():
		var k: Vector2i = key
		var show := cam_rect.intersects(Rect2(Vector2(k) * PROP_VIS_CELL, cell_size))
		for n in _prop_vis_cells[key]:
			if is_instance_valid(n) and (n as Node2D).visible != show:
				(n as Node2D).visible = show
	for n in _prop_vis_groups.keys():
		if is_instance_valid(n):
			var show:bool=cam_rect.intersects(_prop_vis_groups[n])
			if n.visible!=show:n.visible=show

func _build_foliage() -> void:
	_foliage_meshes.clear()
	_near_tree_grid.clear();_tree_draw_records.clear();_front_trees.clear()
	if is_instance_valid(_tree_front):remove_child(_tree_front);_tree_front.queue_free()
	_tree_front=Node2D.new();_tree_front.name="NearbyCanopies";_tree_front.z_index=8;add_child(_tree_front)
	_foliage_gate_indices.clear();_foliage_first_indices.clear()
	_cleared_foliage.clear()
	if is_instance_valid(_foliage_root):
		_foliage_root.queue_free()
	_foliage_root = Node2D.new()
	_foliage_root.name = "Foliage"
	_foliage_root.z_index = -5
	add_child(_foliage_root)

	var data: Dictionary = FoliageScatter.generate(
		_mission_seed,
		_noise_data,
		_trails+_site_trails,
		_rivers,
		_ponds,
		_clearings,
		MissionGenerator.MAP_WIDTH,
		MissionGenerator.MAP_HEIGHT,
		_rice_paddies,
		_jungle_massifs,
		_marsh_districts,
		_rocky_districts,
		_shore_margins,
		_props,
		_foot_trails
	)
	_groundcover_count=int(data.get("groundcover_count",0))
	_fringe_count=int(data.get("fringe_count",0));_fringe_trees=int(data.get("fringe_trees",0))
	_foliage_count = int(data.get("total_count", 0))
	_dense_foliage_count=int(data.get("dense_count",0))
	var render_data:=FOLIAGE_VARIANTS.split(data.get("types",{}),data.get("gate_indices",{}),_mission_seed)
	_foliage_gate_indices=render_data.gates;_foliage_first_indices=render_data.first_gates
	if is_instance_valid(_forest_hazards):
		remove_child(_forest_hazards);_forest_hazards.queue_free()
	if is_instance_valid(_jungle_root):
		_jungle_root.add_loose_brush(data.get("loose_sections",[]))
		_jungle_root.add_tree_footprints(data.get("tree_footprints",[]))
		_loose_tree_nav.clear()
		for entry in data.get("tree_footprints",[]):
			if bool(entry.get("loose",false)):_loose_tree_nav.append(entry)
		_forest_hazards=ForestHazards.new();_forest_hazards.name="ForestHazards";add_child(_forest_hazards)
		_forest_hazards.configure(self,_jungle_root,data.get("loose_sections",[]),_mission_seed)
	var types: Dictionary = render_data.types
	var sway_shader := load("res://world/missions/foliage_sway.gdshader") as Shader
	var sway_strengths := {
		"grass_tuft": 3.0,
		"fern": 3.5,
		"small_bush": 2.0,
		"bamboo_clump": 4.5,
		"palm_grove": 4.2,
	}

	for render_type in types:
		var bucket: Dictionary = types[render_type]
		var ftype:String=bucket.base
		var transforms: Array = bucket.get("transforms", [])
		var colors: PackedColorArray = bucket.get("colors", PackedColorArray())
		if transforms.is_empty():
			continue
		var approved:={"small_bush":"approved_bush","fern":"approved_fern","groundcover_fern":"approved_fern","bamboo_clump":"approved_bamboo","palm_grove":"approved_palm"}
		if ftype in JungleMassifs.BUSHES+JungleMassifs.TREES+JungleMassifs.VINES and not approved.has(ftype):approved[ftype]="jungle_"+ftype
		var tex:Texture2D=null
		if not str(bucket.texture).is_empty():
			tex=_load_chunk_tex(str(bucket.texture))
		elif ftype=="rice_stalks":
			tex=_load_chunk_tex(RicePaddyFields.RICE_ATLAS_PATH)
		elif FoliageScatter.DETAIL_HEIGHTS.has(ftype):
			tex=_load_chunk_tex("res://assets/missions/foliage/%s.svg"%ftype)
		elif ftype=="rice_sheaf":
			tex=_load_chunk_tex("res://assets/missions/foliage/rice_sheaf.svg")
		elif FoliageScatter.LANDSCAPE.has(ftype):
			tex=_load_chunk_tex("res://assets/missions/foliage/%s.png"%ftype)
		elif approved.has(ftype):
			tex=_load_chunk_tex("res://assets/missions/foliage/%s.png"%approved[ftype])
		else:
			tex=_load_chunk_tex("res://assets/missions/foliage/%s.svg" % ftype)
			if tex==null:tex=_load_chunk_tex("res://assets/missions/foliage/%s.png" % ftype)
		if tex == null:
			continue

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_colors = true
		# Explicit Canvas XY/UV vertices: QuadMesh's default 3D Y convention
		# reverses upright plant artwork when drawn as MultiMeshInstance2D.
		var quad := ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var sizes:={"grass_tuft":18.0,"groundcover_a":35.0,"groundcover_b":32.0,"groundcover_fern":28.0,"fern":26.0,"small_bush":38.0,"bamboo_clump":56.0,"palm_grove":94.,"bush_ginger":40.,"bush_branching":42.,"bush_taro":39.,"bush_pandanus":44.,"tree_banyan":116.,"tree_dipterocarp":126.,"tree_banana":96.,"tree_mangrove":108.,"tree_leaning":118.,"vine_ground":22.,"vine_loop":42.,"vine_drape":44.}
		var hh:float=sizes.get(ftype,FoliageScatter.LANDSCAPE.get(ftype,FoliageScatter.DETAIL_HEIGHTS.get(ftype,68.0)))
		var hw:float=hh*float(tex.get_width())/maxf(1.0,float(tex.get_height()))*.5
		arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-hw,-hh*.91),Vector2(hw,-hh*.91),Vector2(hw,hh*.09),Vector2(-hw,hh*.09)])
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)])
		if ftype=="rice_stalks":
			arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO,Vector2(.5,0),Vector2(.5,.5),Vector2(0,.5)])
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
		quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mm.mesh = quad
		mm.instance_count = transforms.size()
		var is_reactive := not ftype.begins_with("rocky_") and ftype not in FoliageScatter.STATIC_DETAILS
		for i in range(transforms.size()):
			mm.set_instance_transform_2d(i, transforms[i])
			if is_reactive:_register_reactive((transforms[i] as Transform2D).origin,{"multimesh":mm,"index":i})
			if i < colors.size():
				mm.set_instance_color(i, colors[i])

		var mmi := MultiMeshInstance2D.new()
		mmi.name = "Foliage_%s" % render_type
		mmi.multimesh = mm
		mmi.texture = tex
		mmi.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if sway_shader != null and is_reactive and ftype not in ["rice_sheaf","marsh_stump"]:
			var smat := ShaderMaterial.new()
			smat.shader = sway_shader
			smat.set_shader_parameter("sway_strength", float(sway_strengths.get(ftype, 4.1 if ftype in JungleMassifs.TREES else 2.7)))
			smat.set_shader_parameter("sway_speed", 1.8)
			if ftype=="rice_stalks":smat.set_shader_parameter("uv_height",.5)
			mmi.material = smat
			_airlift_materials.append(smat)
			_wind_materials.append(smat)
		_foliage_root.add_child(mmi)
		_foliage_meshes[render_type]={"art":mm}
		if ftype in JungleMassifs.TREES:
			for i in transforms.size():_register_tree_draw(mm,i,transforms[i],colors[i],tex,hh,hw,mmi.material)
		if FoliageScatter.DETAIL_HEIGHTS.has(ftype) or FoliageScatter.LANDSCAPE.has(ftype) or ftype in JungleMassifs.BUSHES+JungleMassifs.TREES+["fern","bamboo_clump","vine_ground"]:
			# The same actual plant alpha and instance locations provide a
			# finite directional silhouette, not an elliptical floor texture.
			var smm:=MultiMesh.new()
			smm.transform_format=MultiMesh.TRANSFORM_2D
			smm.mesh=quad
			smm.instance_count=transforms.size()
			for i in range(transforms.size()):
				var t:Transform2D=transforms[i]
				var sc:=t.get_scale().abs()
				smm.set_instance_transform_2d(i,Transform2D(Vector2(sc.x,0),Vector2(0,sc.y),t.origin))
			var shadow_mmi:=MultiMeshInstance2D.new()
			shadow_mmi.name="FoliageSilhouette_"+render_type
			shadow_mmi.multimesh=smm
			shadow_mmi.texture=tex
			shadow_mmi.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			shadow_mmi.material=GameGroundShadow.foliage_material()
			shadow_mmi.z_index=-1
			_foliage_root.add_child(shadow_mmi)
			# Reuse the exact same instance resource for the second finite
			# silhouette from already rendered local light artwork.
			var local_mmi:=MultiMeshInstance2D.new()
			local_mmi.name="FoliageLocalSilhouette_"+render_type
			local_mmi.multimesh=smm;local_mmi.texture=tex
			local_mmi.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			local_mmi.material=GameGroundShadow.foliage_local_material()
			local_mmi.visible=false
			local_mmi.add_to_group(GameGroundShadow.LOCAL_FOLIAGE)
			local_mmi.z_index=-1;_foliage_root.add_child(local_mmi)
			_foliage_meshes[render_type]["shadow"]=smm


func _biome_tint() -> Color:
	# The sector is a painted picture, so the biome only shifts it slightly.
	match _biome:
		"rice_paddy":return Color(1.09,1.04,.79)
		"rocks":return Color(1.06,.96,.93)
		"swamp":
			return Color(0.80, 1.03, 0.93, 1.0)
		"jungle":
			return Color(0.96, 1.02, 0.91, 1.0)
		_:
			return Color(1.16, 1.00, 0.80, 1.0)


func get_room_bounds() -> Rect2:
	return Rect2(0.0, 0.0, MissionGenerator.MAP_WIDTH, MissionGenerator.MAP_HEIGHT)


func get_playable_bounds() -> Rect2:
	return get_room_bounds()


func get_player_spawn_position(slot: int = 1) -> Vector2:
	var offset := Vector2(float(slot - 1) * 44.0, 0.0)
	return landing_pos + offset


func _build_monolithic_border() -> void:
	# Open 2D modular sector uses perimeter walls and 6x6 chunk ground — do not
	# draw RoomBase's giant concrete slab (#4A4742) that covered terrain layers.
	pass


func _load_chunk_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex := load(path) as Texture2D
	if tex != null:
		_tex_cache[path] = tex
	return tex


## The whole sector is ONE continuous painting stretched over the
## 4800 x 4800 operation area - no tile seams at all.
func _build_sector_sprite() -> void:
	if background:
		background.visible = false
	if is_instance_valid(_chunks_root):
		_chunks_root.queue_free()
	_chunks_root = Node2D.new()
	_chunks_root.name = "SectorArt"
	_chunks_root.z_index = -10
	add_child(_chunks_root)

	# Warm base canvas underneath in case of sub-pixel camera rounding
	var under := Polygon2D.new()
	under.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(MissionGenerator.MAP_WIDTH, 0.0),
		Vector2(MissionGenerator.MAP_WIDTH, MissionGenerator.MAP_HEIGHT),
		Vector2(0.0, MissionGenerator.MAP_HEIGHT)
	])
	# Tile the brand-new comic-ink lobby-style jungle ground across 4800x4800
	# with 9x9 mirror-tiling so seams are invisible and scale is crisp 1:1.
	under.color = Color(0.26, 0.36, 0.19, 1.0)
	_chunks_root.add_child(under)

	if _noise_data.is_empty():
		_noise_data = MapNoise.generate(_mission_seed, 256)

	var terrain_shader := load("res://world/missions/terrain.gdshader") as Shader
	var tex_grass := _load_chunk_tex("res://assets/missions/terrain/grass.png")
	var tex_mud := _load_chunk_tex("res://assets/missions/terrain/mud.png")
	var tex_moss := _load_chunk_tex("res://assets/missions/terrain/moss.png")
	var tex_silt := _load_chunk_tex("res://assets/missions/terrain/silt.png")
	if terrain_shader != null and _noise_data.has("splat") and _noise_data.has("detail"):
		var terrain := ColorRect.new()
		terrain.name = "TerrainGround"
		terrain.position = Vector2.ZERO
		terrain.size = Vector2(MissionGenerator.MAP_WIDTH, MissionGenerator.MAP_HEIGHT)
		terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		terrain.color = Color.WHITE
		var mat := ShaderMaterial.new()
		mat.shader = terrain_shader;preload("res://world/missions/surface_relief.gd").bind_ground(mat)
		mat.set_shader_parameter("splat_tex", ImageTexture.create_from_image(_noise_data["splat"]))
		mat.set_shader_parameter("detail_tex", ImageTexture.create_from_image(_noise_data["detail"]))
		if tex_grass != null:
			mat.set_shader_parameter("tex_grass", tex_grass)
		if tex_mud != null:
			mat.set_shader_parameter("tex_mud", tex_mud)
		if tex_moss != null:
			mat.set_shader_parameter("tex_moss", tex_moss)
		if tex_silt != null:
			mat.set_shader_parameter("tex_silt", tex_silt)
		mat.set_shader_parameter("tile_repeat", Vector2(12.0, 12.0))
		var tint := _biome_tint()
		mat.set_shader_parameter("biome_tint", Vector3(tint.r, tint.g, tint.b))
		terrain.material = mat
		_chunks_root.add_child(terrain)

	# Lobby-style textured dirt trails (Line2D) connecting landing -> stations -> extraction
	var road_tex := _load_chunk_tex("res://assets/missions/terrain/dirt_road.png")
	var trail_shader:=load("res://world/missions/trail.gdshader") as Shader
	var shared_road_mat: ShaderMaterial = null
	if trail_shader:
		shared_road_mat = ShaderMaterial.new()
		shared_road_mat.shader = trail_shader
		preload("res://world/missions/surface_relief.gd").bind_ground(shared_road_mat)
		var road_tint := _biome_tint()
		shared_road_mat.set_shader_parameter("road_tint", Vector3(road_tint.r, road_tint.g, road_tint.b))
	for pts in _trails:
		if pts.size() < 2:
			continue
		var trail := Line2D.new()
		trail.points = pts
		trail.width = 110.0
		trail.default_color = Color.WHITE if road_tex != null else Color(0.50, 0.41, 0.27, 0.92)
		if road_tex != null:
			trail.texture = road_tex
			trail.texture_mode = Line2D.LINE_TEXTURE_TILE
		trail.joint_mode = Line2D.LINE_JOINT_ROUND
		trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
		trail.end_cap_mode = Line2D.LINE_CAP_ROUND
		trail.z_index = 2
		if shared_road_mat:
			trail.material = shared_road_mat
		_chunks_root.add_child(trail)

	var footmat:=ShaderMaterial.new()
	footmat.shader=preload("res://world/missions/footpath.gdshader")
	preload("res://world/missions/surface_relief.gd").bind_ground(footmat)
	var foot_tint:=_biome_tint()
	footmat.set_shader_parameter("road_tint",Vector3(foot_tint.r,foot_tint.g,foot_tint.b))
	for pts in _foot_trails:
		if pts.size()<2:continue
		var foot:=Line2D.new()
		foot.name="EcologyFootpath"
		foot.points=pts;foot.width=31.
		foot.default_color=Color.WHITE if road_tex else Color("#8e7449")
		if road_tex:
			foot.texture=road_tex;foot.texture_mode=Line2D.LINE_TEXTURE_TILE
		foot.joint_mode=Line2D.LINE_JOINT_ROUND
		foot.begin_cap_mode=Line2D.LINE_CAP_ROUND;foot.end_cap_mode=Line2D.LINE_CAP_ROUND
		var taper:=Curve.new();taper.add_point(Vector2(0.,.28));taper.add_point(Vector2(.23,1.));taper.add_point(Vector2(.78,.87));taper.add_point(Vector2(1.,.28))
		foot.width_curve=taper
		foot.z_index=1
		foot.material=footmat
		_chunks_root.add_child(foot)

	# 1:1 scale props (lobby atlas regions + clean comic-ink jungle props)
	if is_instance_valid(_props_root):
		_props_root.queue_free()
	_props_root = Node2D.new()
	_props_root.name = "Props"
	_props_root.z_index = 0
	_props_root.y_sort_enabled = true
	add_child(_props_root)
	for pts in _site_trails:
		if pts.size()<2:continue
		var track_base:=Line2D.new();track_base.name="SiteTrackEarth";track_base.points=pts;track_base.width=74.
		track_base.default_color=Color("#92734b48")
		track_base.joint_mode=Line2D.LINE_JOINT_ROUND
		track_base.begin_cap_mode=Line2D.LINE_CAP_ROUND;track_base.end_cap_mode=Line2D.LINE_CAP_ROUND
		track_base.z_index=-7;_props_root.add_child(track_base)
		var approach:=Line2D.new();approach.name="SiteAccessTrack";approach.points=pts;approach.width=68.
		approach.default_color=Color.WHITE if road_tex else Color("#8e7449")
		if road_tex:
			approach.texture=road_tex;approach.texture_mode=Line2D.LINE_TEXTURE_TILE
		approach.joint_mode=Line2D.LINE_JOINT_ROUND
		approach.begin_cap_mode=Line2D.LINE_CAP_ROUND;approach.end_cap_mode=Line2D.LINE_CAP_ROUND
		approach.z_index=-6
		if shared_road_mat:approach.material=shared_road_mat
		_props_root.add_child(approach)
	_canopy_entries.clear()

	var sway_shader := load("res://world/missions/foliage_sway.gdshader") as Shader
	var shared_palm_mat: ShaderMaterial = null
	var shared_bush_mat: ShaderMaterial = null
	if sway_shader != null:
		shared_palm_mat = ShaderMaterial.new()
		shared_palm_mat.shader = sway_shader
		shared_palm_mat.set_shader_parameter("sway_strength", 4.0)
		shared_palm_mat.set_shader_parameter("sway_speed", 1.4)
		_airlift_materials.append(shared_palm_mat)
		_wind_materials.append(shared_palm_mat)
		shared_bush_mat=ShaderMaterial.new()
		shared_bush_mat.shader=sway_shader
		shared_bush_mat.set_shader_parameter("sway_strength",2.3)
		shared_bush_mat.set_shader_parameter("sway_speed",1.65)
		_airlift_materials.append(shared_bush_mat);_wind_materials.append(shared_bush_mat)

	var native_svg_cache: Dictionary = {}
	var atlas_cache: Dictionary = {}

	for pr in _props:
		var tex_path := str(pr.get("tex", ""))
		if not pr.has("region") and not pr.has("site_index"):
			tex_path=FOLIAGE_VARIANTS.prop_path(tex_path,Vector2(pr.get("pos",Vector2.ZERO)),_mission_seed)
		var base_tex := _load_chunk_tex(tex_path)
		if base_tex == null:
			continue
		var tex: Texture2D = base_tex
		var logical_sc:float=float(pr.get("scale",0.6))
		var sc:float=logical_sc
		if not pr.has("region") and tex_path.ends_with(".png") and (tex_path.contains("/props/") or tex_path.contains("/vn_lobby_style/")):
			var native: Texture2D = null
			if native_svg_cache.has(tex_path):
				native = native_svg_cache[tex_path] as Texture2D
			else:
				var native_path:=tex_path.get_basename()+".svg"
				if ResourceLoader.exists(native_path):
					native=_load_chunk_tex(native_path)
				native_svg_cache[tex_path] = native
			if native:
				tex=native
				sc=logical_sc*float(base_tex.get_width())/maxf(1.0,float(native.get_width()))
		if pr.has("region"):
			var reg: Rect2 = pr["region"]
			var atlas_key := "%s:%s" % [tex_path, str(reg)]
			var atlas_tex: AtlasTexture = atlas_cache.get(atlas_key, null)
			if atlas_tex == null:
				atlas_tex = AtlasTexture.new()
				atlas_tex.atlas = base_tex
				atlas_tex.region = reg
				atlas_cache[atlas_key] = atlas_tex
			tex = atlas_tex
			if pr.has("target_w"):
				sc = float(pr["target_w"]) / maxf(reg.size.x, 1.0)
		if not pr.has("region") and pr.has("target_w"):
			sc=float(pr["target_w"])/maxf(1.,float(tex.get_width()))
		var p_pos: Vector2 = pr.get("pos", Vector2.ZERO)
		var rot: float = float(pr.get("rot", 0.0))
		if str(pr.get("kind",""))=="rock":rot=wrapf(rot,-.18,.18)
		var zi: int = int(pr.get("z_index", -2))
		var solid: bool = bool(pr.get("solid", true))
		var has_shadow: bool = bool(pr.get("shadow", solid))
		var is_palm: bool = str(pr.get("kind",""))=="palm" or tex_path.contains("vn_palm")

		var palm_mat: ShaderMaterial = shared_palm_mat if is_palm else (shared_bush_mat if str(pr.get("kind",""))=="bush" else null)


		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = true
		spr.position = p_pos
		spr.scale = Vector2(sc, sc)
		spr.rotation = rot
		spr.flip_h=bool(pr.get("flip_h",false))
		spr.modulate = Color.WHITE
		spr.z_index = 15 if is_palm else (int(pr.get("ground_z",-8)) if bool(pr.get("ground_art",false)) else 0)
		if bool(pr.get("ground_art",false)):spr.scale.y*=float(pr.get("ground_stretch_y",1.))
		if pr.has("site_index"):
			spr.set_meta("mission_site_index",int(pr.site_index))
			spr.set_meta("mission_site_role",str(pr.site_role))
			if pr.has("site_anchor_y"):spr.offset.y=tex.get_height()*(.5-float(pr.site_anchor_y))
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if palm_mat != null:
			spr.material = palm_mat
		_props_root.add_child(spr)
		if solid and has_shadow:
			GameGroundShadow.attach(_props_root,spr,str(pr.get("kind","")),-3)
		if is_palm or str(pr.get("kind",""))=="bush":
			_register_reactive(p_pos,{"sprite":spr,"palm":is_palm})

		if is_palm:
			var canopy_idx := _canopy_entries.size()
			var area := Area2D.new()
			area.name = "CanopyFadeArea_%d" % canopy_idx
			area.position = p_pos
			area.collision_layer = 0
			area.monitorable = false
			area.monitoring = true
			area.add_to_group("tree_canopy")
			var acs := CollisionShape2D.new()
			var circle := CircleShape2D.new()
			circle.radius = 80.0 * maxf(logical_sc, 0.5)
			acs.shape = circle
			area.add_child(acs)
			_canopy_entries.append({
				"sprite": spr,
				"area": area,
				"overlaps": 0,
				"tween": null,
			})
			area.body_entered.connect(func(body: Node) -> void:
				if not _is_player_body(body):
					return
				var entry: Dictionary = _canopy_entries[canopy_idx]
				entry["overlaps"] = int(entry.get("overlaps", 0)) + 1
				_canopy_entries[canopy_idx] = entry
				if int(entry["overlaps"]) == 1:
					set_canopy_faded(canopy_idx, true)
			)
			area.body_exited.connect(func(body: Node) -> void:
				if not _is_player_body(body):
					return
				var entry: Dictionary = _canopy_entries[canopy_idx]
				entry["overlaps"] = maxi(0, int(entry.get("overlaps", 0)) - 1)
				_canopy_entries[canopy_idx] = entry
				if int(entry["overlaps"]) == 0:
					set_canopy_faded(canopy_idx, false)
			)
			_props_root.add_child(area)


func _build_ponds() -> void:
	if is_instance_valid(_ponds_root):
		_ponds_root.queue_free()
	_ponds_root = Node2D.new()
	_ponds_root.name = "Ponds"
	_ponds_root.z_index = -8
	add_child(_ponds_root)

	if _ponds.is_empty():
		return

	var pond_shader := load("res://world/missions/pond.gdshader") as Shader
	var water_tex := _load_chunk_tex("res://assets/missions/terrain/river_water.png")
	var lily_tex := _load_chunk_tex("res://assets/missions/foliage/lily.svg")
	var lily_flower_tex := _load_chunk_tex("res://assets/missions/foliage/lily_flower.svg")
	var reed_tex := _load_chunk_tex("res://assets/missions/foliage/reeds.svg")
	var shared_shallow_mat: ShaderMaterial = null
	var shared_deep_mat: ShaderMaterial = null
	var shared_swamp_mat: ShaderMaterial = null
	if pond_shader != null and water_tex != null:
		shared_shallow_mat = ShaderMaterial.new()
		shared_shallow_mat.shader = pond_shader
		shared_shallow_mat.set_shader_parameter("water_tex", water_tex)
		shared_shallow_mat.set_shader_parameter("water_tint", Color(1.12, 1.02, 0.72, 0.96))
		shared_shallow_mat.set_shader_parameter("ripple_speed", 0.025)
		shared_shallow_mat.set_shader_parameter("tile_size", 240.0)
		shared_deep_mat = ShaderMaterial.new()
		shared_deep_mat.shader = pond_shader
		shared_deep_mat.set_shader_parameter("water_tex", water_tex)
		shared_deep_mat.set_shader_parameter("water_tint", Color(0.83, 1.00, 0.95, 1.0))
		shared_deep_mat.set_shader_parameter("ripple_speed", 0.035)
		shared_deep_mat.set_shader_parameter("tile_size", 220.0)
		shared_swamp_mat = ShaderMaterial.new()
		shared_swamp_mat.shader = pond_shader
		shared_swamp_mat.set_shader_parameter("water_tex", water_tex)
		shared_swamp_mat.set_shader_parameter("water_tint", Color(0.92, 1.00, 0.80, 1.0))
		shared_swamp_mat.set_shader_parameter("ripple_speed", 0.035)
		shared_swamp_mat.set_shader_parameter("tile_size", 220.0)

	for pi in range(_ponds.size()):
		var pond: Dictionary = _ponds[pi]
		var pts: PackedVector2Array = pond.get("pts", PackedVector2Array())
		if pts.size() < 3:
			continue
		var ppos: Vector2 = pond.get("pos", Vector2.ZERO)
		var is_deep: bool = bool(pond.get("is_deep", true))

		var holder := Node2D.new()
		holder.name = "Pond_%d" % pi
		holder.position = ppos
		_ponds_root.add_child(holder)

		# Layer 1: outer wet silt/bank
		var bank := Polygon2D.new()
		bank.polygon = _shore_profile(pts,1.16,pi,.055)
		bank.color = Color(0.27, 0.26, 0.17, 0.88)
		holder.add_child(bank)
		_paint_pond_bank_facets(holder,pts,pi)

		# Layer 2: shallow water transition
		var shallow := Polygon2D.new()
		shallow.polygon = _shore_profile(pts,1.065,pi,.026)
		shallow.color = Color.WHITE
		if shared_shallow_mat != null:
			shallow.material = shared_shallow_mat
		else:
			shallow.color = Color(0.24, 0.38, 0.30, 0.72)
		holder.add_child(shallow)

		# Layer 3: inner water
		var inner := Polygon2D.new()
		inner.polygon = _shore_profile(pts,.955,pi,.026)
		inner.color = Color.WHITE
		if shared_deep_mat != null:
			inner.material = shared_deep_mat if is_deep else shared_swamp_mat
		else:
			inner.color = Color(0.14, 0.30, 0.28, 0.94) if is_deep else Color(0.20, 0.33, 0.22, 0.88)
		holder.add_child(inner)
		_decorate_pond_shore(holder,pts,pi)

		# Preserve each procedural seed's position, rotation and size, but
		# use actual reference-style art instead of raw geometric placeholders.
		var lilies:Array=pond.get("lilies",[])
		for lily in lilies:
			var tex: Texture2D = lily_flower_tex if bool(lily.get("has_flower",false)) else lily_tex
			if not tex:continue
			var pad:=Sprite2D.new()
			pad.position=lily.get("pos",Vector2.ZERO)
			pad.rotation=float(lily.get("rot",0.0))
			pad.texture=tex
			pad.scale=Vector2.ONE*float(lily.get("radius",11.0))*2.0/tex.get_width()
			pad.z_index=2 # Pond foliage must cover ground-level mission marks.
			holder.add_child(pad)
		for reed in pond.get("reeds",[]):
			if not reed_tex:continue
			var tuft:=Sprite2D.new()
			tuft.texture=reed_tex
			tuft.position=reed.get("pos",Vector2.ZERO)
			tuft.offset=Vector2(0,-reed_tex.get_height()*.43)
			tuft.scale=Vector2.ONE*float(reed.get("scale",1.0))*27.0/reed_tex.get_height()
			tuft.rotation=clampf(float(reed.get("rot",0.0)),-.17,.17)
			tuft.z_index=2
			holder.add_child(tuft)

		# Deep ponds are wadeable for operatives, not vehicle shortcuts.
		var area := Area2D.new()
		area.name = "DeepPondWade" if is_deep else "SwampArea"
		area.add_to_group("deep_water_wade" if is_deep else "swamp_water")
		var acp := CollisionPolygon2D.new();acp.polygon = pts;area.add_child(acp)
		TerrainSurface.configure(area,"deep_water" if is_deep else "swamp",.25 if is_deep else .55)
		if is_deep:area.collision_mask=2|4
		holder.add_child(area)


# Art-only shoreline contour. Water geometry, navigation, ford positions
# and deterministic mission topology remain the original procedural plan.
func _shore_profile(pts:PackedVector2Array,s:float,seed_offset:int,irregularity:float)->PackedVector2Array:
	var out:=PackedVector2Array()
	for i in range(pts.size()):
		var p:=pts[i]
		var a:=TAU*float(i)/maxf(1,pts.size())
		var detail:=sin(a*5.+seed_offset*1.7)*.65+sin(a*9.-seed_offset)*.35
		out.append(p*(s+detail*irregularity))
	return out

# Small angular bevels along banks, matching the inked stone/soil facets
# in the approved environment sheet. No large flat repeated ribbon.
func _make_facet_mesh(parent:Node2D,verts:PackedVector2Array,colors:PackedColorArray,mesh_name:String)->void:
	if verts.size()<3:return
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_COLOR]=colors
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var inst:=MeshInstance2D.new();inst.mesh=mesh;inst.name=mesh_name;parent.add_child(inst)

func _facet_tri(verts:PackedVector2Array,colors:PackedColorArray,a:Vector2,b:Vector2,c:Vector2,col:Color)->void:
	verts.append_array(PackedVector2Array([a,b,c]));colors.append_array(PackedColorArray([col,col,col]))

func _paint_pond_bank_facets(holder:Node2D,pts:PackedVector2Array,seed_offset:int)->void:
	var outer:=_shore_profile(pts,1.17,seed_offset,.055)
	var inner:=_shore_profile(pts,1.025,seed_offset,.027)
	var verts:=PackedVector2Array();var cols:=PackedColorArray()
	var palette:=[Color("#685b38"),Color("#756541"),Color("#786b43"),Color("#605632")]
	var rng:=RandomNumberGenerator.new();rng.seed=_mission_seed+301*seed_offset+172
	for i in range(pts.size()):
		var k:=(i+1)%pts.size();var a:=outer[i];var b:=outer[k];var c:=inner[k];var d:=inner[i]
		var middle:=a.lerp(b,rng.randf_range(.35,.65)).lerp(d.lerp(c,.5),rng.randf_range(.07,.22))
		var col:Color=palette[rng.randi_range(0,palette.size()-1)]
		_facet_tri(verts,cols,a,middle,d,col.darkened(.06))
		_facet_tri(verts,cols,middle,b,c,col)
		_facet_tri(verts,cols,middle,c,d,col.lightened(.035))
	_make_facet_mesh(holder,verts,cols,"PondBankFacets")

func _paint_river_bank_facets(holder:Node2D,pts:PackedVector2Array,w:float,profile:Curve,seed_offset:int)->void:
	var verts:=PackedVector2Array();var cols:=PackedColorArray()
	var palette:=[Color("#6b6342"),Color("#736848"),Color("#756b48"),Color("#696142")]
	var rng:=RandomNumberGenerator.new();rng.seed=_mission_seed+211*seed_offset+1571
	var length:=0.0
	for i in range(pts.size()-1):length+=pts[i].distance_to(pts[i+1])
	var along:=0.0
	for i in range(pts.size()-1):
		var a:=pts[i];var b:=pts[i+1];var l:=a.distance_to(b)
		if l<.5:continue
		var na:=(pts[mini(i+1,pts.size()-1)]-pts[maxi(0,i-1)]).normalized().orthogonal()
		var nb:=(pts[mini(i+2,pts.size()-1)]-pts[i]).normalized().orthogonal()
		var fa:=profile.sample(along/maxf(1.,length));var fb:=profile.sample((along+l)/maxf(1.,length))
		for sign_side in [-1.,1.]:
			# Keep the existing maximum visible bank/deck measurement.
			# Vary the sediment shoulders, feather the outside and avoid a
			# hard repeating strip of opaque triangular facets.
			var phase:=float(seed_offset)*1.8+float(sign_side)*2.1
			var oa:Vector2=a+na*sign_side*((w+43.)*.5*fa+sin(float(i)*1.23+phase)*5.)
			var ob:Vector2=b+nb*sign_side*((w+43.)*.5*fb+sin(float(i+1)*1.23+phase)*5.)
			var ia:Vector2=a+na*sign_side*((w+7.)*.5*fa)
			var ib:Vector2=b+nb*sign_side*((w+7.)*.5*fb)
			var ma:=oa.lerp(ia,.52);var mb:=ob.lerp(ib,.52)
			var c:Color=palette[rng.randi_range(0,palette.size()-1)]
			var mid:=c;mid.a=.40+rng.randf_range(-.04,.04)
			var sand:=c.lightened(.025);sand.a=.53
			var fade:=c;fade.a=.04
			for q in [oa,ob,mb,oa,mb,ma,ma,mb,ib,ma,ib,ia]:verts.append(q)
			for shade in [fade,fade,mid,fade,mid,mid,mid,mid,sand,mid,sand,sand]:cols.append(shade)
		along+=l
	_make_facet_mesh(holder,verts,cols,"RiverBankFacets_%d"%seed_offset)


func _shore_sprite(parent:Node2D,tex_name:String,pos:Vector2,height:float,mirrored:bool)->void:
	var tex:=_load_chunk_tex("res://assets/missions/foliage/%s.png"%tex_name)
	if not tex:return
	var spr:=Sprite2D.new();spr.texture=tex;spr.position=pos
	spr.offset=Vector2(0,-tex.get_height()*.42)
	spr.scale=Vector2.ONE*height/tex.get_height();spr.flip_h=mirrored
	spr.z_index=2;parent.add_child(spr)
	# New shoreline vegetation obeys the same damage and fire system as groves.
	if tex_name in ["approved_bush","approved_fern","approved_bamboo","approved_palm"]:
		_register_reactive(to_local(parent.to_global(pos)),{"sprite":spr,"palm":tex_name=="approved_palm"})

func _decorate_pond_shore(holder:Node2D,pts:PackedVector2Array,pi:int)->void:
	var rng:=RandomNumberGenerator.new();rng.seed=_mission_seed+pi*317+8901
	for j in range(4):
		var i:=int(float(j)*pts.size()/4.0+rng.randf_range(0,pts.size()*.15))%pts.size()
		var p:=pts[i];var outward:=p.normalized();var tangent:=outward.orthogonal()
		_shore_sprite(holder,"approved_stone",p*1.07,31.+rng.randf_range(0,15),j%2==0)
		_shore_sprite(holder,"approved_fern",p*1.17+tangent*17.,31.+rng.randf_range(0,10),j%2!=0)
		if j%2==0:_shore_sprite(holder,"approved_bush",p*1.24-tangent*24.,44.+rng.randf_range(0,12),true)


func _build_rivers() -> void:
	if is_instance_valid(_rivers_root):
		_rivers_root.queue_free()
	_rivers_root = Node2D.new()
	_rivers_root.name = "Rivers"
	_rivers_root.z_index = -8
	add_child(_rivers_root)

	if _rivers.is_empty():
		return

	var river_shader := load("res://world/missions/river.gdshader") as Shader
	var river_water_tex := _load_chunk_tex("res://assets/missions/terrain/river_water.png")
	var shared_river_mat: ShaderMaterial = null
	if river_shader != null and river_water_tex != null:
		shared_river_mat = ShaderMaterial.new()
		shared_river_mat.shader = river_shader
		shared_river_mat.set_shader_parameter("water_tex", river_water_tex)
	var river_body := StaticBody2D.new()
	river_body.name = "RiverColliders"
	river_body.add_to_group("river_water")
	river_body.add_to_group("wade_water_blocker")
	var wading:=Area2D.new();wading.name="RiverWadeArea";wading.add_to_group("deep_water_wade")
	TerrainSurface.configure(wading,"deep_water",.25);wading.collision_mask=2|4

	# Soft bank silt is painted into splat_tex; render only the wavy water Line2D
	for ri in range(_rivers.size()):
		var river: Dictionary = _rivers[ri]
		var pts: PackedVector2Array = river.get("points", PackedVector2Array())
		if pts.size() < 2:
			continue
		var w := float(river.get("width", 90.0))

		# Continuously varying banks; widened only on the art layer, so the
		# traversable ford/collision dimensions are unmodified.
		var profile:=Curve.new();profile.min_value=.12;profile.max_value=2.2
		var total:=0.0
		for k in range(pts.size()-1):total+=pts[k].distance_to(pts[k+1])
		var traversed:=0.0
		for k in range(pts.size()):
			if k>0:traversed+=pts[k-1].distance_to(pts[k])
			profile.add_point(Vector2(clampf(traversed/maxf(total,1.),0.,1.),RiverGenerator.width_at(river,k)/w))

		for bank_layer in range(2):
			var shore:=Line2D.new();shore.name="Shore_%d_%d"%[ri,bank_layer];shore.points=pts
			shore.width=w+(49.0 if bank_layer==0 else 31.0);shore.width_curve=profile
			shore.default_color=Color(.31,.30,.21,.38) if bank_layer==0 else Color(.44,.41,.29,.71)
			shore.joint_mode=Line2D.LINE_JOINT_ROUND;shore.begin_cap_mode=Line2D.LINE_CAP_ROUND;shore.end_cap_mode=Line2D.LINE_CAP_ROUND
			shore.z_index=0;_rivers_root.add_child(shore)
		_paint_river_bank_facets(_rivers_root,pts,w,profile,ri)
		var water := Line2D.new()
		water.name = "RiverWater_%d" % ri
		water.points = pts
		water.width = w + 18.0
		water.width_curve=profile
		water.default_color = Color.WHITE
		water.joint_mode = Line2D.LINE_JOINT_ROUND
		water.begin_cap_mode = Line2D.LINE_CAP_ROUND
		water.end_cap_mode = Line2D.LINE_CAP_ROUND
		water.texture_mode = Line2D.LINE_TEXTURE_TILE
		if river_water_tex != null:
			water.texture = river_water_tex
		water.z_index = 1
		if shared_river_mat != null:
			water.material = shared_river_mat
		_rivers_root.add_child(water)
		var headwater:=pts[0];var tangent:=(pts[1]-headwater).normalized();var side_vec:=tangent.orthogonal()
		# Shallow spring/rock pool at the inland start. No new navigation
		# obstacle: it is small and shallow, bounded by the channel itself.
		var spring:=Polygon2D.new();var spring_pts:=PackedVector2Array()
		for j in range(10):
			var angle:=TAU*float(j)/10.
			var rad:=RiverGenerator.width_at(river,0)*(.62+.08*sin(float(j)*1.8))
			spring_pts.append(headwater+Vector2.from_angle(angle)*rad)
		spring.polygon=spring_pts;spring.color=Color("#405c40");spring.z_index=0;_rivers_root.add_child(spring)
		_shore_sprite(_rivers_root,"approved_stone",headwater-tangent*18.+side_vec*13.,33.,false)
		_shore_sprite(_rivers_root,"approved_fern",headwater-tangent*25.-side_vec*19.,32.,true)
		var shore_rng:=RandomNumberGenerator.new();shore_rng.seed=_mission_seed+ri*617+9014
		var distance_since:=0.
		for k in range(1,pts.size()-1):
			distance_since+=pts[k].distance_to(pts[k-1])
			if distance_since<135.:continue
			distance_since=0.
			if RiverGenerator.is_in_ford([river],pts[k]):continue
			var n:=(pts[k+1]-pts[k-1]).normalized().orthogonal()*(1.0 if shore_rng.randf()<.5 else -1.0)
			var at:=pts[k]+n*(RiverGenerator.width_at(river,k)*.62+25.)
			var road_near:=false
			for trail in _trails:
				for k2 in range(trail.size()-1):
					if Geometry2D.get_closest_point_to_segment(at,trail[k2],trail[k2+1]).distance_to(at)<110.:road_near=true;break
				if road_near:break
			if road_near or RiverMargins.contains(_shore_margins,at,18.):continue
			_shore_sprite(_rivers_root,"approved_stone",at,shore_rng.randf_range(25,38),k%2==0)
			_shore_sprite(_rivers_root,"approved_fern",at+n*25.+n.orthogonal()*20.,shore_rng.randf_range(30,40),k%2!=0)
			if shore_rng.randf()<.55:_shore_sprite(_rivers_root,"approved_bush",at+n*48.,shore_rng.randf_range(42,56),k%2==0)

		# Clip the actual deep-water collision strips against the exact crossing
		# polygon. An oblique bridge is not a giant axis-aligned hole.
		var cutouts:Array[PackedVector2Array]=[]
		for f in river.get("fords",[]):cutouts.append(RiverGenerator.crossing_polygon(f))
		for i in range(pts.size()-1):
			var a:=pts[i];var b:=pts[i+1];var seg_len:=a.distance_to(b)
			var local_width:=RiverGenerator.width_at(river,i,.5)
			if seg_len<4.0 or local_width<32.0:continue
			var along:Vector2=(b-a).normalized();var na:=along.orthogonal()
			var qa:=a-along*3.;var qb:=b+along*3.
			# Preserve the existing narrow solid channel for vehicles;
			# a full-width trigger slows infantry and leaves actual crossings open.
			for width_factor in [.36,.50]:
				var wa:float=RiverGenerator.width_at(river,i)*width_factor;var wb:float=RiverGenerator.width_at(river,i+1)*width_factor
				var pieces:Array[PackedVector2Array]=[PackedVector2Array([qa-na*wa,qb-na*wb,qb+na*wb,qa+na*wa])]
				for mask in cutouts:
					var bounds:=Rect2(mask[0],Vector2.ZERO)
					for v in mask:bounds=bounds.expand(v)
					if not bounds.grow(local_width+16.).has_point(a.lerp(b,.5)):continue
					var remaining:Array[PackedVector2Array]=[]
					for poly in pieces:remaining.append_array(Geometry2D.clip_polygons(poly,mask))
					pieces=remaining
					if pieces.is_empty():break
				for poly in pieces:
					if poly.size()<3 or absf(Geometry2D.triangulate_polygon(poly).size())<3:continue
					var cp:=CollisionPolygon2D.new();cp.polygon=poly
					if width_factor<.4:river_body.add_child(cp)
					else:wading.add_child(cp)

		# Visuals & trigger zones for fords and bridges
		var fords: Array = river.get("fords", [])
		for fi in range(fords.size()):
			var f: Dictionary = fords[fi]
			var fpos: Vector2 = f.get("pos", Vector2.ZERO)
			var fdir: Vector2 = f.get("dir", Vector2.RIGHT).normalized()
			var fw := float(f.get("width", w + 28.0))
			var flen := float(f.get("length", 150.0))
			var is_bridge := bool(f.get("is_bridge", false))

			var holder := Node2D.new()
			holder.name = ("Bridge_%d_%d" if is_bridge else "Ford_%d_%d") % [ri, fi]
			holder.position = Vector2(f.get("bridge_center",fpos)) if is_bridge else fpos
			# The procedural route is undirected: the bridge art must not turn
			# upside-down just because a trail was generated from its other end.
			var visual_axis:=Vector2(f.get("bridge_dir",fdir.orthogonal())).normalized()
			if visual_axis.x < -.0001 or (absf(visual_axis.x) <= .0001 and visual_axis.y < 0.):visual_axis=-visual_axis
			holder.rotation = visual_axis.angle() if is_bridge else fdir.angle()+PI*.5
			holder.z_index = 2 if is_bridge else 1
			_rivers_root.add_child(holder)

			var hw := fw * 0.5
			var hl := flen * 0.5
			if is_bridge:
				var span:float=float(f.get("bridge_span",fw+30.))
				var deck_width:float=float(f.get("deck_width",86.))
				holder.set_meta("bridge_span",span);holder.set_meta("deck_width",deck_width)
				_paint_road_bridge(holder,span,deck_width)

			else:
				# Broken sandbars rather than a conspicuous rectangular tint.
				# The seamless water shader below is still visible; this is only
				# an artistic visual indicator for the existing slowdown area.
				var shallow:=Polygon2D.new()
				shallow.polygon=PackedVector2Array([Vector2(-hw,-hl*.45),Vector2(-hw*.62,-hl*.53),Vector2(-hw*.26,-hl*.35),Vector2(hw*.22,-hl*.52),Vector2(hw*.62,-hl*.36),Vector2(hw,-hl*.46),Vector2(hw,hl*.38),Vector2(hw*.55,hl*.46),Vector2(hw*.15,hl*.26),Vector2(-hw*.28,hl*.43),Vector2(-hw*.64,hl*.30),Vector2(-hw,hl*.44)])
				shallow.color=Color(.55,.48,.30,.34);holder.add_child(shallow)
				for k in range(5):
					var pebble:=Polygon2D.new();pebble.name="FordPebble_%d"%k;var x:=lerpf(-hw*.72,hw*.72,float(k)/4.)
					var y:=sin(float(k)*2.1)*9.0;var r:=4.+float(k%3)*1.3
					pebble.polygon=PackedVector2Array([Vector2(x-r,y),Vector2(x-r*.48,y-r*.50),Vector2(x+r*.60,y-r*.62),Vector2(x+r,y+r*.25),Vector2(x,y+r*.64)])
					pebble.color=Color(.49,.46,.31,.67);pebble.z_index=1;holder.add_child(pebble)


				var area := Area2D.new()
				area.name = "FordArea"
				area.monitorable = false
				area.add_to_group("river_ford")
				var acs := CollisionShape2D.new()
				var arect := RectangleShape2D.new()
				arect.size = Vector2(fw, flen * 0.85)
				acs.shape = arect
				area.add_child(acs)
				TerrainSurface.configure(area,"river_ford",.60)
				holder.add_child(area)

	if river_body.get_child_count() > 0:
		_rivers_root.add_child(river_body)
	else:
		river_body.free()
	if wading.get_child_count()>0:_rivers_root.add_child(wading)
	else:wading.free()


# Scalable illustrated bridge visual: the same ochre/cream/black faceted
# art as the supplied reference, drawn to fit each generated river crossing.
# This is a purely virtual game prop; no real-world construction model.
func _bridge_quad_into(verts:PackedVector2Array,cols:PackedColorArray,points:PackedVector2Array,color:Color)->void:
	if points.size()<3:return
	var idx:=Geometry2D.triangulate_polygon(points)
	for i in idx:
		verts.append(points[i])
		cols.append(color)

func _paint_road_bridge(holder:Node2D,span:float,deck_width:float)->void:
	var x:=span*.5;var y:=deck_width*.5
	var ink:=Color("#1c2015");var wood:=Color("#a77b45");var top:=Color("#d0a76a")
	# These vectors are defined in CAMERA/world axes, not in road axes.
	# A bridge rotated toward any compass direction still has an upward
	# post, an underside facing screen-down, and a down-right shadow.
	var drop:=Vector2(1.,5.).rotated(-holder.rotation)
	var cast:=(Vector2(GameGroundShadow.current_sky().direction)*13.*float(GameGroundShadow.current_sky().length)).rotated(-holder.rotation)
	var lift:=Vector2(0.,-13.).rotated(-holder.rotation)
	var corners:=PackedVector2Array([Vector2(-x-2.,-y-2.),Vector2(x+2.,-y-2.),Vector2(x+2.,y+2.),Vector2(-x-2.,y+2.)])
	var shadow:=PackedVector2Array();var footing:=PackedVector2Array()
	for corner in corners:
		shadow.append(corner);shadow.append(corner+cast)
		footing.append(corner);footing.append(corner+drop)
	var bridge_shadow:=Polygon2D.new()
	bridge_shadow.polygon=Geometry2D.convex_hull(shadow)
	bridge_shadow.color=Color(.08,.10,.045,1.)
	bridge_shadow.modulate.a=.26
	bridge_shadow.set_meta("shadow_day_alpha",.26)
	bridge_shadow.set_meta("bridge_footprint",corners)
	holder.add_child(bridge_shadow)
	bridge_shadow.add_to_group(GameGroundShadow.GROUP)
	var verts:=PackedVector2Array();var cols:=PackedColorArray()
	_bridge_quad_into(verts,cols,Geometry2D.convex_hull(footing),ink)
	_bridge_quad_into(verts,cols,corners,ink)
	var count:=maxi(4,int(round(span/14.0)));var plank:=span/count
	for i in range(count):
		var start:float=-x+i*plank;var end:float=start+plank-1.6
		var shade:=wood.lightened(.10 if i%3==0 else .03) if i%2==0 else wood.darkened(.12)
		_bridge_quad_into(verts,cols,PackedVector2Array([Vector2(start,-y+2.),Vector2(end,-y+2.),Vector2(end,y-1.),Vector2(start,y-1.)]),shade)
		_bridge_quad_into(verts,cols,PackedVector2Array([Vector2(start,-y+2.),Vector2(end,-y+2.),Vector2(end,-y+5.),Vector2(start,-y+5.)]),top)
	# Draw the far and then near fence. The rail elevation is always vertical
	# on screen; the footprint follows the road and stays the same size.
	for side in [-1.,1.]:
		var yy:float=side*(y-5.0)
		var posts:=maxi(2,int(ceil(span/55.)))
		for j in range(posts+1):
			var px:=lerpf(-x+4.,x-4.,float(j)/posts)
			var base:=Vector2(px,yy)
			var post_outline:=PackedVector2Array([base+Vector2(-4.,-4.),base+Vector2(4.,-4.),base+Vector2(4.,4.),base+Vector2(-4.,4.),base+Vector2(-4.,-4.)+lift,base+Vector2(4.,-4.)+lift,base+Vector2(4.,4.)+lift,base+Vector2(-4.,4.)+lift])
			_bridge_quad_into(verts,cols,Geometry2D.convex_hull(post_outline),ink)
			var width_vec:=Vector2(2.5,0.).rotated(-holder.rotation)
			_bridge_quad_into(verts,cols,PackedVector2Array([base-width_vec,base+width_vec,base+width_vec+lift,base-width_vec+lift]),wood)
			_bridge_quad_into(verts,cols,PackedVector2Array([base+lift+Vector2(-3.,-3.),base+lift+Vector2(3.,-3.),base+lift+Vector2(3.,3.),base+lift+Vector2(-3.,3.)]),top)
		var p0:=Vector2(-x+4.,yy)+lift
		var p1:=Vector2(x-4.,yy)+lift
		var rn:=(p1-p0).normalized().orthogonal()
		_bridge_quad_into(verts,cols,PackedVector2Array([p0-rn*3.5,p1-rn*3.5,p1+rn*3.5,p0+rn*3.5]),ink)
		_bridge_quad_into(verts,cols,PackedVector2Array([p0-rn*1.5,p1-rn*1.5,p1+rn*1.5,p0+rn*1.5]),top)
	_make_facet_mesh(holder,verts,cols,"BridgeMesh")


func _build_chunk_colliders() -> void:
	if is_instance_valid(_colliders_root):
		_colliders_root.queue_free()
	_colliders_root = StaticBody2D.new()
	_colliders_root.name = "ChunkColliders"
	add_child(_colliders_root)
	var water_body:=StaticBody2D.new();water_body.name="DeepPondColliders";water_body.add_to_group("wade_water_blocker");_colliders_root.add_child(water_body)

	for col in _chunk_colliders:
		# Passable terrain (river, marsh, trench, mud) is drawn on the tactical
		# map but never blocks the player and never cuts the navigation mesh.
		if bool(col.get("passable", false)):
			continue
		var ctype := str(col.get("type", "circle"))
		var cs := CollisionShape2D.new()
		cs.position = col.get("pos", Vector2.ZERO)
		if ctype == "circle":
			var circle := CircleShape2D.new()
			circle.radius = float(col.get("radius", 60.0))
			cs.shape = circle
		else:
			var rect := RectangleShape2D.new()
			rect.size = col.get("size", Vector2(120.0, 60.0))
			cs.shape = rect
			cs.rotation = float(col.get("rot", 0.0))
		if str(col.get("kind",""))=="water":water_body.add_child(cs)
		else:_colliders_root.add_child(cs)


func _build_collision_perimeter() -> void:
	if not walls:
		return
	for c in walls.get_children():
		c.queue_free()

	var w := MissionGenerator.MAP_WIDTH
	var h := MissionGenerator.MAP_HEIGHT
	var t := 120.0
	_add_wall(Vector2(w * 0.5, -t * 0.5), Vector2(w + t * 2.0, t))
	_add_wall(Vector2(w * 0.5, h + t * 0.5), Vector2(w + t * 2.0, t))
	_add_wall(Vector2(-t * 0.5, h * 0.5), Vector2(t, h + t * 2.0))
	_add_wall(Vector2(w + t * 0.5, h * 0.5), Vector2(t, h + t * 2.0))


func _add_wall(center: Vector2, size: Vector2) -> void:
	if not walls:
		return
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	col.shape = rect
	col.position = center
	walls.add_child(col)


func _build_pads() -> void:
	if is_instance_valid(_pads_root):
		_pads_root.queue_free()
	_pads_root = Node2D.new()
	_pads_root.name = "Pads"
	_pads_root.z_index = -5
	add_child(_pads_root)
	_make_helipad(landing_pos, "H", Color(0.92, 0.88, 0.72, 0.52))
	# Extraction uses the mission ground marks and its physical console only.


func _make_helipad(center: Vector2, glyph: String, col: Color) -> void:
	var pad := Node2D.new()
	pad.position = center
	_pads_root.add_child(pad)

	var disc := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(32):
		var a := TAU * float(i) / 32.0
		pts.append(Vector2(cos(a) * 96.0, sin(a) * 96.0))
	disc.polygon = pts
	disc.color = Color(0.18, 0.17, 0.13, 0.22)
	pad.add_child(disc)

	var ring := Line2D.new()
	var rpts := PackedVector2Array()
	for i in range(33):
		var a := TAU * float(i) / 32.0
		rpts.append(Vector2(cos(a) * 96.0, sin(a) * 96.0))
	ring.points = rpts
	ring.width = 5.5
	ring.default_color = col
	pad.add_child(ring)

	if glyph.is_empty():return
	var lbl := Label.new()
	lbl.text = glyph
	lbl.position = Vector2(-24.0, -34.0)
	lbl.size = Vector2(48.0, 68.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 50)
	lbl.add_theme_color_override("font_color", col)
	pad.add_child(lbl)


## Carves the solid terrain (jungle, rock) out of the navigation mesh so
## zombies weave around the obstacles instead of walking into them.
func _build_navigation() -> void:
	if not nav_region:
		return
	var poly := NavigationPolygon.new()
	poly.agent_radius = 14.0
	var w := MissionGenerator.MAP_WIDTH
	var h := MissionGenerator.MAP_HEIGHT

	var source_geom := NavigationMeshSourceGeometryData2D.new()
	source_geom.add_traversable_outline(PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(w, 0.0),
		Vector2(w, h),
		Vector2(0.0, h)
	]))

	for col in _chunk_colliders:
		# Passable terrain (rivers, marsh) never cuts the navigation mesh.
		if bool(col.get("passable", false)):
			continue
		var hole := _make_nav_hole(col, 0.0)
		if hole.size() >= 3:
			# Avoid subpixel slivers where adjacent obstacle outlines intersect.
			for i in hole.size():
				hole[i] = hole[i].round()
			source_geom.add_obstruction_outline(hole)

	# A conservative full grove outline remains a navigation hole even
	# if the optional shortcut is cleared. Enemies can always follow
	# the principal paths rather than sticking at an unopened brush gate.
	for grove in _jungle_massifs:
		var outline:PackedVector2Array=PackedVector2Array(grove.poly)
		# A smoothed conservative navigation footprint avoids tiny sliver
		# edges between irregular, overlapping visual/physics lobes.
		# Border bushes reach outside the traversable map in nav only,
		# eliminating narrow strips behind the natural boundary.
		var snapped:=PackedVector2Array()
		for q in outline:
			if bool(grove.get("border",false)):
				if q.x<18.:q.x=-24.
				elif q.x>w-18.:q.x=w+24.
				if q.y<18.:q.y=-24.
				elif q.y>h-18.:q.y=h+24.
			snapped.append((q/6.).round()*6.)
		var hull:=Geometry2D.convex_hull(snapped)
		if hull.size()>1 and hull[0]==hull[-1]:hull.remove_at(hull.size()-1)
		if hull.size()>=3:source_geom.add_obstruction_outline(hull)
	for tree in _loose_tree_nav:
		var hole:=_make_nav_hole({"pos":tree.pos,"type":"circle","radius":tree.radius},0.,6)
		for j in hole.size():hole[j]=(hole[j]/4.).round()*4.
		source_geom.add_obstruction_outline(hole)
	NavigationServer2D.bake_from_source_geometry_data(poly, source_geom)
	_cleanup_navigation_raster_slivers(poly)
	nav_region.navigation_polygon = poly


# Clipper's triangulation can emit a path-only sliver whose two distinct
# vertices occupy one engine merge cell. Godot clamps the scale to .01,
# so lowering the project setting is not a fix. Canonicalize only those
# subcell vertices and omit collapsed polygons, preserving all other
# vertices, walkable geometry and physical/visual terrain.
func _cleanup_navigation_raster_slivers(poly:NavigationPolygon)->void:
	# Before the region's first server synchronization a map RID can
	# still report its default scale (1.0). Use the configured, clamped
	# values that will actually govern this freshly baked mesh.
	var cell:=float(ProjectSettings.get_setting("navigation/2d/default_cell_size",1.0))
	var scale_value:=maxf(.01,float(ProjectSettings.get_setting("navigation/2d/merge_rasterizer_cell_scale",.01)))
	var raster_cell:=maxf(.00001,cell*scale_value)
	var vertices:=poly.vertices
	var canonical:Dictionary={}
	var remap:=PackedInt32Array()
	remap.resize(vertices.size())
	var merged:=0
	for i in vertices.size():
		var key:=Vector2i((vertices[i]/raster_cell).floor())
		if canonical.has(key):
			remap[i]=int(canonical[key])
			merged+=1
		else:
			canonical[key]=i
			remap[i]=i
	if merged==0:return
	# Leave already valid meshes byte-for-byte unchanged. Only raster
	# cells implicated in an actual >2-edge collision are canonicalized.
	var occupancy:Dictionary={}
	var conflicted:Dictionary={}
	for i in poly.get_polygon_count():
		var polygon:=poly.get_polygon(i)
		for j in polygon.size():
			var a:=remap[polygon[j]]
			var b:=remap[polygon[(j+1)%polygon.size()]]
			var edge:=Vector2i(mini(a,b),maxi(a,b))
			var count:=int(occupancy.get(edge,0))+1
			occupancy[edge]=count
			if count>2:conflicted[a]=true;conflicted[b]=true
	if conflicted.is_empty():return
	for i in remap.size():
		if not conflicted.has(remap[i]):remap[i]=i
	var clean:Array[PackedInt32Array]=[]
	for i in poly.get_polygon_count():
		var indices:=PackedInt32Array()
		for index in poly.get_polygon(i):
			var id:=remap[index]
			if not indices.has(id):indices.append(id)
		if indices.size()>=3:clean.append(indices)
	poly.clear_polygons()
	for indices in clean:poly.add_polygon(indices)


func _make_nav_hole(col: Dictionary, inflate: float, segments: int = 8) -> PackedVector2Array:
	var pos: Vector2 = col.get("pos", Vector2.ZERO)
	var ctype := str(col.get("type", "circle"))
	var out := PackedVector2Array()
	if ctype == "circle":
		var r := float(col.get("radius", 60.0)) + inflate
		for i in range(segments):
			var a := TAU * float(i) / float(segments)
			out.append(pos + Vector2(cos(a) * r, sin(a) * r))
	else:
		var sz: Vector2 = col.get("size", Vector2(120.0, 60.0))
		var hw := sz.x * 0.5 + inflate
		var hh := sz.y * 0.5 + inflate
		var ang := float(col.get("rot", 0.0))
		var ca := cos(ang)
		var sa := sin(ang)
		var corners := [
			Vector2(-hw, -hh),
			Vector2(hw, -hh),
			Vector2(hw, hh),
			Vector2(-hw, hh)
		]
		for lp in corners:
			out.append(pos + Vector2(lp.x * ca - lp.y * sa, lp.x * sa + lp.y * ca))
	return out

# Delta actors use the existing bounded foliage spatial grid, never a full
# scene scan per actor. The returned point is a fictional scenery anchor.
func delta_game_anchor(world_point:Vector2)->Vector2:
	var p:=to_local(world_point)
	var cell:=Vector2i(floori(p.x/128.),floori(p.y/128.));var best:=180.*180.;var result:=Vector2.INF
	for x in range(cell.x-1,cell.x+2):
		for y in range(cell.y-1,cell.y+2):
			for id in _near_tree_grid.get(Vector2i(x,y),[]):
				if not _tree_draw_records.has(id):continue
				var rec:Dictionary=_tree_draw_records[id];var tf:Transform2D=rec.xf
				var candidate:=tf.origin+Vector2(0.,25.)
				var dist:=candidate.distance_squared_to(p)
				if dist<best and is_ground_mark_surface(to_global(candidate),12.):
					best=dist;result=to_global(candidate)
	return result
