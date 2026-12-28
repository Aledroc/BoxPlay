class_name JungleThickets
extends Node2D

signal gate_changed(gate_id:int,progress:int,actor:PlayerEntity)
const CUTS_REQUIRED:=1
const QUERY_CELL:=96.0
const CLEAR_REACH:=56.0
const SOIL:=Color(.16,.23,.095,.48)
var _gates:Dictionary={}
var _brush_grid:Dictionary={}
var _cleared_bits:=PackedByteArray()
var _tree_bodies:Array[StaticBody2D]=[]
var _records:Array[Dictionary]=[]
var _occluders:Array[LightOccluder2D]=[]
const OCC_CELL:=384.
const OCC_RADIUS:=1050.
var _occluder_grid:Dictionary={}
var _visible_occluders:Dictionary={}
var _prompt:Label
var _prompt_timer:=0.0

func configure(massifs:Array)->void:
	_records.assign(massifs)
	add_to_group("jungle_thicket_provider")
	_paint_grove_ground()
	var border_body:StaticBody2D=null
	for m in _records:
		if bool(m.border):
			if border_body==null:
				border_body=StaticBody2D.new();border_body.name="ForestBorders"
				border_body.collision_layer=1;border_body.collision_mask=0;add_child(border_body)
				border_body.add_to_group("jungle_massif_collision")
			var shape:=CollisionPolygon2D.new();shape.polygon=m.poly;border_body.add_child(shape)
			continue
		for sec in m.get("sections",[]):_register_section(sec)
	_prompt=Label.new();_prompt.name="BrushPrompt";_prompt.z_index=20
	_prompt.add_theme_font_size_override("font_size",15)
	_prompt.add_theme_color_override("font_color",Color("#e2d6a1"))
	_prompt.add_theme_color_override("font_outline_color",Color("#252918"))
	_prompt.add_theme_constant_override("outline_size",5)
	_prompt.visible=false;add_child(_prompt)

# Loose bushes and each cell of a connected grove have distinct
# persistent identifiers. The world boundary and tree trunks do not.
func _register_section(sec:Dictionary)->void:
	var id:int=int(sec.id)
	var body:StaticBody2D=null
	if bool(sec.solid):
		body=_add_collision(sec.center,sec.polygon,"Brush_%d"%id)
		body.add_to_group("jungle_brush_gate")
	var entry:=sec.duplicate();entry["body"]=body;entry["progress"]=0
	_gates[id]=entry
	var key:=Vector2i(floori(Vector2(sec.center).x/QUERY_CELL),floori(Vector2(sec.center).y/QUERY_CELL))
	var ids:Array=_brush_grid.get(key,[]);ids.append(id);_brush_grid[key]=ids

func add_loose_brush(sections:Array)->void:
	for sec in sections:_register_section(sec)

func add_tree_footprints(entries:Array)->void:
	if entries.is_empty():return
	var body:=StaticBody2D.new();body.name="ForestTrunks"
	body.collision_layer=1;body.collision_mask=0;add_child(body)
	body.add_to_group("jungle_massif_collision")
	body.add_to_group("jungle_tree_collision");_tree_bodies.append(body)
	for i in entries.size():
		var center:Vector2=entries[i].pos
		var radius:float=entries[i].radius
		var poly:=PackedVector2Array()
		for j in 8:poly.append(center+Vector2.from_angle(TAU*j/8.)*radius)
		var shape:=CollisionPolygon2D.new();shape.polygon=poly;body.add_child(shape)

func get_clearable_count()->int:return _gates.size()

func _paint_grove_ground()->void:
	var verts:=PackedVector2Array()
	var colors:=PackedColorArray()
	for m in _records:
		var poly:PackedVector2Array=m.poly
		var center:Vector2=m.center
		for i in poly.size():
			var a:=poly[i];var b:=poly[(i+1)%poly.size()]
			var ao:=a+(a-center).normalized()*17.
			var bo:=b+(b-center).normalized()*17.
			var col:=Color(.20,.29,.12,.43);var fade:=Color(.20,.29,.12,0.)
			_tri(verts,colors,center,a,b,SOIL,col,col)
			_tri(verts,colors,a,b,bo,col,col,fade)
			_tri(verts,colors,a,bo,ao,col,fade,fade)
	if verts.is_empty():return
	var mesh:=ArrayMesh.new();var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_COLOR]=colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mi:=MeshInstance2D.new();mi.name="ContinuousGroveFloor";mi.mesh=mesh;mi.z_index=-7;add_child(mi)

func _tri(v:PackedVector2Array,c:PackedColorArray,a:Vector2,b:Vector2,d:Vector2,ca:Color,cb:Color,cd:Color)->void:
	v.append(a);v.append(b);v.append(d);c.append(ca);c.append(cb);c.append(cd)

func _add_collision(center:Vector2,world_poly:PackedVector2Array,node_name:String)->StaticBody2D:
	var body:=StaticBody2D.new();body.name=node_name;body.position=center
	body.collision_layer=1;body.collision_mask=0;add_child(body)
	var local:=PackedVector2Array()
	for q in world_poly:local.append(q-center)
	var shape:=CollisionPolygon2D.new();shape.polygon=local;body.add_child(shape)
	body.add_to_group("jungle_massif_collision")
	# Collision remains independent of lighting. The actual painted forest
	# silhouettes are projected by the foliage render batches, not this floor.
	return body

func has_live_brush_near(pos:Vector2,reach:float)->bool:
	var cell:=Vector2i(floori(pos.x/QUERY_CELL),floori(pos.y/QUERY_CELL))
	for x in range(cell.x-1,cell.x+2):
		for y in range(cell.y-1,cell.y+2):
			for id in _brush_grid.get(Vector2i(x,y),[]):
				var brush:Dictionary=_gates[id]
				if int(brush.progress)==0 and JungleMassifs.point_distance(pos,brush.polygon)<reach:return true
	return false

func _nearest_gate(actor:PlayerEntity,reach:float)->Dictionary:
	if not is_instance_valid(actor) or actor.is_dead:return {}
	var p:=to_local(actor.global_position)
	var aim:=actor.current_aim_direction.normalized()
	if aim.length_squared()<.01:aim=actor.facing_direction.normalized()
	var best:=INF
	var out:Dictionary={}
	var cell:=Vector2i(floori(p.x/QUERY_CELL),floori(p.y/QUERY_CELL))
	for x in range(cell.x-2,cell.x+3):
		for y in range(cell.y-2,cell.y+3):
			for id in _brush_grid.get(Vector2i(x,y),[]):
				var gate:Dictionary=_gates[id]
				if int(gate.progress)>=CUTS_REQUIRED:continue
				var polygon:PackedVector2Array=gate.polygon
				var box:=JungleMassifs.bounds(polygon).grow(reach)
				if not box.has_point(p):continue
				var distance:=JungleMassifs.point_distance(p,polygon)
				if distance>reach:continue
				var center:Vector2=gate.center
				var dir:Vector2=(center-p).normalized()
				var score:=distance+(1.-aim.dot(dir))*26.+(0. if bool(gate.solid) else 5.)
				if score>=best:continue
				best=score
				out={"id":int(id),"point":center,"progress":int(gate.progress),"solid":bool(gate.solid)}
	return out

func try_clear(actor:PlayerEntity)->bool:
	if not actor.can_request_brush_clear():return false
	var selected:=_nearest_gate(actor,CLEAR_REACH)
	if selected.is_empty():return false
	var direction:Vector2=to_global(selected.point)-actor.global_position
	actor.begin_brush_action(direction,int(selected.id))
	return true

func apply_brush_cut(actor:PlayerEntity,id:int)->bool:
	if not is_instance_valid(actor) or actor.is_dead or actor.utility_tool_id!=PlayerEntity.DEFAULT_UTILITY_TOOL:return false
	if not _gates.has(id):return false
	var gate:Dictionary=_gates[id]
	if int(gate.progress)>=CUTS_REQUIRED:return false
	if JungleMassifs.point_distance(to_local(actor.global_position),gate.polygon)>CLEAR_REACH+12.:return false
	_set_progress(id,int(gate.progress)+1,actor)
	return true

func _set_progress(id:int,progress:int,actor:PlayerEntity=null)->void:
	if not _gates.has(id):return
	var gate:Dictionary=_gates[id]
	var previous:int=int(gate.progress)
	var next:=clampi(progress,0,CUTS_REQUIRED)
	if next<=previous:return
	gate.progress=next
	if next>=CUTS_REQUIRED:
		var body:StaticBody2D=gate.body
		if is_instance_valid(body):
			body.set_deferred("collision_layer",0)
			body.queue_free()
		var byte_index:=id>>3
		if byte_index>=_cleared_bits.size():_cleared_bits.resize(byte_index+1)
		_cleared_bits[byte_index]=int(_cleared_bits[byte_index])|(1<<(id&7))
	_gates[id]=gate
	gate_changed.emit(id,next,actor)

# Compact bitset: hundreds of individually removed shrubs fit in a small
# message. Duplicate or out-of-order snapshots can never regrow foliage.
func progress_packet()->PackedByteArray:return _cleared_bits

func apply_packet(packet:PackedByteArray)->void:
	for i in packet.size():
		var local:int=_cleared_bits[i] if i<_cleared_bits.size() else 0
		var fresh:int=int(packet[i])&~local
		if fresh==0:continue
		for bit in 8:
			if fresh&(1<<bit):_set_progress(i*8+bit,CUTS_REQUIRED)

func get_gate_progress(id:int)->int:
	return int(_gates[id].progress) if _gates.has(id) else 0

# Exact prior visibility radius, but query spatial buckets rather than
# scanning/writing the whole forest every player prompt tick.
func update_occlusion_visibility(origin:Vector2)->void:
	if _occluder_grid.is_empty():return
	var p:=to_local(origin)
	var lo:=Vector2i(floori((p.x-OCC_RADIUS)/OCC_CELL),floori((p.y-OCC_RADIUS)/OCC_CELL))
	var hi:=Vector2i(floori((p.x+OCC_RADIUS)/OCC_CELL),floori((p.y+OCC_RADIUS)/OCC_CELL))
	var next:Dictionary={}
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			for occ in _occluder_grid.get(Vector2i(x,y),[]):
				if not is_instance_valid(occ) or origin.distance_squared_to(occ.global_position)>=OCC_RADIUS*OCC_RADIUS:continue
				var id:int=occ.get_instance_id();next[id]=occ
				if not _visible_occluders.has(id):occ.visible=true
	for id in _visible_occluders:
		if not next.has(id):
			var old=_visible_occluders[id]
			if is_instance_valid(old):old.visible=false
	_visible_occluders=next

func _process(delta:float)->void:
	_prompt_timer-=delta
	if _prompt_timer>0. or not is_instance_valid(_prompt):return
	_prompt_timer=.12
	var nm:=get_node_or_null("/root/NetworkManager")
	var local_slot:int=nm.get_local_player_index() if nm and nm.is_network_active() else 1
	var actor:PlayerEntity=null
	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerEntity and p.player_index==local_slot and not p.is_dead:actor=p;break
	# Only occluders near the live camera/player can affect a directed
	# chest light. Culling is infrequent and does not alter static bodies.
	if actor:update_occlusion_visibility(actor.global_position)
	# Keep occlusion updates above independent of the interface. Only the
	# contextual label is suppressed while the local interface owns input.
	_prompt.hide()
	# Presentation only: do not advertise a low-priority action during
	# movement or another focused interaction, or outside its real reach.
	if not is_instance_valid(actor) or not actor.can_request_brush_clear() or actor.airlift_active:return
	if actor.carrying_cargo or actor.is_sprinting or actor.is_game_focus_held() or actor.is_healing or actor.is_fitting_backwear() or actor.stratagem_holding or actor.operation_grenade_selected or is_instance_valid(actor.network_mech):return
	var near:=_nearest_gate(actor,CLEAR_REACH)
	if near.is_empty():return
	_prompt.text="V · Расчистить заросли" if bool(near.solid) else "V · Срезать куст"
	_prompt.size=_prompt.get_combined_minimum_size()
	_prompt.position=Vector2(near.point)+Vector2(-_prompt.size.x*.5,-45.)
	var world:=get_parent().get_parent() if is_instance_valid(get_parent()) else null
	if is_instance_valid(world) and world.has_method("brush_prompt_obscured") and world.brush_prompt_obscured(_prompt.get_global_rect(),actor):return
	_prompt.show()
