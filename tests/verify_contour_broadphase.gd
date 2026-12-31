extends Node2D
const BATCH:=preload("res://world/missions/actor_contour_batch.gd")
const ZOMBIE:=preload("res://entities/zombie.tscn")
var jobs:Array=[]
var failures:=0
func _ready()->void:run.call_deferred()
func legacy(polys:Array,all_points:PackedVector2Array)->PackedVector2Array:
	var merged:Array[PackedVector2Array]=[]
	for item in polys:
		var poly:PackedVector2Array=item
		var at:=0
		while at<merged.size():
			var union:=Geometry2D.merge_polygons(merged[at],poly)
			if union.size()==1:poly=union[0];merged.remove_at(at);at=0
			else:at+=1
		merged.append(poly)
	if all_points.size()<3:return PackedVector2Array()
	var contour:=merged[0] if merged.size()==1 else Geometry2D.convex_hull(all_points)
	if contour.size()>3 and contour[0]==contour[-1]:contour.remove_at(contour.size()-1)
	return contour

func collect(z:CreatureBase,rig:Node)->void:
	var polys:Array[PackedVector2Array]=[]
	var points:=PackedVector2Array()
	var inv:=z.visual_root.global_transform.affine_inverse()
	var ground:Vector2=rig.ground_anchor()
	var size:=Vector2(rig.shadow_width(),40.)
	for item in rig.illustration_sprites():
		var part:=item as Sprite2D
		if not is_instance_valid(part) or not part.is_visible_in_tree() or not part.texture:continue
		var poly:=GameGroundShadow.actor_part_outline(part,inv,ground,size)
		if poly.size()<3:continue
		polys.append(poly);points.append_array(poly)
	if points.size()>=3:jobs.append([polys,points])
func run()->void:
	var z:=ZOMBIE.instantiate() as CreatureBase
	add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
	var rig:Node=z.visual_root.get("_body_rig")
	for skin in ["runner","zombie","screamer","spitter","swamper","bomber","tank","devil"]:
		if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):
			push_error("Rig configure failed");get_tree().quit(1);return
		rig.reset_life_pose();rig.set_gait_identity(17,"normal",2)
		for direction in range(8):
			var facing:=Vector2.from_angle(direction*PI*.25)
			for i in range(12):
				var speed:=0. if i<2 or i>9 else (70. if i<6 else 125.)
				rig.update_pose(direction,facing,facing*speed,i==8 or i==9,false,.033,Color.WHITE)
				collect(z,rig)
			rig.set_crawling(true)
			for i in 4:
				rig.update_pose(direction,facing,facing*28.,false,false,.05,Color.WHITE)
				collect(z,rig)
			rig.set_crawling(false)
			for i in 5:rig.update_pose(direction,facing,facing*70.,false,false,.05,Color.WHITE)
		rig.update_death_pose(.25,Vector2.RIGHT)
		collect(z,rig)
	var before:Array[PackedVector2Array]=[]
	var after:Array[PackedVector2Array]=[]
	for repeat in 3:
		before.clear();after.clear()
		var start:=Time.get_ticks_usec()
		for job in jobs:before.append(legacy(job[0],job[1]))
		var old:=Time.get_ticks_usec()-start
		start=Time.get_ticks_usec()
		for job in jobs:after.append(BATCH.combine(job[0],job[1]))
		var new:=Time.get_ticks_usec()-start
		if before!=after:failures+=1
		print("CONTOUR_BROADPHASE_PROFILE jobs=",jobs.size()," old_us=",old," new_us=",new," digest=",var_to_bytes(after).hex_encode().sha256_text()," exact=",before==after)
	print("CONTOUR_BROADPHASE_RESULT failures=",failures)
	get_tree().quit(0 if failures==0 and jobs.size()>1000 else 1)
