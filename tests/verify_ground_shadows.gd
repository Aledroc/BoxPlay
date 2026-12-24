extends Node2D
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func _ready()->void:
	var mission:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
	mission.mission_seed=777;mission.difficulty_index=1;add_child(mission)
	mission.set_process(false);mission.set_physics_process(false)
	var room:=mission.current_room as MissionStripRoom
	var art_pos:Vector2=mission.landing_pos+Vector2(35,0)
	var orientations:Dictionary={}
	for s in range(777,825):
		mission.mission_seed=s
		var idx:=mission._artillery_art_variant(art_pos)
		if orientations.has(idx):continue
		var prop:=mission.spawn_prop("artillery",art_pos,{})
		orientations[idx]=prop
		var spr:=prop.get_node("ArtilleryReferenceArt") as Sprite2D
		var cast:=prop.get_node("ArtilleryCastShadow") as Polygon2D
		check(cast.polygon.size()>=3 and cast.has_meta("cast_scale"),"actual geometric projection, no bitmap copy")
		var occluder:=prop.get_node("GroundLightOccluder") as LightOccluder2D
		check(occluder.occluder.polygon.size()>=3 and occluder.occluder_light_mask==GameGroundShadow.FLASHLIGHT_MASK,"real flashlight occluder from support footprint")
		check(cast.position.is_equal_approx(cast.get_meta("shadow_ground_anchor")),"projection originates at alpha contact anchor")
		var n:=0
		for child in prop.get_children():
			if child.name.begins_with("GroundSupport_"):
				n+=1
				check(child.z_index<spr.z_index and spr.get_rect().has_point(spr.transform.affine_inverse()*child.position),"wheel/trail support stays under art and inside its bounds")
		check(n==(2 if idx==2 else 3),"artillery has separately grounded wheels and support")
	check(orientations.size()==4,"all authored directions")
	var props:int=mission.plan.get("props",[]).size()
	var casts:=get_tree().get_nodes_in_group(GameGroundShadow.GROUP)
	check(casts.size()>=props+4,"actual environment and objectives receive projected shadows")
	for item in casts:check(item is Polygon2D,"all celestial shadows are actual geometry")
	room.set_day_night(150.)
	var selected:Polygon2D=orientations[0].get_node("ArtilleryCastShadow")
	var day:float=selected.modulate.a
	var noon_vec:Vector2=-selected.transform.y
	var noon_len:=noon_vec.length()
	room.set_day_night(30.)
	var morning_vec:Vector2=-selected.transform.y
	check(morning_vec.length()>noon_len*1.35 and absf(morning_vec.normalized().dot(noon_vec.normalized()))<.8,"day phase changes both direction and length")
	room.set_day_night(270.)
	var sunset_vec:Vector2=-selected.transform.y
	check(sunset_vec.normalized().dot(morning_vec.normalized())<.2,"sunset casts in a different compass direction")
	room.set_day_night(450.)
	check(selected.modulate.a<day*.5,"moon cast is weaker and changes direction")
	check((-selected.transform.y).normalized().dot(noon_vec.normalized())<-.90,"night and midday cast toward opposite directions")
	var contact:Sprite2D=orientations[0].get_node("GroundSupport_0")
	check(contact.modulate.a>.5,"night retains contact shadow")
	room.set_day_night(150.)
	check(is_equal_approx(selected.modulate.a,day),"day cast returns smoothly")
	var foliage:=room.get_node("Foliage")
	var actual_foliage:=0
	var batch_shadows:=0
	for child in foliage.get_children():
		if child.name.begins_with("FoliageContact_"):batch_shadows+=1
		elif child.name.begins_with("Foliage_"):actual_foliage+=child.multimesh.instance_count
	check(batch_shadows<=3 and actual_foliage==room.get_foliage_count(),"batched ground contacts preserve count, no per-plant nodes")
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: finite dynamic sun/moon direction and length, actual light occluders, four support geometries, <=3 foliage batches")
	get_tree().quit(0 if failures.is_empty() else 1)
