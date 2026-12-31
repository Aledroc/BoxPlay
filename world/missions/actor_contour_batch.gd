extends RefCounted
# Pure packed polygons only. No nodes, textures, materials or physics are
# accessed from a worker. Preallocated result slots are independently owned.
var inputs:Array=[]
var outputs:Array=[]
static func combine(polys:Array,all_points:PackedVector2Array)->PackedVector2Array:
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
