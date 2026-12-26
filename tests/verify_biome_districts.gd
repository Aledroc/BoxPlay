extends Node
## Narrow cross-biome regression: generated terrain identity, exact river
## crossing exclusion and actual required-station routes, not combat tests.
var errors:Array[String]=[]
func check(ok:bool,what:String)->void:
 if not ok:errors.append(what)
func validate(plan:Dictionary,seed_value:int)->void:
 check(absf(float(plan.noise_data.dominant_fraction)-.70)<.002,"dominant 70%%, seed %s"%seed_value)
 check(not plan.marsh_districts.is_empty() and not plan.rocky_districts.is_empty() and not plan.shore_margins.is_empty(),"all three distinct procedural districts, seed %s"%seed_value)
 for margin in plan.shore_margins:
  var river:Dictionary=plan.rivers[int(margin.river)]
  for f in river.fords:
   var crossing:=RiverGenerator.crossing_polygon(f,20.)
   if Rect2(margin.bounds).intersects(JungleMassifs.bounds(crossing)):
    check(Geometry2D.intersect_polygons(margin.poly,crossing).is_empty(),"new shore leaves every bridge/ford free")
 print("BIOMES seed=",seed_value," marsh=",plan.marsh_districts.size()," rocky=",plan.rocky_districts.size()," shore=",plan.shore_margins.size()," jungle=",plan.noise_data.jungle_fraction)
func _ready()->void:
 var plan:=MissionGenerator.generate(777,1);validate(plan,777)
 var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
 room.configure_from_plan(plan);add_child(room)
 # Match the existing jungle navigation test's sync and endpoint tolerance.
 for i in 20:await get_tree().physics_frame
 await get_tree().process_frame
 var nav:=room.nav_region.get_navigation_map();var start:Vector2=plan.landing_pos;var targets:Array[Vector2]=[plan.extract_pos]
 for st in plan.stations+plan.side_objectives:targets.append(st.pos)
 print("BIOMES nav polygons=",room.nav_region.navigation_polygon.get_polygon_count()," start=",start," closest=",NavigationServer2D.map_get_closest_point(nav,start))
 for target in targets:
  var route:=NavigationServer2D.map_get_path(nav,start,target,true)
  var miss:=INF if route.is_empty() else Vector2(route[-1]).distance_to(target)
  print("BIOME ROUTE ",target," points=",route.size()," endpoint_error=",miss)
  check(not route.is_empty() and miss<80.,"real navigation path to required/side objective "+str(target))
 print("BIOMES routes checked=",targets.size())
 for district in plan.rocky_districts:
  if district.blockers.is_empty():continue
  var block:Dictionary=district.blockers[0];var circle:=CircleShape2D.new();circle.radius=5.
  var query:=PhysicsShapeQueryParameters2D.new();query.shape=circle;query.transform=Transform2D(0.,block.pos);query.collision_mask=1
  check(not room.get_world_2d().direct_space_state.intersect_shape(query,4).is_empty(),"solid rock matches actual collision")
  break
 room.queue_free();await get_tree().process_frame
 for seed_value in [103,431]:validate(MissionGenerator.generate(seed_value,1),seed_value)
 for e in errors:push_error(e)
 if errors.is_empty():print("PASS: distinct biomes, 70% dominant biome, all sampled crossings protected, actual navigation remains open.")
 get_tree().quit(0 if errors.is_empty() else 1)
