extends Node2D
## Reproduce the engine's edge-key occupancy on the actual baked polygons;
## changing precision must not hide warnings or open a blocked route.
var errs:=0
func frames(n:int)->void:
 for i in n:await get_tree().physics_frame
 await get_tree().process_frame
func count_overlaps(poly:NavigationPolygon,cell:float)->int:
 var v:=poly.vertices;var buckets:Dictionary={};var errors:=0
 for i in poly.get_polygon_count():
  var indices:=poly.get_polygon(i)
  for j in indices.size():
   var a:=Vector2i((v[indices[j]]/cell).floor());var b:=Vector2i((v[indices[(j+1)%indices.size()]]/cell).floor())
   if a.x>b.x or (a.x==b.x and a.y>b.y):var tmp:=a;a=b;b=tmp
   var key:=Vector4i(a.x,a.y,b.x,b.y);var n:=int(buckets.get(key,0))+1;buckets[key]=n
   if n>2:errors+=1
 return errors
func inspect_edges(poly:NavigationPolygon,cell:float)->void:
 var v:=poly.vertices;var buckets:Dictionary={}
 for i in poly.get_polygon_count():
  var indices:=poly.get_polygon(i)
  for j in indices.size():
   var a:=Vector2i((v[indices[j]]/cell).floor());var b:=Vector2i((v[indices[(j+1)%indices.size()]]/cell).floor())
   if a.x>b.x or (a.x==b.x and a.y>b.y):var tmp:=a;a=b;b=tmp
   var key:=Vector4i(a.x,a.y,b.x,b.y);var list:Array=buckets.get(key,[]);list.append([i,j,v[indices[j]],v[indices[(j+1)%indices.size()]]]);buckets[key]=list
 for key in buckets:
  if buckets[key].size()>2:
   print("NAV_COLLISION ",key," edges=",buckets[key])
   for e in buckets[key]:
    var points:=PackedVector2Array()
    for id in poly.get_polygon(e[0]):points.append(v[id])
    print("NAV_POLY ",e[0]," vertices=",points)
func _ready()->void:
 var tested:=0
 var scale_value:=float(ProjectSettings.get_setting("navigation/2d/merge_rasterizer_cell_scale",1.))
 var baseline:=OS.get_cmdline_user_args().has("--baseline")
 var hard_case:=OS.get_cmdline_user_args().has("--hard-case")
 for seed in ([777] if hard_case else ([3] if OS.get_cmdline_user_args().has("--diagnose") else [3,777,103,431])):
  var plan:=MissionGenerator.generate(seed,3 if hard_case else 1);var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
  var timer:=Time.get_ticks_msec();room.configure_from_plan(plan);add_child(room);await frames(14)
  var nav:=room.nav_region.get_navigation_map()
  # This is a standalone diagnostic, not game code. Wait for the real
  # NavigationServer region sync before measuring path reachability.
  for i in 400:
   if NavigationServer2D.map_get_closest_point_owner(nav,plan.landing_pos).is_valid():break
   # Fixed-fps headless loops can out-run the asynchronous navigation worker.
   # Yield real time in this diagnostic only; production stays asynchronous.
   OS.delay_msec(10)
   await get_tree().physics_frame
  await frames(2)
  var cell:=NavigationServer2D.map_get_cell_size(nav)
  print("NAV_SYNC iteration=",NavigationServer2D.map_get_iteration_id(nav)," regions=",NavigationServer2D.map_get_regions(nav).size()," region_iter=",NavigationServer2D.region_get_iteration_id(room.nav_region.get_rid())," nav_layers=",room.nav_region.navigation_layers," start=",plan.landing_pos," closest=",NavigationServer2D.map_get_closest_point(nav,plan.landing_pos))
  var poly:=room.nav_region.navigation_polygon
  if hard_case:
   for method in ["map_get_merge_rasterizer_cell_scale","map_get_cell_size"]:
    if NavigationServer2D.has_method(method):print("NAV_ENGINE_SETTING ",method,"=",NavigationServer2D.call(method,nav))

  var actual_scale:=NavigationServer2D.map_get_merge_rasterizer_cell_scale(nav)
  var coarse:=count_overlaps(poly,cell);var current:=count_overlaps(poly,cell*actual_scale)
  if hard_case:
   for candidate in [.01,.005,.0025,.001,.0005]:
    print("NAV_HARD_PRECISION value=",candidate," conflicts=",count_overlaps(poly,cell*candidate))
   print("NAV_HARD_GEOMETRY hash=",hash([poly.vertices,poly.get_polygon_count()])," vertices=",poly.vertices.size())
   if current>0:inspect_edges(poly,cell*actual_scale)
  var quarter:=count_overlaps(poly,cell*.25);var tenth:=count_overlaps(poly,cell*.10)
  if OS.get_cmdline_user_args().has("--diagnose"):
   print("NAV finest = ",count_overlaps(poly,cell*.01));inspect_edges(poly,cell*.01)
  var targets:Array[Vector2]=[plan.extract_pos]
  for st in plan.stations+plan.side_objectives:targets.append(st.pos)
  var reached:=0
  for target in targets:
   var route:=NavigationServer2D.map_get_path(nav,plan.landing_pos,target,true)
   if not route.is_empty() and route[-1].distance_to(target)<80.:reached+=1
  print("NAV_PRECISION seed=",seed," polygons=",poly.get_polygon_count()," cell=",cell," scale=",actual_scale," coarse=",coarse," actual=",current," quarter=",quarter," tenth=",tenth," reached=",reached,"/",targets.size()," elapsed_ms=",Time.get_ticks_msec()-timer)
  if current!=0 or reached!=targets.size():errs+=1
  tested+=reached;room.queue_free();await frames(6)
 print("NAV_PRECISION_RESULT paths=",tested," failures=",errs)
 get_tree().quit(0 if baseline or errs==0 else 1)
