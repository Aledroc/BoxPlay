extends Node2D
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func _ready()->void:
	var mission:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
	mission.mission_seed=777;mission.difficulty_index=1
	add_child(mission);mission.set_physics_process(false);mission.set_process(false)
	var pos:=mission.landing_pos+Vector2(115,0)
	var prop:=mission.spawn_prop("artillery",pos,{})
	var spr:=prop.get_node_or_null("ArtilleryReferenceArt") as Sprite2D
	var shadow:=prop.get_node_or_null("ArtilleryCastShadow") as Sprite2D
	check(spr!=null and spr.texture.get_width()>512 and is_equal_approx(float(spr.texture.get_width())*spr.scale.x,142.),"actual objective prop is high-res independent art at intended in-game size")
	check(shadow!=null and spr!=null and shadow.texture==spr.texture and shadow.scale.y<spr.scale.y and prop.global_position==pos,"exact flattened silhouette shadow and unchanged gameplay position")
	var icon:=StratagemData.load_icon("artillery_105")
	check(icon!=null and icon.get_size()==Vector2(128,128) and StratagemData.get_icon_path("artillery_105").ends_with(".svg"),"actual independent red vector icon loaded")
	var strike:=StrikeEffect.new();add_child(strike);strike.set_physics_process(false)
	strike.setup("artillery_105",pos,pos+Vector2(430,300))
	strike.tick_strike(.01)
	var nodes:=get_tree().get_nodes_in_group("game_artillery_impact_visual")
	check(strike._events_fired==1 and strike._flashes.size()==1,"existing first gameplay event and its timing unchanged")
	check(nodes.size()>=1,"strategem spawns separate faceted visual")
	if not nodes.is_empty():
		var v:=nodes.back() as GameArtilleryImpact
		check(v!=null and v._light!=null and v.visual_size==StrikeEffect.ARTY_BLAST_RADIUS,"actual visual impact light, normal game visual scale")
	var marks:=get_tree().get_nodes_in_group("game_artillery_crater")
	check(not marks.is_empty(),"separate existing crater art on ground")
	var n_before:=nodes.size()
	mission.artillery_strike(pos+Vector2(500,500),200.)
	check(get_tree().get_nodes_in_group("game_artillery_impact_visual").size()>=n_before+7,"mission objective creates all seven cosmetic impacts")
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: live artillery objective prop and exact silhouette shadow, vector icon, separate strategic and objective impact VFX, game event count unchanged")
	get_tree().quit(0 if failures.is_empty() else 1)
