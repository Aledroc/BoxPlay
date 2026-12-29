extends Node2D
# Direct cosmetic texture updates only; no combat or weapon simulation.
const CACHE:=preload("res://assets/characters/painted_surface_cache.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	print("SURFACE_PERSISTENCE ",msg," ok=",ok)
	if not ok:failures+=1
func _ready()->void:run.call_deferred()
func mark(rig:Node,state:Dictionary,part:String,uv:Vector2,deep:=false)->void:
	var art:Sprite2D=rig.get_part(part)
	var rect:=art.get_rect()
	rig.record_hit(state,part,art.to_global(rect.position+rect.size*uv),deep,0.)
	rig.apply_trauma(state,false,Vector2.ZERO)
func count_pixels(data:PackedByteArray)->int:
	var count:=0
	for i in range(3,data.size(),4):
		if data[i]>0:count+=1
	return count
func run()->void:
	var actor:CreatureBase=load("res://entities/zombie.tscn").instantiate()
	add_child(actor);actor.set_physics_process(false);actor.visual_root.set_process(false)
	var rig:Node=actor.visual_root.get("_body_rig")
	rig._set_direction(1)
	var surface:Dictionary={}
	mark(rig,surface,"torso",Vector2(.23,.27))
	var first:PackedByteArray=surface["torso@mask"].duplicate()
	mark(rig,surface,"torso",Vector2(.26,.29))
	var second:PackedByteArray=surface["torso@mask"]
	var first_kept:=true
	for i in range(3,first.size(),4):first_kept=first_kept and second[i]>=first[i]
	check(first.size()==CACHE.STRIDE and count_pixels(second)>=count_pixels(first) and first_kept and int(surface.torso)>>16==2,"repeat deepens pixels, old surface retained")
	# Nine spaced new locations, far above old three-mark count, never
	# erase any old pixel; the dictionary stays one fixed field per part.
	var growing:=true
	var old:=second.duplicate()
	for uv in [Vector2(.80,.20),Vector2(.49,.25),Vector2(.18,.48),Vector2(.49,.52),Vector2(.81,.52),Vector2(.18,.81),Vector2(.49,.82),Vector2(.81,.82),Vector2(.62,.67)]:
		mark(rig,surface,"torso",uv)
		var fresh:PackedByteArray=surface["torso@mask"]
		for i in range(3,old.size(),4):growing=growing and fresh[i]>=old[i]
		old=fresh.duplicate()
	check(growing and count_pixels(old)>count_pixels(second) and surface.size()==2,"many locations accumulate in one fixed field without evicting any")
	await get_tree().process_frame
	await get_tree().process_frame
	var before:=old.duplicate()
	var uploads:=CACHE.upload_count
	var art:Sprite2D=rig.get_part("torso")
	var slot:int=art.get_instance_shader_parameter("surface_slot")
	var stable:=slot>=0
	for dir in 8:
		rig._set_direction(dir)
		stable=stable and rig.trauma["torso@mask"]==before and art.get_instance_shader_parameter("surface_slot")==slot
		await get_tree().process_frame
	var copy:=Sprite2D.new();copy.material=art.material;add_child(copy)
	CACHE.transfer(art,copy)
	stable=stable and CACHE._slots[copy.get_instance_id()].bytes==before
	stable=stable and CACHE.upload_count==uploads
	var extras:Array[Sprite2D]=[]
	for i in 67:
		var extra:=Sprite2D.new();extra.material=art.material;add_child(extra)
		CACHE.assign(extra,before);extras.append(extra)
	var page_ok:bool=CACHE._pages.size()>=2 and CACHE._slots[art.get_instance_id()].bytes==before
	var released:=int(CACHE._slots[extras[0].get_instance_id()].slot)
	extras[0].queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var replacement:=Sprite2D.new();replacement.material=art.material;add_child(replacement)
	CACHE.assign(replacement,before)
	page_ok=page_ok and int(CACHE._slots[replacement.get_instance_id()].slot)==released
	check(stable and page_ok,"direction changes cause no old uploads; detach, page growth and reuse retain pixels")
	print("SURFACE_PERSISTENCE_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
