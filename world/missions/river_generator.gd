class_name RiverGenerator
extends RefCounted

## Deterministic river generator for Vietnam HD1-style procedural maps.
## Traces 1-2 rivers along heightmap lowlands using A*, smooths them with
## Chaikin passes, places 1-3 fords/bridges per river, and paints bank silt
## into the terrain splat alpha channel.

const GRID_SIZE: int = 48


static func generate(
	seed_val:int,
	noise_data:Dictionary,
	clearing_centers:Array[Vector2],
	world_size:float=4800.0
)->Array[Dictionary]:
	var rng:=RandomNumberGenerator.new();rng.seed=seed_val+404
	var river_count:=rng.randi_range(1,2)
	var rivers:Array[Dictionary]=[]
	var used_cells:Array[Vector2i]=[]
	var height_img:Image=noise_data.get("height",null)
	var cell_size:=world_size/float(GRID_SIZE)
	for ri in range(river_count):
		# Every river chooses its own mouth edge and a remote INLAND source.
		# This permits N/S/E/W and diagonal flow instead of one shared axis.
		var chosen:=false
		for attempt in range(10):
			var edge:=rng.randi_range(0,3);var cross:=rng.randi_range(7,40)
			var start:=Vector2i.ZERO;var end:=Vector2i.ZERO
			match edge:
				0: end=Vector2i(GRID_SIZE-1,cross);start=Vector2i(rng.randi_range(6,19),rng.randi_range(6,41))
				1: end=Vector2i(cross,GRID_SIZE-1);start=Vector2i(rng.randi_range(6,41),rng.randi_range(6,19))
				2: end=Vector2i(0,cross);start=Vector2i(rng.randi_range(28,41),rng.randi_range(6,41))
				_: end=Vector2i(cross,0);start=Vector2i(rng.randi_range(6,41),rng.randi_range(28,41))
			var source_pos:Vector2=(Vector2(start)+Vector2(.5,.5))*cell_size
			var safe:=true
			for c in clearing_centers:
				if source_pos.distance_to(c)<300.:safe=false;break
			if not safe:continue
			var raw:=_trace_astar_path(start,end,height_img,clearing_centers,world_size,used_cells)
			if raw.size()<14:continue
			var heading:Vector2=(raw[-1]-raw[0]).normalized()
			var n:=heading.orthogonal();var phase:=rng.randf_range(0,TAU);var freq:=rng.randf_range(3.,5.5);var amp:=rng.randf_range(110.,215.)
			for k in range(1,raw.size()-1):
				var t:=float(k)/float(raw.size()-1)
				var q:=raw[k]+n*sin(t*PI*freq+phase)*amp*sin(t*PI)
				raw[k]=Vector2(clampf(q.x,45.,world_size-45.),clampf(q.y,45.,world_size-45.))
			var pts:=_chaikin_smooth(raw,2)
			if pts.size()<16:continue
			# Never cross or touch a different channel. Try a different mouth
			# rather than forcing the route through an existing river.
			for old in rivers:
				if not safe:break
				for point in pts:
					if RiverGenerator.is_in_river_corridor([old],point,175.):safe=false;break
			for c in clearing_centers:
				if not safe:break
				for point in pts:
					if point.distance_to(c)<205.:safe=false;break
			if not safe:continue
			var w:=rng.randf_range(76.,118.);var widths:=_channel_widths(pts,w,seed_val+ri*129)
			var fords:=_place_fords(pts,widths,rng,world_size)
			rivers.append({"points":pts,"width":w,"widths":widths,"source":pts[0],"mouth":pts[-1],"mouth_edge":edge,"flow_direction":heading,"horizontal":absf(heading.x)>absf(heading.y),"fords":fords,"crossings":fords})
			for rp in raw:used_cells.append(Vector2i(clampi(int(rp.x/cell_size),0,GRID_SIZE-1),clampi(int(rp.y/cell_size),0,GRID_SIZE-1)))
			chosen=true;break
		if not chosen and ri==0:
			# Deterministic conservative fallback: ensure at least one route,
			# no need to change the operation's requested station positions.
			var start:=Vector2i(6,12);var end:=Vector2i(GRID_SIZE-1,12)
			var raw:=_trace_astar_path(start,end,height_img,clearing_centers,world_size,[])
			if raw.size()>=4:
				var pts:=_chaikin_smooth(raw,2);var w:=90.;var widths:=_channel_widths(pts,w,seed_val);var fords:=_place_fords(pts,widths,rng,world_size)
				rivers.append({"points":pts,"width":w,"widths":widths,"source":pts[0],"mouth":pts[-1],"mouth_edge":0,"flow_direction":(pts[-1]-pts[0]).normalized(),"horizontal":true,"fords":fords,"crossings":fords})
	return rivers


static func _channel_widths(pts:PackedVector2Array,base:float,seed:int)->PackedFloat32Array:
	var out:=PackedFloat32Array();var length:=0.0
	for i in range(pts.size()-1):length+=pts[i].distance_to(pts[i+1])
	var travelled:=0.0;var phase:=float(posmod(seed,79))*.17
	for i in range(pts.size()):
		if i>0:travelled+=pts[i].distance_to(pts[i-1])
		var t:=travelled/maxf(1.0,length)
		# Headwater 18–30 px; alternating pools and narrows in the middle;
		# a broad alluvial mouth. Multipliers are smooth and deterministic.
		var scale:=.24+.77*smoothstep(0.0,.38,t)+.73*smoothstep(.72,1.0,t)
		scale+=(sin(t*22.0+phase)*.24+sin(t*49.0-phase)*.10)*smoothstep(.06,.21,t)*(1.0-smoothstep(.83,1.0,t))
		out.append(clampf(base*scale,18.0,base*1.90))
	return out

static func width_at(river:Dictionary,index:int,fraction:float=0.0)->float:
	var widths:PackedFloat32Array=river.get("widths",PackedFloat32Array())
	if widths.is_empty():return float(river.get("width",90.0))
	var a:=clampi(index,0,widths.size()-1);var b:=mini(a+1,widths.size()-1)
	return lerpf(widths[a],widths[b],clampf(fraction,0.0,1.0))


static func _trace_astar_path(
	start_cell: Vector2i,
	end_cell: Vector2i,
	height_img: Image,
	clearing_centers: Array[Vector2],
	world_size: float,
	used_cells: Array[Vector2i] = []
) -> PackedVector2Array:
	var cell_size := world_size / float(GRID_SIZE)
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(0, 0, GRID_SIZE, GRID_SIZE)
	astar.cell_size = Vector2(cell_size, cell_size)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()

	var mask_w := height_img.get_width() if height_img != null else 0
	var mask_h := height_img.get_height() if height_img != null else 0

	for gy in range(GRID_SIZE):
		for gx in range(GRID_SIZE):
			var cell := Vector2i(gx, gy)
			var world_pos := Vector2((float(gx) + 0.5) * cell_size, (float(gy) + 0.5) * cell_size)
			var h_val := 0.5
			if height_img != null and mask_w > 0 and mask_h > 0:
				var mx := clampi(int(floor(float(gx) / float(GRID_SIZE) * float(mask_w))), 0, mask_w - 1)
				var my := clampi(int(floor(float(gy) / float(GRID_SIZE) * float(mask_h))), 0, mask_h - 1)
				h_val = height_img.get_pixel(mx, my).r

			var weight := 1.0 + h_val * 6.0
			for c in clearing_centers:
				if world_pos.distance_to(c) < 260.0:
					weight += 25.0
					break
			if not used_cells.is_empty():
				var blocked := false
				for uc in used_cells:
					if absi(gx - uc.x) <= 5 and absi(gy - uc.y) <= 5:
						blocked = true
						break
				if blocked and cell != start_cell and cell != end_cell:
					astar.set_point_solid(cell, true)
					continue
			astar.set_point_weight_scale(cell, weight)

	var cell_path := astar.get_id_path(start_cell, end_cell)
	var out := PackedVector2Array()
	for i in range(cell_path.size()):
		var c := cell_path[i]
		var p := Vector2((float(c.x) + 0.5) * cell_size, (float(c.y) + 0.5) * cell_size)
		if i == 0:
			if start_cell.x == 0:
				p.x = 0.0
			elif start_cell.y == 0:
				p.y = 0.0
		elif i == cell_path.size() - 1:
			if end_cell.x == GRID_SIZE - 1:p.x = world_size
			elif end_cell.y == GRID_SIZE - 1:p.y = world_size
			elif end_cell.x == 0:p.x=0.0
			elif end_cell.y == 0:p.y=0.0
		out.append(p)
	return out


static func _chaikin_smooth(pts: PackedVector2Array, iterations: int) -> PackedVector2Array:
	var cur := pts
	for _it in range(iterations):
		if cur.size() < 3:
			return cur
		var next := PackedVector2Array()
		next.append(cur[0])
		for i in range(cur.size() - 1):
			var p0 := cur[i]
			var p1 := cur[i + 1]
			next.append(p0.lerp(p1, 0.25))
			next.append(p0.lerp(p1, 0.75))
		next.append(cur[cur.size() - 1])
		cur = next
	return cur


static func _place_fords(
	pts: PackedVector2Array,
	widths: PackedFloat32Array,
	rng: RandomNumberGenerator,
	world_size: float
) -> Array[Dictionary]:
	var fords: Array[Dictionary] = []
	if pts.size() < 4:
		return fords

	var target_count := rng.randi_range(1, 3)
	var margin := 350.0
	var candidates: Array[Dictionary] = []

	for i in range(1, pts.size() - 1):
		var p := pts[i]
		if p.x < margin or p.x > world_size - margin or p.y < margin or p.y > world_size - margin:
			continue
		var dir := (pts[i + 1] - pts[i - 1]).normalized()
		if dir.length_squared() < 0.001:
			dir = Vector2.RIGHT
		candidates.append({
			"pos": p,
			"dir": dir,
			"width": widths[i],
		})

	if candidates.is_empty():
		var mid_i := pts.size() / 2
		var dir := (pts[mini(mid_i + 1, pts.size() - 1)] - pts[maxi(mid_i - 1, 0)]).normalized()
		if dir.length_squared() < 0.001:
			dir = Vector2.RIGHT
		fords.append({
			"pos": pts[mid_i],
			"dir": dir,
			"width": widths[mid_i] + 36.0,
			"length": 150.0,
			"is_bridge": rng.randf() < 0.5,
		})
		return fords

	for fi in range(target_count):
		var frac := float(fi + 1) / float(target_count + 1)
		var idx := clampi(int(round(frac * float(candidates.size() - 1))), 0, candidates.size() - 1)
		var cand := candidates[idx]
		var pos: Vector2 = cand["pos"]
		var too_close := false
		for existing in fords:
			if pos.distance_to(existing["pos"]) < 600.0:
				too_close = true
				break
		if too_close:
			continue
		fords.append({
			"pos": pos,
			"dir": cand["dir"],
			"width": float(cand["width"]) + 36.0,
			"length": 150.0,
			"is_bridge": rng.randf() < 0.5,
		})

	if fords.is_empty():
		var cand := candidates[candidates.size() / 2]
		fords.append({
			"pos": cand["pos"],
			"dir": cand["dir"],
			"width": float(cand["width"]) + 36.0,
			"length": 150.0,
			"is_bridge": rng.randf() < 0.5,
		})

	return fords


static func paint_rivers_to_splat(rivers: Array, splat_img: Image, world_size: float = 4800.0) -> void:
	if splat_img == null or rivers.is_empty():
		return
	var mw := splat_img.get_width()
	var mh := splat_img.get_height()
	if mw <= 0 or mh <= 0:
		return

	var scale_x := float(mw) / maxf(world_size, 1.0)
	var scale_y := float(mh) / maxf(world_size, 1.0)

	for r in rivers:
		var pts: PackedVector2Array = r.get("points", PackedVector2Array())
		for i in range(pts.size() - 1):
			var bank_r_world := maxf(width_at(r,i),width_at(r,i+1))*.5+40.0
			var bank_r_px := maxi(2,int(ceil(bank_r_world*scale_x)))
			var step_dist := maxf(18.0,bank_r_world*.30)
			var a := pts[i]
			var b := pts[i + 1]
			var seg_len := a.distance_to(b)
			var steps := maxi(1, int(ceil(seg_len / step_dist)))
			for si in range(steps + 1):
				var p := a.lerp(b, float(si) / float(steps))
				var cx := int(round(p.x * scale_x))
				var cy := int(round(p.y * scale_y))
				var min_x := maxi(0, cx - bank_r_px)
				var max_x := mini(mw - 1, cx + bank_r_px)
				var min_y := maxi(0, cy - bank_r_px)
				var max_y := mini(mh - 1, cy + bank_r_px)
				for py in range(min_y, max_y + 1):
					for px in range(min_x, max_x + 1):
						var dist := Vector2(float(px - cx), float(py - cy)).length()
						if dist > float(bank_r_px):
							continue
						var falloff := clampf(1.0 - dist / float(bank_r_px), 0.0, 1.0)
						var c := splat_img.get_pixel(px, py)
						c.a = maxf(c.a, falloff * 0.92)
						splat_img.set_pixel(px, py, c)


## Resolve actual road/river crossings AFTER the road network has been made.
## Each crossing spans that local width plus the shallow shores, in the
## direction of the road. Additional independent fords stay shallow.
# Make a short bend in the road for near-parallel river approaches. This
# avoids a 500-pixel diagonal bridge when the channel itself is 80 wide.
# Mission endpoints/stations remain untouched.
static func bend_shallow_approaches(rivers:Array,trails:Array)->void:
	for ti in range(trails.size()):
		var original:PackedVector2Array=trails[ti];var refined:=PackedVector2Array()
		if original.size()<2:continue
		refined.append(original[0])
		for k in range(original.size()-1):
			var a:=original[k];var b:=original[k+1];var d:=b-a
			if d.length_squared()<.01:continue
			var hits:Array[Dictionary]=[]
			for r in rivers:
				var pts:PackedVector2Array=r.points
				for ri in range(pts.size()-1):
					var c:Variant=Geometry2D.segment_intersects_segment(a,b,pts[ri],pts[ri+1])
					if c==null:continue
					var center:Vector2=c;var flow:Vector2=(pts[mini(pts.size()-1,ri+2)]-pts[maxi(0,ri-1)]).normalized()
					var normal:=flow.orthogonal();var cos_cross:=d.normalized().dot(normal)
					if absf(cos_cross)>=.78:continue
					if cos_cross<0:normal=-normal
					var w:=width_at(r,ri,pts[ri].distance_to(center)/maxf(.001,pts[ri].distance_to(pts[ri+1])))
					var span_in:=_dry_landing_distance(r,center,-normal,86.0)
					var span_out:=_dry_landing_distance(r,center,normal,86.0)
					hits.append({"t":a.distance_to(center)/maxf(.001,d.length()),"center":center,"entry":center-normal*span_in,"exit":center+normal*span_out})
			hits.sort_custom(func(x:Dictionary,y:Dictionary)->bool:return float(x.t)<float(y.t))
			var prev:=Vector2(INF,INF)
			for hit in hits:
				if prev.distance_to(hit.center)<36.:continue
				refined.append(hit.entry);refined.append(hit.center);refined.append(hit.exit);prev=hit.center
			refined.append(b)
		trails[ti]=refined

# Same outer-bank envelope that MissionStripRoom actually renders: its
# outer shore Line2D is (base width + 49) times the local width profile,
# and angular edge facets can reach another six world pixels outward.
static func visible_bank_half_width(river:Dictionary,index:int,fraction:float=0.0)->float:
	var base:=maxf(1.,float(river.get("width",90.0)))
	return width_at(river,index,fraction)*(base+49.)/(2.*base)+9.

static func inside_visible_bank(river:Dictionary,pos:Vector2,margin:float=0.0)->bool:
	var pts:PackedVector2Array=river.get("points",PackedVector2Array())
	for i in range(pts.size()-1):
		var near:=Geometry2D.get_closest_point_to_segment(pos,pts[i],pts[i+1])
		var frac:=pts[i].distance_to(near)/maxf(.001,pts[i].distance_to(pts[i+1]))
		if pos.distance_squared_to(near)<pow(visible_bank_half_width(river,i,frac)+margin,2.):return true
	return false

# Measure the visible passage in each direction independently, then search
# for a continuous dry run before setting the deck end. This covers curved
# banks, oblique crossings, asymmetric local widths and mud/silt shelves.
static func _dry_landing_distance(river:Dictionary,center:Vector2,direction:Vector2,deck_width:float)->float:
	var dry_run:=0.0
	var transverse:=direction.orthogonal()*(deck_width*.5+12.0)
	var step:=4.0
	for i in range(250):
		var travelled:=float(i)*step
		var dry:=true
		# Verify the complete width, including the illustrated outer posts.
		for side in [-1.,-.5,0.,.5,1.]:
			if inside_visible_bank(river,center+direction*travelled+transverse*side,4.0):
				dry=false;break
		if not dry:dry_run=0.0
		else:dry_run+=step
		if dry_run>=32.0:return travelled+8.0
	return 1000.0

static func align_trail_bridges(rivers:Array,trails:Array)->void:
	for river in rivers:
		var pts:PackedVector2Array=river.get("points",PackedVector2Array())
		var bridges:Array[Dictionary]=[]
		for trail_index in range(trails.size()):
			var trail:PackedVector2Array=trails[trail_index]
			for ti in range(trail.size()-1):
				var a:Vector2=trail[ti];var b:Vector2=trail[ti+1]
				if a.distance_squared_to(b)<.01:continue
				for ri in range(pts.size()-1):
					var result:Variant=Geometry2D.segment_intersects_segment(a,b,pts[ri],pts[ri+1])
					if result==null:continue
					var center:Vector2=result
					var road_dir:Vector2=(b-a).normalized()
					var river_dir:Vector2=(pts[mini(pts.size()-1,ri+2)]-pts[maxi(0,ri-1)]).normalized()
					if river_dir.length_squared()<.01:continue
					var frac:=pts[ri].distance_to(center)/maxf(.001,pts[ri].distance_to(pts[ri+1]))
					var w:=width_at(river,ri,frac)
					var deck_width:=86.0
					var approach_in:=_dry_landing_distance(river,center,-road_dir,deck_width)
					var approach_out:=_dry_landing_distance(river,center,road_dir,deck_width)
					var entry:=center-road_dir*approach_in
					var exit:=center+road_dir*approach_out
					var span:float=entry.distance_to(exit)
					var deck_center:=entry.lerp(exit,.5)
					var known:=false
					for existing in bridges:
						if center.distance_to(existing.pos)<32.0 and absf(road_dir.dot(existing.bridge_dir))>.92:
							known=true;break
					if known:continue
					bridges.append({"pos":center,"dir":river_dir,"width":w+36.,"length":100.,"is_bridge":true,"road_crossing":true,"bridge_dir":road_dir,"bridge_span":span,"bridge_center":deck_center,"bridge_entry":entry,"bridge_exit":exit,"trail_index":trail_index,"segment_index":ti,"deck_width":deck_width,"local_channel_width":w})
		var fords:Array[Dictionary]=[]
		for old in river.get("fords",[]):
			var near_bridge:=false
			for bridge in bridges:
				if Geometry2D.is_point_in_polygon(old.pos,crossing_polygon(bridge,36.0)) or old.pos.distance_to(bridge.pos)<135.0:near_bridge=true;break
			if not near_bridge:
				var ford:Dictionary=old.duplicate();ford["is_bridge"]=false;fords.append(ford)
		fords.append_array(bridges)
		river["fords"]=fords;river["crossings"]=fords

# Insert actual bridge landings into the path; replace intermediate points
# already on a deck rather than leaving a forked or hanging dirt approach.
static func connect_bridge_landings(rivers:Array,trails:Array)->void:
	for ti in range(trails.size()):
		var points:PackedVector2Array=trails[ti]
		if points.size()<2:continue
		var decks:Array[Dictionary]=[]
		for river in rivers:
			for f in river.get("fords",[]):
				if bool(f.get("road_crossing",false)) and int(f.get("trail_index",-1))==ti:decks.append(f)
		if decks.is_empty():continue
		decks.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return int(a.segment_index)<int(b.segment_index) or (int(a.segment_index)==int(b.segment_index) and points[int(a.segment_index)].distance_squared_to(a.pos)<points[int(b.segment_index)].distance_squared_to(b.pos)))
		var route:=PackedVector2Array([points[0]])
		for k in range(points.size()-1):
			for deck in decks:
				if int(deck.segment_index)==k:
					route.append(Vector2(deck.bridge_entry));route.append(Vector2(deck.bridge_exit))
			var covered:=false
			if k+1<points.size()-1:
				for deck in decks:
					if Geometry2D.is_point_in_polygon(points[k+1],crossing_polygon(deck,4.0)):
						covered=true;break
			if not covered:route.append(points[k+1])
		trails[ti]=route

static func crossing_polygon(f:Dictionary,padding:float=0.0)->PackedVector2Array:
	var p:Vector2=f.get("bridge_center",f.get("pos",Vector2.ZERO))
	var d:Vector2=Vector2(f.get("bridge_dir",Vector2(f.get("dir",Vector2.RIGHT)).orthogonal())).normalized() if bool(f.get("road_crossing",false)) else Vector2(f.get("dir",Vector2.RIGHT)).normalized()
	var length:float=float(f.get("bridge_span",f.get("length",150.0)))*.5 if bool(f.get("road_crossing",false)) else float(f.get("length",150.0))*.55
	var width:float=float(f.get("deck_width",86.0))*.5 if bool(f.get("road_crossing",false)) else float(f.get("width",120.0))*.65
	length+=padding;width+=padding
	var x:=d*length;var y:=d.orthogonal()*width
	return PackedVector2Array([p-x-y,p+x-y,p+x+y,p-x+y])


static func is_in_ford(rivers: Array, pos: Vector2) -> bool:
	for river in rivers:
		for f in river.get("fords",[]):
			if Geometry2D.is_point_in_polygon(pos,crossing_polygon(f)):return true
	return false


static func is_in_river_corridor(rivers: Array, pos: Vector2, margin: float = 0.0) -> bool:
	for r in rivers:
		var pts: PackedVector2Array = r.get("points", PackedVector2Array())
		for i in range(pts.size() - 1):
			var closest := Geometry2D.get_closest_point_to_segment(pos, pts[i], pts[i + 1])
			var frac:=pts[i].distance_to(closest)/maxf(0.001,pts[i].distance_to(pts[i+1]))
			var half_w:=width_at(r,i,frac)*.5+margin
			if pos.distance_to(closest) < half_w:
				return true
	return false


static func is_in_deep_water(rivers: Array, pos: Vector2, margin: float = 0.0) -> bool:
	if is_in_ford(rivers, pos):
		return false
	return is_in_river_corridor(rivers, pos, margin)
