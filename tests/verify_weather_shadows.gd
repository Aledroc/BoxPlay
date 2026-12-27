extends Node
## Three present-day visual cases. Native infinite wedge shadows were
## deliberately retired by the approved finite illustrated projection.
var failures:=0
func check(ok:bool,msg:String)->void:
 print("WEATHER ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func cast_in(root:Node,tag:String="")->Polygon2D:
 for n in get_tree().get_nodes_in_group(GameGroundShadow.GROUP):
  if not n is Polygon2D or not root.is_ancestor_of(n) or not n.has_meta("source_art"):continue
  var art:Sprite2D=n.get_meta("source_art")
  if tag.is_empty() or tag in str(art.name).to_lower():return n
 return null
func run()->void:
 var mission:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 mission.mission_seed=777;mission.difficulty_index=1;add_child(mission);mission.set_physics_process(false);mission.set_process(false)
 var room:=mission.current_room as MissionStripRoom
 var cast:=cast_in(room)
 if not cast:check(false,"environment has real source art");get_tree().quit(1);return
 # Headless cameras can cull distant art; explicitly refresh this actual
 # projection from the production sky state at each sampled phase.
 mission.camera.global_position=cast.global_position;mission.camera.reset_physics_interpolation();mission.camera.force_update_scroll()
 await get_tree().process_frame
 room.set_fog_enabled(false);room.set_rain_enabled(false);room.set_day_night(150.,true)
 GameGroundShadow.refresh_cast(cast)
 var dry:float=cast.modulate.a;var dry_vec:Vector2=-cast.transform.y;var dry_length:float=GameGroundShadow.current_sky().length
 room.set_rain_enabled(true);room.set_day_night(150.1)
 var gradual:=room.get_shadow_cloudiness()>.01 and room.get_shadow_cloudiness()<.3
 for i in 15:room.set_day_night(150.2+float(i)*.1)
 GameGroundShadow.refresh_cast(cast)
 var wet:float=cast.modulate.a;var wet_vec:Vector2=-cast.transform.y;var wet_length:float=GameGroundShadow.current_sky().length
 room.set_fog_enabled(true)
 for i in 15:room.set_day_night(151.8+float(i)*.1)
 GameGroundShadow.refresh_cast(cast)
 var foggy:float=cast.modulate.a
 room.set_day_night(270.);GameGroundShadow.refresh_cast(cast)
 var turn:=(-cast.transform.y).normalized().dot(dry_vec.normalized())<.7
 room.set_day_night(450.);GameGroundShadow.refresh_cast(cast)
 print("WEATHER_DEBUG ",gradual," dry=",dry," wet=",wet," fog=",foggy," len=",dry_vec.length(),"/",wet_vec.length()," direction=",wet_vec.normalized().dot(dry_vec.normalized())," turn=",turn," night=",cast.modulate.a)
 check(gradual and wet<dry*.65 and wet_length<dry_length*.9 and wet_vec.normalized().dot(dry_vec.normalized())>.99 and foggy<wet*.88 and turn and cast.modulate.a<foggy*.5,"weather weights the finite celestial art cast, without native blocker")
 var actor:PlayerEntity=mission.players[0];var lamp:ChestFlashlight=actor.get_node("ChestFlashlight")
 if actor.airlift_active:actor.finish_airlift()
 actor.set_physics_process(false);actor.global_position=cast.global_position+Vector2(-45,0);actor.current_aim_direction=Vector2.RIGHT;lamp._process(.5)
 var foliage:=get_tree().get_nodes_in_group(GameGroundShadow.LOCAL_FOLIAGE)
 GameGroundShadow._update_foliage_local(get_tree())
 var material:=GameGroundShadow.foliage_local_material()
 var on:=lamp.lamp.enabled and not lamp.lamp.shadow_enabled and not foliage.is_empty() and foliage.all(func(n):return n.visible) and int(material.get_shader_parameter("beam_count"))>0
 var heading:=lamp.rotation;actor.current_aim_direction=Vector2.LEFT;lamp._process(.5);GameGroundShadow._update_foliage_local(get_tree())
 var turns:=absf(wrapf(lamp.rotation-heading,-PI,PI))>2.9
 room.set_rain_enabled(false);room.set_fog_enabled(false);room.set_day_night(150.);lamp._process(.5);GameGroundShadow._update_foliage_local(get_tree())
 check(on and turns and not lamp.lamp.enabled and int(material.get_shader_parameter("beam_count"))==0 and foliage.all(func(n):return not n.visible),"actual foliage shares the directed beam; day turns off local projections")
 mission.queue_free();await get_tree().process_frame
 var lobby:=load("res://world/lobby_world.tscn").instantiate() as LobbyWorld
 add_child(lobby);await get_tree().process_frame;lobby.set_process(false);lobby.set_physics_process(false)
 var camp:=lobby.current_room as LobbyVietnamRoom;camp.set_process(false)
 var tent:=cast_in(camp,"prop_tent_supply")
 if not tent:check(false,"Blue Oyster pavilion source art");get_tree().quit(1);return
 camp.set_lobby_day_elapsed(30.,true);var morning:Vector2=-tent.transform.y;var morning_length:float=GameGroundShadow.current_sky().length
 camp.set_lobby_day_elapsed(150.,true);var noon:Vector2=-tent.transform.y;var noon_length:float=GameGroundShadow.current_sky().length
 var celestial:=morning_length>noon_length*1.35 and morning.normalized().dot(noon.normalized())<.8
 camp.set_lobby_day_elapsed(450.,true)
 for light in get_tree().get_nodes_in_group(GameGroundShadow.ART_LIGHTS):light.enabled=false
 var p:=lobby._get_local_player();p.set_physics_process(false);var torch:ChestFlashlight=p.get_node("ChestFlashlight")
 var ground:Vector2=tent.get_parent().to_global(tent.get_meta("shadow_ground_anchor"))
 p.global_position=ground+Vector2(-92,12);p.current_aim_direction=Vector2.RIGHT;torch._process(.5)
 GameGroundShadow.force_sync_masks=true;GameGroundShadow._light_frame=-1;GameGroundShadow._update_static_art(tent)
 var local:=tent.get_meta("local_art_cast",null) as Polygon2D
 var mask:=local.get_node_or_null("HeightAlphaProjection") as Sprite2D if is_instance_valid(local) else null
 var lit:=is_instance_valid(local) and local.visible and is_instance_valid(mask) and mask.has_meta("height_data") and mask.visible
 var sky:=tent.transform
 p.current_aim_direction=Vector2.LEFT;torch._process(.5);GameGroundShadow._light_frame=-1;GameGroundShadow._update_static_art(tent)
 print("PAVILION_DEBUG ",celestial," morning=",morning.length()," noon=",noon.length()," dir=",morning.normalized().dot(noon.normalized())," lit=",lit," lamp=",torch.lamp.enabled," local=",is_instance_valid(local)," mask=",is_instance_valid(mask)," off=",not local.visible if is_instance_valid(local) else false," sky=",tent.transform.is_equal_approx(sky))
 check(celestial and lit and not local.visible and tent.transform.is_equal_approx(sky),"real pavilion finite mask responds to lamp, celestial cast does not rotate")
 GameGroundShadow.force_sync_masks=false
 print("WEATHER_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
