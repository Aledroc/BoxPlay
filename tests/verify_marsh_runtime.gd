extends Node
## Only the new marsh block: real runtime terrain overlaps and the already
## existing quicksand mechanic at generated wetland points.
var errors:Array[String]=[]
func check(value:bool,label:String)->void:
 if not value:errors.append(label)
func settle(actor:PlayerEntity,point:Vector2)->void:
 actor.global_position=point;actor.reset_physics_interpolation()
 for i in 4:await get_tree().physics_frame
func _ready()->void:
 var world:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld;world.mission_seed=777;world.difficulty_index=1;add_child(world);world.set_process(false);world.set_physics_process(false)
 var room:=world.current_room as MissionStripRoom;var actor:=world.players[0];actor.set_physics_process(false)
 var districts:Array=world.plan.marsh_districts
 check(districts.size()>=4,"generated genuine wetlands")
 check(absf(float(world.plan.noise_data.dominant_fraction)-.70)<.002,"seventy percent dominant biome")
 var found_water:=false;var found_deck:=false;var found_mud:=false
 for d in districts:
  if not d.walk.is_empty() and not found_deck:
   var deck:Vector2=d.walk.a.lerp(d.walk.b,.5)
   await settle(actor,deck)
   check(room.footstep_surface_at(deck)=="wood" and is_equal_approx(actor.terrain_mobility_mult(),1.),"actual raised deck restores normal movement and wood footsteps")
   found_deck=true
  if found_water and found_mud:continue
  var box:Rect2=d.bounds
  for y in range(int(box.position.y)+12,int(box.end.y)-12,18):
   for x in range(int(box.position.x)+12,int(box.end.x)-12,18):
    var p:=Vector2(x,y)
    if not world.is_spawn_pos_walkable(p,10.):continue
    var surface:String=room._marsh_root.surface_at(p)
    if surface=="water" and not found_water:
     var safe:=false
     for pool in d.pools:
      if Geometry2D.is_point_in_polygon(p,pool) and JungleMassifs.edge_distance(p,pool)>17.:safe=true;break
     if not safe:continue
     await settle(actor,p);check(room.footstep_surface_at(p)=="water" and is_equal_approx(actor.terrain_mobility_mult(),.55),"actual wet pool slows movement and has water footsteps")
     found_water=true
    elif surface=="mud" and not found_mud:
     if JungleMassifs.edge_distance(p,d.poly)<6.:continue
     await settle(actor,p);check(is_equal_approx(actor.terrain_mobility_mult(),.78),"actual marsh mud is passable but slower")
     found_mud=true
    if found_water and found_mud:break
   if found_water and found_mud:break
 check(found_water and found_mud and found_deck,"all three surfaces available")
 check(world.hazards.quicksands.size()>0,"actual mapped bog hazards")
 if not world.hazards.quicksands.is_empty():
  var bog:Dictionary=world.hazards.quicksands[0];await settle(actor,bog.pos)
  var actors:Array[CreatureBase]=[actor];world.hazards._step_quicksands(actors,.1)
  check(is_equal_approx(actor.hazard_speed_mult,.4),"actual quicksand movement modifier")
  await settle(actor,world.landing_pos);world.hazards._step_quicksands(actors,.1)
  check(is_equal_approx(actor.hazard_speed_mult,1.) and is_equal_approx(actor.terrain_mobility_mult(),1.),"leaving bog and marsh restores movement")
 print("MARSH final seed777 districts=",districts.size()," bogs=",world.hazards.quicksands.size()," wet/deck/mud=",found_water,"/",found_deck,"/",found_mud," jungle=",world.plan.noise_data.jungle_fraction)
 for e in errors:push_error(e)
 if errors.is_empty():print("PASS: marsh generated wetland, dry boardwalk, mud/water overlap and actual quicksand recovery.")
 get_tree().quit(0 if errors.is_empty() else 1)
