extends RefCounted
# Pure packed polygons only. No nodes, textures, materials or physics are
# accessed from a worker. Preallocated result slots are independently owned.
var inputs:Array=[]
var outputs:Array=[]
# The polygon clipper is expensive even when two limbs are obviously
# separated. A conservative broad phase skips only provably disjoint,
# nondegenerate rectangles; touching and overlapping ones use the exact
# original union and ordering, including all convex-hull fallback cases.
static func _bounds(poly:PackedVector2Array)->Rect2:
	if poly.is_empty():return Rect2()
	var bounds:=Rect2(poly[0],Vector2.ZERO)
	for p in poly:bounds=bounds.expand(p)
	return bounds

static func combine(polys:Array,all_points:PackedVector2Array)->PackedVector2Array:
	var merged:Array[PackedVector2Array]=[]
	var merged_bounds:Array[Rect2]=[]
	for item in polys:
		var poly:PackedVector2Array=item
		var bounds:=_bounds(poly)
		var at:=0
		while at<merged.size():
			var other:=merged_bounds[at]
			if bounds.has_area() and other.has_area() and not bounds.grow(.01).intersects(other,true):
				at+=1
				continue
			var union:=Geometry2D.merge_polygons(merged[at],poly)
			if union.size()==1:
				poly=union[0]
				bounds=bounds.merge(other)
				merged.remove_at(at);merged_bounds.remove_at(at);at=0
			else:at+=1
		merged.append(poly)
		merged_bounds.append(bounds)
	if all_points.size()<3:return PackedVector2Array()
	var contour:=merged[0] if merged.size()==1 else Geometry2D.convex_hull(all_points)
	if contour.size()>3 and contour[0]==contour[-1]:contour.remove_at(contour.size()-1)
	return contour
func _compute(index:int)->void:
	var input:Array=inputs[index]
	outputs[index]=combine(input[0],input[1])
func start_group(jobs:Array,max_workers:int)->int:
	inputs=jobs
	outputs.resize(jobs.size())
	return WorkerThreadPool.add_group_task(_compute,jobs.size(),mini(max_workers,jobs.size()),true,"Actor shadow contours")

func run(jobs:Array,max_workers:int)->Array:
	if jobs.size()>=4 and max_workers>=2:
		var group:=start_group(jobs,max_workers)
		WorkerThreadPool.wait_for_group_task_completion(group)
	else:
		inputs=jobs
		outputs.resize(jobs.size())
		for i in jobs.size():_compute(i)
	return outputs
