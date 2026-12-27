extends Node
## Existing aircraft memory-module mission in real generated terrain.
var failures:=0
func check(ok:bool,label:String)->void:
 print("MISSION_CARGO ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func dry_near(w:MissionWorld,origin:Vector2,avoid:Vector2)->Vector2:
 for radius in [65.,85.,110.,145.,180.,250.,350.,450.,600.]:
  for i in 16:
   var p:Vector2=origin+Vector2.from_angle(float(i)*TAU/16.)*radius
   if p.distance_to(avoid)>60. and w.is_spawn_pos_walkable(p,0.) and w.rescue_point_walkable(p):return p
 return Vector2.INF
func shoreline(w:MissionWorld,avoid:Vector2)->Dictionary:
 for pond in w.plan.get("water_bodies",[]):
  if bool(pond.get("passable",false)):continue
  var center:Vector2=pond.pos
  var radius:=float(pond.get("radius",90.))
  if radius<30.:continue
  for i in 16:
   var direction:=Vector2.from_angle(float(i)*TAU/16.)
   var wet:=center+direction*(radius-12.)
   var bank:=center+direction*(radius+35.)
   if bank.distance_to(avoid)<350. or not w.is_pos_in_water(wet,0.) or w.is_spawn_pos_walkable(wet,0.):continue
   if w.is_spawn_pos_walkable(bank,0.) and w.rescue_point_walkable(bank):return {"wet":wet,"bank":bank}
 for river in w.plan.get("rivers",[]):
  var pts:PackedVector2Array=river.points
  for i in range(2,pts.size()-2):
   var center:Vector2=pts[i];var width:float=RiverGenerator.width_at(river,i)
   if width<60. or center.distance_to(avoid)<350. or not w.is_pos_in_water(center,0.):continue
   var side:Vector2=(pts[i+1]-pts[i-1]).normalized().orthogonal()
   for direction:Vector2 in [side,-side]:
    for offset in [26.,55.,90.]:
     var bank:Vector2=center+direction*(width*.7+float(offset))
     if w.is_spawn_pos_walkable(bank,0.) and w.rescue_point_walkable(bank):return {"wet":center,"bank":bank}
 return {}
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=23;w.difficulty_index=4;add_child(w);w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.set_physics_process(false)
 for i in 12:await get_tree().physics_frame
 var nav:=w.current_room.nav_region.get_navigation_map()
 for i in 90:
  if NavigationServer2D.map_get_iteration_id(nav)>0 and NavigationServer2D.map_get_closest_point_owner(nav,w.landing_pos).is_valid():break
  await get_tree().physics_frame
 print("MISSION_CARGO_NAV iteration=",NavigationServer2D.map_get_iteration_id(nav)," landing=",w.landing_pos," closest=",NavigationServer2D.map_get_closest_point(nav,w.landing_pos))
 var obj:MissionObjective
 for task in w.objectives:
  if task.mode=="blackbox_hack":obj=task;break
 if obj==null:
  check(false,"real aircraft quest");get_tree().quit(1);return
 p.global_position=obj.zone;w._tick_station(0.)
 if obj.cargo.is_empty():
  check(false,"memory module generated");get_tree().quit(1);return
 var item:Dictionary=obj.cargo[0]
 var first:Vector2=item.box.global_position
 var dry:=dry_near(w,first,obj.dropoff)
 var shore:=shoreline(w,first)
 if not dry.is_finite() or shore.is_empty():
  print("MISSION_CARGO_FIXTURE first=",first," dry=",dry," shore=",shore," ponds=",w.plan.get("water_bodies",[]).size())
  check(false,"real dry and wet fixture");get_tree().quit(1);return
 p.global_position=first;obj.tick(.1)
 p.global_position=dry;obj.tick(.1)
 obj.put_down(p)
 obj.tick(.1)
 var released:bool=not p.carrying_cargo and item.box.visible and item.box.global_position.distance_to(dry)<1. and item.carrier==null
 p.global_position=dry+Vector2(45,0);obj.tick(.1)
 p.global_position=item.box.global_position;obj.tick(.1)
 check(released and item.carrier==p and p.carrying_cargo and obj.cargo.size()==1,"ordinary G drop, no immediate re-pick, recovery")
 var bank:Vector2=shore.bank;var wet:Vector2=shore.wet
 p.global_position=bank;obj.tick(.1)
 p.global_position=wet;obj.tick(.1)
 obj.put_down(p)
 var point:Vector2=item.box.global_position
 var nearby:bool=point.distance_to(bank)<=180. and w.rescue_point_walkable(point) and w.is_spawn_pos_walkable(point,0.) and point.distance_to(first)>200.
 print("MISSION_CARGO_WATER original=",first," bank=",bank," wet=",wet," drop=",point," nearby=",nearby)
 check(nearby and not p.carrying_cargo and item.carrier==null and item.box.visible and obj.cargo.size()==1,"wet drop uses accessible nearby bank, does not teleport to old site")
 var peer:=w._spawn_player_for_slot(2);peer.set_physics_process(false)
 p.global_position=w.landing_pos
 peer.global_position=point;obj.tick(.1)
 var moved:=dry_near(w,point,obj.dropoff)
 if not moved.is_finite():get_tree().quit(1);return
 peer.global_position=moved;obj.tick(.1)
 var had:bool=item.carrier==peer
 w.players.erase(peer);peer.queue_free()
 await get_tree().process_frame
 obj.tick(.1)
 var after:Vector2=item.box.global_position
 var recovered:bool=had and item.carrier==null and item.box.visible and after.distance_to(moved)<1. and w.rescue_point_walkable(after)
 p.global_position=after;obj.tick(.1)
 var picked:bool=p.carrying_cargo and item.carrier==p
 p.global_position=obj.dropoff;obj.tick(.1);obj.tick(.1)
 check(recovered and picked and not p.carrying_cargo and obj.cargo.is_empty() and obj.state.plane_module_ready,"disappeared carrier leaves local document, module delivered once")
 print("MISSION_CARGO_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
