extends Node
const Batch:=preload("res://effects/blood_ground_marks.gd")
func _ready()->void:run.call_deferred()
func legacy_append(points:PackedVector2Array,indices:PackedInt32Array,colors:PackedColorArray,rim:PackedVector2Array,triangles:PackedInt32Array,center:Vector2,stretch:Vector2,tone:Color)->void:
	var offset:=points.size()
	for p in rim:
		points.append(center+p*stretch)
		colors.append(tone)
	for k in triangles:indices.append(offset+k)

func reference(batch:Node)->Array:
	var points:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	for m in batch._marks:
		var alpha:float=batch.mark_opacity(m,batch._clock)
		if alpha<=0.:continue
		var grow:=1.-pow(1.-clampf((batch._clock-float(m.born))/batch.GROW_SECONDS,0.,1.),2.)
		var stretch:=Vector2(.23,.18).lerp(Vector2(1.24,.64),grow)
		var center:Vector2=m.pos
		var rim:PackedVector2Array=m.rim
		var triangles:PackedInt32Array=m.triangles
		var a:=float(m.alpha)*alpha
		legacy_append(points,indices,colors,rim,triangles,center,stretch,Color(.16,.046,.032,a))
		legacy_append(points,indices,colors,rim,triangles,center,stretch*Vector2(.78,.68),Color(.56,.092,.057,a))
		if float(m.size)>1.8:
			var start:=rim[1]*.54
			var finish:=rim[2]*.49
			var normal:=(finish-start).normalized().orthogonal()*.17
			var quad:=PackedVector2Array([start+normal,finish+normal,finish-normal,start-normal])
			legacy_append(points,indices,colors,quad,PackedInt32Array([0,1,2,0,2,3]),center,stretch,Color(.93,.46,.25,.78*alpha))
	return [points,indices,colors]

func run()->void:
	seed(168)
	var batch:=Batch.new()
	add_child(batch)
	batch.set_process(false)
	var failures:=0
	var comparisons:=0
	var old_us:=0
	var new_us:=0
	for i in 40:batch.add_mark(Vector2(50+(i%10)*24,80+(i/10)*24),1.2+float(i%8),Color("631513cd"))
	batch._clock=1.0
	for i in 8:batch.add_mark(Vector2(120+i*5,170),5.,Color("631513cd"))
	# Warm the cache, then compare repeated redraws with still and growing spots.
	batch._build_mesh()
	for i in 600:
		batch._clock=1.0+float(i%17)*.01
		var start:=Time.get_ticks_usec()
		var old:=reference(batch)
		old_us+=Time.get_ticks_usec()-start
		start=Time.get_ticks_usec()
		var new:=batch._build_mesh()
		new_us+=Time.get_ticks_usec()-start
		comparisons+=1
		if old!=new:failures+=1
	# Add new spots at full budget and test fade/order/expiry. No static
	# geometry may override alpha once its retirement or natural fade starts.
	batch._clock=2.
	for i in 16:batch.add_mark(Vector2(120+i*3,170),5.,Color("631513cd"))
	for now in [2.,2.15,2.4,17.99,18.,19.,21.1,23.2]:
		batch._clock=now
		batch._update_marks()
		comparisons+=1
		if reference(batch)!=batch._build_mesh():failures+=1
	if not batch._marks.is_empty():failures+=1
	print("BLOOD_MARK_MESH_EXACT comparisons=",comparisons," failures=",failures," old_us=",old_us," new_us=",new_us)
	get_tree().quit(0 if failures==0 else 1)
