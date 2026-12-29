extends RefCounted
## Pure presentation. A surface is a fixed-resolution pixel field, not a
## collection of old impacts. Each new mark modifies only its footprint.
## Live and detached sprites share paged masks; a page is uploaded at most
## once for a batch of changes. No per-actor material or per-frame stamp loop.
const SIZE:=48
const TILES:=8
const PAGE_SIZE:=SIZE*TILES
const PER_PAGE:=TILES*TILES
const STRIDE:=SIZE*SIZE*4
static var _pages:Array[Image]=[]
static var _texture:Texture2DArray
static var _materials:Array[WeakRef]=[]
static var _slots:Dictionary={}
static var _free:Array[int]=[]
static var _next:=0
static var _dirty:Dictionary={}
static var _queued:=false
static var upload_count:=0

static func bind_material(mat:ShaderMaterial)->void:
	if _materials.size()>0 and _materials.size()%128==0:
		var retained:Array[WeakRef]=[]
		for entry in _materials:
			if is_instance_valid(entry.get_ref()):retained.append(entry)
		_materials=retained
	_materials.append(weakref(mat))
	if _texture:mat.set_shader_parameter("surface_pages",_texture)

static func _grow(required:int)->bool:
	if required<_pages.size() and _texture:return true
	var previous_size:=_pages.size()
	var target:=maxi(required+1,maxi(1,_pages.size()*2))
	while _pages.size()<target:
		_pages.append(Image.create(PAGE_SIZE,PAGE_SIZE,false,Image.FORMAT_RGBA8))
	var resource:=Texture2DArray.new()
	var result:=resource.create_from_images(_pages)
	if result!=OK:
		_pages.resize(previous_size)
		return false
	_texture=resource
	var alive:Array[WeakRef]=[]
	for ref in _materials:
		var mat:=ref.get_ref() as ShaderMaterial
		if is_instance_valid(mat):
			mat.set_shader_parameter("surface_pages",_texture)
			alive.append(ref)
	_materials=alive
	_dirty.clear()
	upload_count+=1
	return true

static func _release(id:int)->void:
	if not _slots.has(id):return
	_free.append(int(_slots[id].slot))
	_slots.erase(id)

static func _flush()->void:
	_queued=false
	if not _texture:return
	for page in _dirty:
		_texture.update_layer(_pages[int(page)],int(page))
		upload_count+=1
	_dirty.clear()

static func assign(art:Sprite2D,data:PackedByteArray)->void:
	var id:=art.get_instance_id()
	if data.size()!=STRIDE:
		if _slots.has(id):_release(id)
		# Shader defaults to -1 until this sprite actually needs a surface.
		art.set_instance_shader_parameter("surface_slot",-1)
		return
	if _slots.has(id) and _slots[id].bytes==data:return
	if not _slots.has(id):
		var slot:int
		if not _free.is_empty():slot=_free.pop_back()
		else:slot=_next;_next+=1
		_slots[id]={"slot":slot,"bytes":PackedByteArray()}
		if not art.tree_exiting.is_connected(_release.bind(id)):
			art.tree_exiting.connect(_release.bind(id),CONNECT_ONE_SHOT)
	var record:Dictionary=_slots[id]
	var slot:=int(record.slot)
	var page:=floori(float(slot)/PER_PAGE)
	if not _grow(page):return
	var tile:=posmod(slot,PER_PAGE)
	var offset:=Vector2i((tile%TILES)*SIZE,floori(float(tile)/TILES)*SIZE)
	var image:=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBA8,data)
	_pages[page].blit_rect(image,Rect2i(Vector2i.ZERO,Vector2i(SIZE,SIZE)),offset)
	record.bytes=data
	art.set_instance_shader_parameter("surface_slot",slot)
	_dirty[page]=true
	if not _queued:
		_queued=true;_flush.call_deferred()

static func transfer(source:Sprite2D,copy:Sprite2D)->void:
	var record:Dictionary=_slots.get(source.get_instance_id(),{})
	if not record.is_empty():assign(copy,record.bytes)

# All colors are inherited from the existing stylized surface palette.
# The alpha byte is a precedence level, not transparency: zero = clean,
# 1–3 = shallow, 4–6 = deep, 7–8 = exposed anatomy. Existing deeper
# pixels cannot be overwritten by a weaker stamp.
static func stamp(before:PackedByteArray,uv:Vector2,deep:bool,aspect:Vector2,anatomy:int,direction:int)->PackedByteArray:
	var data:=before.duplicate()
	if data.size()!=STRIDE:
		data=PackedByteArray();data.resize(STRIDE)
	uv=uv.clamp(Vector2(.18,.18),Vector2(.82,.82))
	var ix:=clampi(floori(uv.x*SIZE),0,SIZE-1)
	var iy:=clampi(floori(uv.y*SIZE),0,SIZE-1)
	if data[(iy*SIZE+ix)*4+3]>0:deep=true
	var edge:=.274 if deep else .202
	var anchor:=uv.clamp(Vector2(.24,.24),Vector2(.76,.76))
	# Existing display geometry; expand the bounded rectangle only to
	# include the new mark's anatomical pattern, never rescan old marks.
	var extent:=Vector2(edge,edge)/aspect.max(Vector2.ONE)
	if deep:
		var bone_extent:=Vector2(.38,.34) if anatomy==2 else (Vector2(.34,.34) if anatomy==1 else Vector2(.25,.20))
		extent=extent.max(bone_extent+((anchor-uv).abs()))
	var x0:=clampi(floori((uv.x-extent.x)*SIZE),0,SIZE-1)
	var x1:=clampi(ceili((uv.x+extent.x)*SIZE),0,SIZE-1)
	var y0:=clampi(floori((uv.y-extent.y)*SIZE),0,SIZE-1)
	var y1:=clampi(ceili((uv.y+extent.y)*SIZE),0,SIZE-1)
	var facing_side:=cos(float(direction)*PI/4.)
	var rear:=direction>=5
	for y in range(y0,y1+1):
		for x in range(x0,x1+1):
			var q:=(Vector2(x,y)+Vector2(.5,.5))/float(SIZE)
			var cell:=Vector2(floorf((q.x+.62*q.y)*9.),floorf((q.y-.37*q.x)*12.))
			var chip_value:=cell.dot(Vector2(.371,.693))+cell.x*cell.y*.117
			var chip:=chip_value-floorf(chip_value)
			var gap:=(q-uv).abs()*aspect
			var r:=maxf(maxf(gap.x,gap.y),.72*gap.x+.78*gap.y)+chip*.065
			var priority:=0
			var color:=Color.TRANSPARENT
			if r<edge:
				priority=4 if deep else 1;color=Color(.115,.055,.044)
				if r<edge*.81:priority+=1;color=Color(.51,.135,.095)
				if r<edge*.62:priority+=1;color=Color(.91,.51,.34) if deep and chip>.46 else Color(.225,.053,.05)
				if r<edge*.37:color=Color(.075,.04,.034)
			if deep and anatomy>0:
				var b:=q-anchor
				var bone:=1.
				var torn:=1.
				if anatomy==1:
					var axis:=b.x+.14*b.y
					torn=maxf(absf(axis)*3.2,absf(b.y)*3.4)
					bone=absf(axis)-.089-(.045 if absf(b.y)>=.14 else 0.)
				elif anatomy==2:
					torn=(b*Vector2(2.7,3.3)).length()
					var rib:=b.y-.23*absf(b.x+.14*facing_side)
					bone=absf(fposmod(rib+.065,.13)-.065)-.032
					bone=minf(bone,absf(b.x+.14*facing_side)-(.045 if rear else .024))
				else:
					torn=(b*Vector2(4.5,7.)).length()
					bone=absf(b.y+.16*b.x)-.055
					if rear:
						torn=(b*Vector2(8.,6.)).length()
						bone=absf(b.x)-.064+(.026 if fposmod(b.y*14.,1.)>=.5 else 0.)
					elif fposmod(b.x*16.,1.)<.13:bone=1.
				torn+=chip*.24
				if torn<1.:
					priority=7;color=Color(.39,.085,.057)
					if torn<.79:color=Color(.135,.059,.044)
					if torn<.89 and bone<0.:
						priority=8;color=Color(.93,.84,.62) if bone<-.016 else Color(.57,.395,.235)
			var index:=(y*SIZE+x)*4
			# Equal-priority old pixels are left untouched. Repeated changes
			# only add or deepen surface pixels, never repaint clean regions.
			if priority>int(data[index+3]):
				data[index]=color.r8;data[index+1]=color.g8;data[index+2]=color.b8;data[index+3]=priority
	return data
