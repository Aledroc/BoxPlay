extends Node
## Native illustration and existing collectible placement only.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("TROPHY_ART ", "PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=777
	world.difficulty_index=6
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame
	world.set_process(false)
	var kinds:Dictionary={}
	for site in world.plan.get("trophy_sites",[]):
		var id:String=site.id
		var kind:String=site.kind
		var root:=world.get_node_or_null("TrophySite_"+id) as Node2D
		check(is_instance_valid(root) and root.position.is_equal_approx(site.pos),"site root matches the original generated position "+kind)
		if not is_instance_valid(root):continue
		var art:=root.get_node_or_null("SiteArt") as Sprite2D
		check(is_instance_valid(art) and art.texture.resource_path.ends_with("/trophy_sites/"+kind+".png"),"actual unique imported artwork "+kind)
		if not is_instance_valid(art):continue
		kinds[kind]=true
		var tex:=art.texture.get_image()
		check(tex!=null and not tex.is_empty() and tex.get_pixel(0,0).a<.01 and is_equal_approx(art.texture.get_width()*art.scale.x,float(TrophySites.SITE_WIDTH[kind])),"transparent art uses authored game scale "+kind)
		var cast:=root.get_node_or_null("ProjectedCastShadow")
		check(is_instance_valid(cast) and cast.get_meta("source_art",null)==art,"native dynamic sprite shadow "+kind)
		var expected:=int(site.count)
		var actual:=0
		for t in world._trophies:
			if not is_instance_valid(t) or not String(t.trophy_id).begins_with(id+"_"):continue
			var idx:=int(String(t.trophy_id).get_slice("_",String(t.trophy_id).get_slice_count("_")-1))
			var target:Vector2=site.pos+Vector2(float(idx)*18.0-float(expected-1)*9.0,14.0)
			check(t.global_position.is_equal_approx(target) and t.trophy_type==site.trophy_type,"existing collectible position and type "+String(t.trophy_id))
			actual+=1
		check(actual==expected,"same collectible count "+kind)
	check(kinds.size()==5,"all five actual generated location illustrations")
	print("TROPHY_ART_RESULT checks=",checks," failures=",failures)
	world.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
