extends RefCounted
## Search real generated jobs/finds for a safe scan origin. Do not fabricate loot.
static func points(w:MissionWorld)->Array[Vector2]:
 var out:Array[Vector2]=[];var nav:=w.current_room.nav_region.get_navigation_map()
 var targets:Array[Vector2]=[]
 for i in w.side_jobs.size():
  if not w._side_intel_is_known(i) and not w.side_jobs[i].done:targets.append(Vector2(w.side_jobs[i].pin()))
 for t in w._trophies:
  if is_instance_valid(t) and not t.map_discovered and not t.is_collected:targets.append(t.global_position)
 for at in targets:
  for distance in [610.,740.,880.]:
   for angle in 8:
    var guess:Vector2=at+Vector2.from_angle(TAU*angle/8.)*float(distance)
    var pos:=NavigationServer2D.map_get_closest_point(nav,guess)
    if pos.distance_to(guess)>180. or not w.is_spawn_pos_walkable(pos,12.) or not w.rescue_point_walkable(pos):
     if not w.is_spawn_pos_walkable(guess,12.) or w.is_pos_in_water(guess,0.):continue
     pos=guess
    out.append(pos)
 return out
static func rows(w:MissionWorld,at:Vector2,radius:float)->Array[Dictionary]:
 return w.field_packs.survey._candidates(at,radius).filter(func(r):
  if r.kind=="side":return at.distance_to(Vector2(r.target_pos))>MissionWorld.SIDE_INTEL_DISCOVERY+30. and at.distance_to(Vector2(w.side_jobs[int(r.index)].zone))>MissionWorld.SIDE_INTEL_DISCOVERY+30.
  return at.distance_to(Vector2(r.target_pos))>330.)
static func origin(w:MissionWorld,p:PlayerEntity)->Vector2:
 if not w._trophy_drop_nav_available():return Vector2.INF
 for pos in points(w):
  if rows(w,pos,1050.).size()<2:continue
  p.global_position=pos
  if w.field_packs._context(p):return pos
 return Vector2.INF
static func pair(w:MissionWorld,p:PlayerEntity,q:PlayerEntity)->Array[Vector2]:
 var all:=points(w)
 for a in all:
  var first:=rows(w,a,800.)
  if first.is_empty():continue
  var own_keys:Array=first.slice(0,3).map(func(r):return r.key)
  for b in all:
   var d:=a.distance_to(b)
   if d<240. or d>1050.:continue
   var second:=rows(w,b,900.)
   if not second.any(func(r):return r.key not in own_keys):continue
   p.global_position=a;q.global_position=b
   if w.field_packs._context(p) and w.field_packs._context(q):return [a,b]
 return []
