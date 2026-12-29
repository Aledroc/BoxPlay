extends Node2D
## Scene-local batch for the small illustrated ground marks. Liquid pools,
## actor stains and all injury/gameplay logic remain independent.
const MAX_MARKS:=48
const MAX_RETIRING:=16
const RETIRE_SECONDS:=.32
const GROW_SECONDS:=.19
const HOLD_SECONDS:=18.
const FADE_SECONDS:=3.
const ANIM_TICK:=1./30.
var _marks:Array[Dictionary]=[]
var _clock:=0.
var _next_update:=0.

func _ready()->void:
	top_level=true
	global_transform=Transform2D.IDENTITY
	z_as_relative=false
	z_index=-6 # same ground layer as BloodPoolEffect.GROUND_Z
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)

func add_mark(world:Vector2,size:float,tone:Color)->void:
	if not world.is_finite() or not is_finite(size) or size<=0.:return
	# Don't instantly remove visible marks under a burst. When the reserved
	# fade budget is full, omit a redundant new visual until one expires.
	if _marks.size()>=MAX_MARKS+MAX_RETIRING:return
	var active:=0
	var oldest:=-1
	for i in _marks.size():
		if float(_marks[i].retire_at)<0.:
			active+=1
			if oldest<0:oldest=i
	if active>=MAX_MARKS and oldest>=0:
		_marks[oldest].retire_at=_clock
	var sides:=randi_range(5,10)
	var tilt:=randf_range(-.6,.6)
	var aspect:=randf_range(.59,1.5)
	var rim:=PackedVector2Array()
	for i in sides:
		var a:=TAU*(i+randf_range(-.18,.18))/sides
		rim.append((Vector2.from_angle(a)*Vector2(aspect,1.)).rotated(tilt)*size*randf_range(.55,1.23))
	var triangles:=Geometry2D.triangulate_polygon(rim)
	if triangles.is_empty():return
	_marks.append({"pos":world,"size":size,"alpha":tone.a,"rim":rim,"triangles":triangles,"born":_clock,"retire_at":-1.})
	_next_update=0.
	set_process(true)
	queue_redraw()

func mark_opacity(mark:Dictionary,now:float)->float:
	var natural:=1.-clampf((now-float(mark.born)-HOLD_SECONDS)/FADE_SECONDS,0.,1.)
	if float(mark.retire_at)<0.:return natural
	return minf(natural,1.-clampf((now-float(mark.retire_at))/RETIRE_SECONDS,0.,1.))

func _process(delta:float)->void:
	_clock+=delta
	_next_update-=delta
	if _next_update<=0.:_update_marks()

func _update_marks()->void:
	var next:=INF
	var animated:=false
	var removed:=false
	for i in range(_marks.size()-1,-1,-1):
		var m:=_marks[i]
		var age:=_clock-float(m.born)
		if mark_opacity(m,_clock)<=0.:
			_marks.remove_at(i);removed=true
			continue
		if age<GROW_SECONDS or age>=HOLD_SECONDS or float(m.retire_at)>=0.:animated=true
		else:next=minf(next,HOLD_SECONDS-age)
	# If no mark changes, keep the already submitted triangle buffer and
	# wait until the next expiry. No per-mark Node, Timer, or Tween.
	_next_update=ANIM_TICK if animated else maxf(ANIM_TICK,next)
	if animated or removed or not is_inf(next):queue_redraw()
	if _marks.is_empty():set_process(false)

func _append_shape(points:PackedVector2Array,indices:PackedInt32Array,colors:PackedColorArray,rim:PackedVector2Array,triangles:PackedInt32Array,center:Vector2,stretch:Vector2,tone:Color)->void:
	var offset:=points.size()
	for p in rim:
		points.append(center+p*stretch)
		colors.append(tone)
	for k in triangles:indices.append(offset+k)

# Emit the unchanged mesh for one mark. Stable geometry is computed once;
# old marks have no growth/fade calculations while their hold is active.
func _append_mark(m:Dictionary,alpha:float,points:PackedVector2Array,indices:PackedInt32Array,colors:PackedColorArray)->void:
	var grow:=1.-pow(1.-clampf((_clock-float(m.born))/GROW_SECONDS,0.,1.),2.)
	var stretch:=Vector2(.23,.18).lerp(Vector2(1.24,.64),grow)
	var center:Vector2=m.pos
	var rim:PackedVector2Array=m.rim
	var triangles:PackedInt32Array=m.triangles
	var a:=float(m.alpha)*alpha
	_append_shape(points,indices,colors,rim,triangles,center,stretch,Color(.16,.046,.032,a))
	_append_shape(points,indices,colors,rim,triangles,center,stretch*Vector2(.78,.68),Color(.56,.092,.057,a))
	if float(m.size)>1.8:
		var start:=rim[1]*.54
		var finish:=rim[2]*.49
		var normal:=(finish-start).normalized().orthogonal()*.17
		var quad:=PackedVector2Array([start+normal,finish+normal,finish-normal,start-normal])
		_append_shape(points,indices,colors,quad,PackedInt32Array([0,1,2,0,2,3]),center,stretch,Color(.93,.46,.25,.78*alpha))

func _build_mesh()->Array:
	var points:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	for m in _marks:
		var age:=_clock-float(m.born)
		if age>=GROW_SECONDS and age<HOLD_SECONDS and float(m.retire_at)<0.:
			# Preserve the original painter order, including overlapping spots.
			if not m.has("still_mesh"):
				var pts:=PackedVector2Array()
				var cols:=PackedColorArray()
				var inds:=PackedInt32Array()
				_append_mark(m,1.,pts,inds,cols)
				m.still_mesh=[pts,inds,cols]
			var cached:Array=m.still_mesh
			var offset:=points.size()
			points.append_array(cached[0])
			colors.append_array(cached[2])
			for k:int in cached[1]:indices.append(offset+k)
		else:
			var alpha:=mark_opacity(m,_clock)
			if alpha>0.:_append_mark(m,alpha,points,indices,colors)
	return [points,indices,colors]

func _draw()->void:
	var mesh:=_build_mesh()
	if not mesh[1].is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),mesh[1],mesh[0],mesh[2])
