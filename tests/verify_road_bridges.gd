extends Node2D
var errors:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:errors.append(msg)
func _ready()->void:
	var edges:Dictionary={};var total:=0;var diagonal:=false
	for seed in [777,103,431,424242,154,9931]:
		var plan:Dictionary=MissionGenerator.generate(seed,1)
		var repeat:Dictionary=MissionGenerator.generate(seed,1)
		check(plan.rivers.size()==repeat.rivers.size(),"River count deterministic %d"%seed)
		for ri in range(plan.rivers.size()):
			var r:Dictionary=plan.rivers[ri];edges[r.mouth_edge]=true
			check(r.points==repeat.rivers[ri].points and r.widths==repeat.rivers[ri].widths and r.fords==repeat.rivers[ri].fords,"LAN peers regenerate identical river/bridge plan %d"%seed)
			var direction:Vector2=r.flow_direction
			if absf(direction.x)>.30 and absf(direction.y)>.30:diagonal=true
			var pts:PackedVector2Array=r.points
			for trail in plan.trails:
				for ti in range(trail.size()-1):
					for j in range(pts.size()-1):
						var crossing:Variant=Geometry2D.segment_intersects_segment(trail[ti],trail[ti+1],pts[j],pts[j+1])
						if crossing==null:continue
						total+=1;var found:=false
						var road_dir:Vector2=(trail[ti+1]-trail[ti]).normalized()
						for f in r.fords:
							if not bool(f.get("road_crossing",false)):continue
							if Geometry2D.is_point_in_polygon(crossing,RiverGenerator.crossing_polygon(f)) and absf(road_dir.dot(f.bridge_dir))>.90:
								found=true;break
						check(found,"Road intersection missing aligned bridge seed %d: %s"%[seed,str(crossing)])
		var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom;room.configure_from_plan(plan);add_child(room)
		await get_tree().physics_frame
		var space:=get_world_2d().direct_space_state
		for r in plan.rivers:
			for f in r.fords:
				if not bool(f.get("road_crossing",false)):continue
				var transverse:=Vector2(f.bridge_dir).orthogonal()*(float(f.deck_width)*.5+12.)
				for end in [f.bridge_entry,f.bridge_exit]:
					for side in [-1.,-.5,0.,.5,1.]:
						check(not RiverGenerator.inside_visible_bank(r,Vector2(end)+transverse*side,12.),"Full deck and posts must reach dry terrain seed %d: %s"%[seed,str(end)])
				for t in [-.46,-.25,0.,.25,.46]:
					var query:=PhysicsPointQueryParameters2D.new();query.position=Vector2(f.get("bridge_center",f.pos))+Vector2(f.bridge_dir)*float(f.bridge_span)*float(t);query.collide_with_bodies=true
					for hit in space.intersect_point(query,32):
						check(not hit.collider.is_in_group("river_water"),"Bridge passage obstructed by water body seed %d"%seed)
		room.queue_free();await get_tree().process_frame
	check(total>0,"Expected road intersections");check(edges.size()>=3,"Expected multiple geographic orientations");check(diagonal,"Expected diagonal channels")
	for e in errors:push_error(e)
	if errors.is_empty():print("PASS road bridges: %d actual road intersects, %d mouth directions, diagonal flow, real passage and deterministic plan"%[total,edges.size()])
	get_tree().quit(0 if errors.is_empty() else 1)
