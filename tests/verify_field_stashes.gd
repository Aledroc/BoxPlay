extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("FIELD_STASH ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func frames(n:int=4)->void:
 for i in n:await get_tree().physics_frame
 await get_tree().process_frame
func marked(w:MissionWorld,pos:Vector2)->bool:
 for record in w._hud.tactical_map.trophies:
  if str(record.get("type",""))=="field_cache" and Vector2(record.pos).distance_to(pos)<1.:return true
 return false
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.strict_operation_slots=true;add_child(w)
 await frames(12)
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 for i in 45:
  if w._field_stashes_ready:break
  await get_tree().process_frame
 var p:=w._get_local_player();p.set_physics_process(false)
 w._hud.set_insertion_hud_alpha(1.)
 print("FIELD_STASH_FIXTURE generated=",w._field_stashes_spawned," ready=",w._field_stashes_ready," sites=",w.plan.get("trophy_sites",[]).size()," nav_iteration=",NavigationServer2D.map_get_iteration_id(w.current_room.nav_region.get_navigation_map()))
 if w._field_stashes.size()<2:
  for site in w.plan.get("trophy_sites",[]):
   var n:=0;var r:=0
   for radius in [74.,104.,136.,170.]:
    for i in 12:
     var point:=Vector2(site.pos)+Vector2.from_angle(TAU*float(i)/12.)*float(radius)
     if w.is_spawn_pos_walkable(point,16.):
      n+=1
      if w.archive_relay_reachable(w.landing_pos,point):r+=1
   print("FIELD_STASH_SITE ",site.id," walkable=",n," reachable=",r)
  check(false,"expected seeded field sites (actual %d)"%w._field_stashes.size());get_tree().quit(1);return
 var sites:Array[String]=[]
 var available:=true
 for crate in w._field_stashes:
  var id:=str(crate.get_meta("field_cache_site",""))
  available=available and not sites.has(id) and not id.is_empty() and crate.delete_on_pickup and crate.is_available and crate.temporary_lifetime==0. and w.is_spawn_pos_walkable(crate.global_position,16.) and w.archive_relay_reachable(w.landing_pos,crate.global_position)
  var art:=crate.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
  available=available and is_instance_valid(art) and art.texture.resource_path.ends_with("field_supply_satchel.svg") and (not art.material is ShaderMaterial or art.material.shader!=MissionWorld.OUTLINE_SHADER)
  print("FIELD_STASH_PLACED ",id," pos=",crate.global_position," walkable=",w.is_spawn_pos_walkable(crate.global_position,16.)," reachable=",w.archive_relay_reachable(w.landing_pos,crate.global_position)," art=",art.texture.resource_path," material=",art.material)
  sites.append(id)
 var crate:=w._field_stashes[0]
 var pos:=crate.global_position
 p.global_position=w.landing_pos;w._update_minimap(1.)
 var unseen:=not marked(w,pos)
 p.global_position=pos+Vector2(70,0);w._update_minimap(1.)
 var discovered:=marked(w,pos) and w._field_stash_prompt!=null and w._field_stash_prompt.visible
 print("FIELD_STASH_MAP count=",w._field_stashes.size()," available=",available," unseen=",unseen," discovered=",discovered," landing_dist=",pos.distance_to(w.landing_pos))
 check(w._field_stashes.size()==3 and available and unseen and discovered,"three optional seeded sites accessible and discovered only nearby")
 w.camera.global_position=pos;w.camera.reset_smoothing();w.camera.force_update_scroll();p.reset_physics_interpolation()
 for i in 12:await get_tree().process_frame
 if OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/field-stash.png")
 var primary:WeaponBase=p.operation_slots[1]
 var grenade:WeaponBase=p.operation_grenade
 # Full inventory cannot consume the real field crate.
 for item in [primary,p.operation_slots[2],grenade]:
  if is_instance_valid(item):item.refill_operation_supply()
 p.medkits=PlayerEntity.MAX_MEDKITS
 p.global_position=pos;await frames(6)
 var preserved:bool=crate.is_available and not crate.is_queued_for_deletion()
 p.global_position=pos+Vector2(70,0);await frames(4)
 primary.ammo=0
 if primary.uses_magazines():primary.mag_ammo=0;primary.magazines_left=0
 grenade.ammo=0;p.medkits=1;p.health=p.max_health*.7
 var old_health:=p.health;var old_slot:=p.operation_selected_slot
 p.global_position=pos;await frames(8)
 w._update_minimap(1.)
 var consumed:=not is_instance_valid(crate) or crate.is_queued_for_deletion() or not crate.is_available
 check(preserved and consumed and primary.ammo>0 and primary.ammo<primary.max_ammo and grenade.ammo==1 and p.medkits==2 and is_equal_approx(p.health,old_health) and p.operation_selected_slot==old_slot and not marked(w,pos),"real overlap preserves full crate then consumes once for partial resources")
 var standard:=load("res://objects/supply_pickup.tscn").instantiate() as SupplyPickup
 standard.delete_on_pickup=true;standard.prefer_primary_inventory=true;w.add_child(standard);standard._collect_by(p)
 check(primary.ammo==primary.max_ammo and grenade.ammo==grenade.max_ammo and p.medkits==PlayerEntity.MAX_MEDKITS and w._field_stashes.size()==2,"ordinary delivered supply unaffected; finite field cache stays consumed")
 print("FIELD_STASH_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
