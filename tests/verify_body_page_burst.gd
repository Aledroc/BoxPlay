extends Node2D
const CACHE:=preload("res://assets/characters/painted_surface_cache.gd")
const ZOMBIE:=preload("res://entities/zombie.tscn")
var failures:=0
func _ready()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("BODY_PAGE_BURST ",label," ok=",ok)
	if not ok:failures+=1
func run()->void:
	seed(154)
	var arena:=Node2D.new();add_child(arena)
	var arts:Array[Sprite2D]=[]
	var data:Array[PackedByteArray]=[]
	for i in 200:
		var actor:=ZOMBIE.instantiate() as ZombieEntity
		actor.position=Vector2(190+(i%20)*45,115+int(i/20)*48)
		arena.add_child(actor);actor.set_physics_process(false);actor.visual_root.set_process(false)
		var rig:Node=actor.visual_root._body_rig
		for part in ["head","torso","forearm_left"]:
			arts.append(rig.get_part(part))
			# Native surface lattice, independent data including older marks.
			var first:=CACHE.stamp(PackedByteArray(),Vector2(.23,.27),false,Vector2.ONE,1,1)
			data.append(CACHE.stamp(first,Vector2(.61,.70),i%3==0,Vector2.ONE,2,2))
	var start:=Time.get_ticks_usec()
	var prev:=CACHE.upload_count
	for i in arts.size():CACHE.assign(arts[i],data[i])
	CACHE._flush()
	var elapsed:=Time.get_ticks_usec()-start
	var uploads:=CACHE.upload_count-prev
	var exact:=true
	var images:Array[Image]=[]
	for i in CACHE._pages.size():images.append(CACHE._texture.get_layer_data(i))
	var digest:=PackedByteArray()
	for i in arts.size():
		var art:=arts[i]
		var record:Dictionary=CACHE._slots[art.get_instance_id()]
		var slot:int=record.slot
		var page:=int(slot/CACHE.PER_PAGE)
		var tile:=slot%CACHE.PER_PAGE
		var pos:=Vector2i(tile%CACHE.TILES,int(tile/CACHE.TILES))*CACHE.SIZE
		var actual:=images[page].get_region(Rect2i(pos,Vector2i(CACHE.SIZE,CACHE.SIZE))).get_data()
		if actual!=data[i] or record.bytes!=data[i] or int(art.get_instance_shader_parameter("surface_slot"))!=slot:exact=false
		digest.append_array(actual)
	check(exact and arts.size()==600,"600 native sprite masks preserve exact GPU RGBA data and correct slot")
	var prev_upload:=CACHE.upload_count
	for i in arts.size():CACHE.assign(arts[i],data[i])
	CACHE._flush()
	check(CACHE.upload_count==prev_upload,"identical cached surface does not upload again")
	print("BODY_PAGE_BURST_PROFILE us=",elapsed," uploads=",uploads," pages=",images.size()," masks=",arts.size()," digest=",digest.hex_encode().sha256_text())
	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	check(CACHE._slots.is_empty(),"scene teardown releases every sprite slot")
	print("BODY_PAGE_BURST_RESULT failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
