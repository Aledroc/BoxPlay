extends Node
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func _ready()->void:
	var mission:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld;mission.mission_seed=777;mission.difficulty_index=1;add_child(mission);mission.set_physics_process(false);mission.set_process(false)
	var room:=mission.current_room as MissionStripRoom
	var cast:Polygon2D
	var occluder:LightOccluder2D
	for c in room.get_node("Props").get_children():
		if c is Polygon2D and c.is_in_group(GameGroundShadow.GROUP) and cast==null:cast=c
		elif c is LightOccluder2D and c.has_meta("ground_kind") and occluder==null:occluder=c
	check(cast!=null and occluder!=null,"actual mission prop cast and native occluder")
	if not cast or not occluder:get_tree().quit(1);return
	room.set_fog_enabled(false);room.set_rain_enabled(false);room.set_day_night(150.)
	var dry:float=cast.modulate.a;var dry_vec:Vector2=-cast.transform.y;var m:=occluder.occluder_light_mask
	room.set_rain_enabled(true);room.set_day_night(150.1)
	check(room.get_shadow_cloudiness()>.01 and room.get_shadow_cloudiness()<.3,"rain starts a gradual transition")
	for i in 15:room.set_day_night(150.2+float(i)*.1)
	var wet:float=cast.modulate.a;var wet_vec:Vector2=-cast.transform.y
	check(wet<dry*.65 and wet_vec.length()<dry_vec.length()*.9 and wet_vec.normalized().dot(dry_vec.normalized())>.99,"rain diffuses and shortens solar projection without changing compass direction")
	room.set_fog_enabled(true)
	for i in 15:room.set_day_night(151.8+float(i)*.1)
	var foggy:float=cast.modulate.a
	check(foggy<wet*.88,"rain and fog jointly reduce the directional projection")
	room.set_day_night(270.);check((-cast.transform.y).normalized().dot(dry_vec.normalized())<.7,"weather preserves changing celestial direction")
	room.set_day_night(450.);check(cast.modulate.a<foggy*.5,"weather preserves weaker night projection")
	check(occluder.occluder_light_mask==m and occluder.occluder.polygon.size()>=3,"weather leaves native geometry and flashlight mask intact")
	var actor:PlayerEntity=mission.players[0];var lamp:ChestFlashlight=actor.get_node("ChestFlashlight") as ChestFlashlight
	actor.current_aim_direction=Vector2.RIGHT;lamp._process(.1);var heading:=lamp.rotation
	actor.current_aim_direction=Vector2.LEFT;lamp._process(.1)
	check(lamp.lamp.enabled and lamp.lamp.shadow_enabled and absf(wrapf(lamp.rotation-heading,-PI,PI))>2.9,"night weather preserves rotating native chest light")
	room.set_rain_enabled(false);room.set_fog_enabled(false);room.set_day_night(150.);check(is_equal_approx(cast.modulate.a,dry),"weather clears when new clear phase starts")
	print("WEATHER actual alpha dry=",dry," rain=",wet," rain+fog=",foggy," after clear=",cast.modulate.a)
	mission.queue_free();await get_tree().process_frame
	var lobby:=load("res://world/lobby_world.tscn").instantiate() as LobbyWorld;add_child(lobby);await get_tree().process_frame
	var camp:=lobby.current_room as LobbyVietnamRoom;camp.set_process(false)
	var camp_cast:Polygon2D
	for c in camp.pieces.get_children():
		if c is Polygon2D and c.is_in_group(GameGroundShadow.GROUP):camp_cast=c;break
	check(camp_cast!=null and bool(camp_cast.get_meta("compact_lobby_projection",false)),"actual compact camp cast")
	if camp_cast:
		camp.set_lobby_day_elapsed(30.,true);var morning:Vector2=-camp_cast.transform.y
		camp.set_lobby_day_elapsed(150.,true);var noon:Vector2=-camp_cast.transform.y
		check(morning.length()>noon.length()*1.35 and morning.normalized().dot(noon.normalized())<.8,"lobby keeps dynamic sun direction and length")
		camp.set_lobby_day_elapsed(286.,true)
		var tint_before:Color=camp._ambient_light.color
		for step in 30:camp.set_lobby_day_elapsed(286.+float(step+1)/60.)
		check(camp._ambient_light.color.r<tint_before.r-.003,"lobby twilight ambient updates across small frame steps")
		camp.set_lobby_day_elapsed(450.,true)
		var p:=lobby._get_local_player();var torch:ChestFlashlight=p.get_node("ChestFlashlight") as ChestFlashlight
		p.current_aim_direction=Vector2.RIGHT;torch._process(.1);var a:=torch.rotation;p.current_aim_direction=Vector2.LEFT;torch._process(.1)
		check(camp.darkness>.95 and torch.lamp.enabled and torch.lamp.shadow_enabled and absf(wrapf(torch.rotation-a,-PI,PI))>2.9,"camp night activates rotating native flashlight")
		camp.set_lobby_day_elapsed(150.,true);torch._process(.1);check(not torch.lamp.enabled,"camp daylight switches chest light off")
		lobby._on_lobby_snapshot_received({"type":"lobby_snap","lobby_day_elapsed":450.0})
		check(is_equal_approx(camp.get_lobby_day_elapsed(),450.) and camp.darkness>.95,"actual lobby snapshot synchronizes host sky phase")
	lobby.queue_free();await get_tree().process_frame
	for f in failures:push_error(f)
	if failures.is_empty():print("PASS: dynamic celestial weather attenuation, native rotating flashlight, lobby day/night and preserved compact casts")
	get_tree().quit(0 if failures.is_empty() else 1)
