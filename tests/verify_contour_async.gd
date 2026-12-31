extends Node2D
const BATCH:=preload("res://world/missions/actor_contour_batch.gd")
const ZOMBIE:=preload("res://entities/zombie.tscn")
var failures:=0
func _ready()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("ASYNC_CONTOUR ",label," ok=",ok)
	if not ok:failures+=1
func run()->void:
	var targets:Array[Polygon2D]=[]
	var expected:Array[PackedVector2Array]=[]
	var old:=PackedVector2Array([Vector2(-1,0),Vector2(1,0),Vector2(0,-1)])
	for i in 8:
		var actor:=ZOMBIE.instantiate() as CreatureBase
		actor.position=Vector2(100+i*55,200)
		add_child(actor);actor.set_physics_process(false);actor.visual_root.set_process(false)
		var rig:Node=actor.visual_root._body_rig
		var dir:=Vector2.from_angle(float(i)*PI*.25)
		rig.update_pose(i,dir,dir*90.,false,false,.05,Color.WHITE)
		var cast:Polygon2D=actor.visual_root.get("_actor_sky_shadow")
		cast.show();cast.polygon=old
		cast.set_meta("pose_silhouette",true)
		var serial:=100+i
		cast.set_meta("actor_contour_serial",serial)
		var polys:Array[PackedVector2Array]=[]
		var points:=PackedVector2Array()
		var inv:=actor.visual_root.global_transform.affine_inverse()
		var ground:Vector2=rig.ground_anchor()
		var size:=Vector2(rig.shadow_width(),40.)
		for item in rig.illustration_sprites():
			var art:=item as Sprite2D
			if not is_instance_valid(art) or not art.is_visible_in_tree() or not art.texture:continue
			var poly:=GameGroundShadow.actor_part_outline(art,inv,ground,size)
			if poly.size()<3:continue
			polys.append(poly);points.append_array(poly)
		expected.append(BATCH.combine(polys,points));targets.append(cast)
		GameGroundShadow._pending_actor_contours.append([cast,serial,polys,points])
	GameGroundShadow._flush_actor_contours()
	check(GameGroundShadow._actor_contour_group>=0 and GameGroundShadow.actor_contour_async_batches==1,"one group submitted without immediate wait")
	var preserved:=true
	for cast in targets:preserved=preserved and cast.polygon==old
	check(preserved,"previous silhouette stays visible during worker execution")
	# A newer synchronous pose must not be overwritten by the old worker.
	targets[0].set_meta("actor_contour_serial",999)
	await get_tree().process_frame
	var exact:=targets[0].polygon==old
	for i in range(1,targets.size()):exact=exact and targets[i].polygon==expected[i]
	check(exact and GameGroundShadow._actor_contour_group==-1,"next frame publishes exact valid contours only, rejects stale pose")
	print("ASYNC_CONTOUR_RESULT failures=",failures," wait_us=",GameGroundShadow.actor_contour_async_wait_usec)
	get_tree().quit(0 if failures==0 else 1)
