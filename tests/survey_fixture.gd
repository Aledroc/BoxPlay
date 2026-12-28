extends RefCounted
## Pick an actual walkable position relative to an existing hidden optional job.
static func origin(w:MissionWorld,p:PlayerEntity)->Vector2:
 if not w._trophy_drop_nav_available():return Vector2.INF
 var nav:=w.current_room.nav_region.get_navigation_map()
 for i in w.side_jobs.size():
  if w._side_intel_is_known(i) or w.side_jobs[i].done:continue
  var at:=Vector2(w.side_jobs[i].pin())
  for distance in [820.,940.,710.]:
   for angle in 16:
    var guess:Vector2=at+Vector2.from_angle(TAU*angle/16.)*float(distance)
    var pos:=NavigationServer2D.map_get_closest_point(nav,guess)
    if pos.distance_to(guess)>20. or not w.is_spawn_pos_walkable(pos,12.) or not w.rescue_point_walkable(pos):continue
    p.global_position=pos
    if not w.field_packs._context(p):continue
    var marker:Vector2=w.field_packs.survey._mark_for(p,{"kind":"side","index":i,"target_pos":at})
    if marker.is_finite():return pos
 return Vector2.INF
