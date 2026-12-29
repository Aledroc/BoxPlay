extends Node
func _ready()->void:run.call_deferred()
func legacy_foundation(target:Polygon2D,source:Polygon2D)->void:
	if not source.has_meta("pose_silhouette"):return
	var projected:=target.get_node_or_null("ActorFoundation") as Polygon2D
	if not is_instance_valid(projected):
		projected=Polygon2D.new();projected.name="ActorFoundation";projected.antialiased=true
		projected.color=Color(.075,.095,.052,1.)
		target.add_child(projected)
		target.color.a=0.
		target.set_meta("actor_foundation",true)
	var sc:Vector2=source.get_meta("cast_scale")
	var anchor:Vector2=source.get_meta("shadow_ground_anchor")
	var shape:=source.polygon
	if Geometry2D.triangulate_polygon(shape).is_empty():
		shape=Geometry2D.convex_hull(shape)
		if shape.size()>3 and shape[0]==shape[-1]:shape.remove_at(shape.size()-1)
	var bottom:=-INF;var top:=INF
	for q in shape:bottom=maxf(bottom,q.y);top=minf(top,q.y)
	var band:=maxf(.08,(bottom-top)*.34)
	var feet:=PackedVector2Array()
	for q in shape:
		if q.y>=bottom-band*.7:feet.append(q)
	if feet.is_empty():return
	var left:=feet[0];var right:=feet[0]
	for foot in feet:
		if foot.x<left.x:left=foot
		if foot.x>right.x:right=foot
	# One straight line through the visible left and right support points.
	# The resulting transform is affine, so the contour cannot self-twist.
	var slope:=(right.y-left.y)/maxf(.001,right.x-left.x)
	var intercept:=left.y-slope*left.x
	var rail:=Vector2(sc.x,slope*sc.y)
	var ray:=GameGroundShadow._ground_ray(-target.transform.y)
	var normal:=rail.orthogonal().normalized()
	if absf(ray.dot(normal))<ray.length()*.22:
		ray=(ray+normal*ray.length()*.25*(1. if ray.dot(normal)>=0. else -1.)).normalized()*ray.length()
	var inv:=target.transform.affine_inverse();var out:=PackedVector2Array();var pairs:Array=[]

	for q in shape:
		var support:=q.x*slope+intercept
		var original:=anchor+q*sc
		var height:=support-q.y
		var joined:=anchor+Vector2(q.x,support)*sc+ray*height
		out.append(inv*joined)
		if q.is_equal_approx(left) or q.is_equal_approx(right):pairs.append([original,joined,out.size()-1])
	projected.polygon=out
	projected.set_meta("foundation_support_pairs",pairs)

func make_view()->Array:
	var vp:=SubViewport.new()
	vp.size=Vector2i(256,256)
	vp.disable_3d=true
	vp.transparent_bg=true
	vp.world_2d=World2D.new()
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root:=Node2D.new()
	vp.add_child(root)
	var cast:=Polygon2D.new()
	cast.antialiased=true
	cast.color=Color(.075,.095,.052,1.)
	root.add_child(cast)
	cast.set_meta("pose_silhouette",true)
	cast.set_meta("shadow_ground_anchor",Vector2(128,125))
	cast.set_meta("cast_scale",Vector2(36,55))
	return [vp,cast]
func apply_light(cast:Polygon2D,shape:PackedVector2Array,azimuth:float,stretch:float,scale_xy:Vector2)->void:
	cast.polygon=shape
	cast.set_meta("cast_scale",scale_xy)
	cast.transform=GameGroundShadow._finite_projection(cast,Vector2.from_angle(azimuth),scale_xy,stretch,Vector2(128,125))
	cast.modulate.a=.73
func run()->void:
	var a:=make_view()
	var b:=make_view()
	var old:Polygon2D=a[1]
	var fresh:Polygon2D=b[1]
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
	var rig:Node=z.visual_root._body_rig
	rig.set_gait_identity(17,"normal",2)
	var outlines:Array[PackedVector2Array]=[]
	for dir in [0,1,2,4,6,7]:
		var facing:=Vector2.from_angle(dir*PI*.25)
		for i in 4:rig.update_pose(dir,facing,facing*70.,false,false,.033,Color.WHITE)
		var polys:Array[PackedVector2Array]=[]
		var all_points:=PackedVector2Array()
		for item in rig.illustration_sprites():
			var art:=item as Sprite2D
			if not is_instance_valid(art) or not art.texture or not art.is_visible_in_tree():continue
			var poly:=GameGroundShadow.actor_part_outline(art,z.visual_root.global_transform.affine_inverse(),rig.ground_anchor(),Vector2(rig.shadow_width(),48.))
			polys.append(poly);all_points.append_array(poly)
		outlines.append(GameGroundShadow.CONTOUR_BATCH.combine(polys,all_points))
	var failures:=0
	var max_err:=0.
	var comparisons:=0
	var diff_pixels:=0
	var visible_pixels:=0
	var max_color_err:=0.
	var worst_fraction:=0.
	var old_us:=0
	var new_us:=0
	for shape in outlines:
		if shape.size()<3:failures+=1;continue
		for j in 12:
			var angle:=float(j)*TAU/12.
			var sz:=Vector2(36.+float(j%3)*5.,55.+float(j%5))
			apply_light(old,shape,angle,.48+float(j%3)*.12,sz)
			apply_light(fresh,shape,angle,.48+float(j%3)*.12,sz)
			var start:=Time.get_ticks_usec()
			legacy_foundation(old,old)
			old_us+=Time.get_ticks_usec()-start
			start=Time.get_ticks_usec()
			GameGroundShadow._actor_foundation(fresh,fresh)
			new_us+=Time.get_ticks_usec()-start
			var op:=old.get_node("ActorFoundation") as Polygon2D
			var np:=fresh.get_node("ActorFoundation") as Polygon2D
			if op.polygon.size()!=np.polygon.size():failures+=1;continue
			for k in op.polygon.size():
				var err:=op.to_global(op.polygon[k]).distance_to(np.to_global(np.polygon[k]))
				max_err=maxf(max_err,err);comparisons+=1
				if err>.001:failures+=1
			if j%4==0:
				await RenderingServer.frame_post_draw
				var before:Image=a[0].get_texture().get_image()
				var after:Image=b[0].get_texture().get_image()
				var n:=0
				var differing:=0
				for y in 256:
					for x in 256:
						var ca:=before.get_pixel(x,y)
						var cb:=after.get_pixel(x,y)
						if maxf(ca.a,cb.a)<=.015:continue
						n+=1
						var err:=maxf(absf(ca.a-cb.a),maxf(absf(ca.r-cb.r),maxf(absf(ca.g-cb.g),absf(ca.b-cb.b))))
						max_color_err=maxf(max_color_err,err)
						if err>.025:differing+=1
				if n<50:failures+=1
				visible_pixels+=n;diff_pixels+=differing
				worst_fraction=maxf(worst_fraction,float(differing)/maxi(1,n))
	if comparisons<1000 or worst_fraction>.015:failures+=1
	# Repeated sky motion of the same silhouette; no drawing in this loop.
	var fixed_shape:PackedVector2Array=outlines[0]
	for j in 4000:
		var angle:=float(j%360)*TAU/360.
		apply_light(old,fixed_shape,angle,.61,Vector2(36,55))
		apply_light(fresh,fixed_shape,angle,.61,Vector2(36,55))
		var start:=Time.get_ticks_usec()
		legacy_foundation(old,old)
		old_us+=Time.get_ticks_usec()-start
		start=Time.get_ticks_usec()
		GameGroundShadow._actor_foundation(fresh,fresh)
		new_us+=Time.get_ticks_usec()-start
	print("SHADOW_MESH_EXACT comparisons=",comparisons," failures=",failures," max_world_error=",max_err," diff_pixels=",diff_pixels," visible_pixels=",visible_pixels," worst_fraction=",worst_fraction," max_color_error=",max_color_err," old_us=",old_us," new_us=",new_us)
	get_tree().quit(0 if failures==0 else 1)
