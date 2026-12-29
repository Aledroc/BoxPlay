extends Node2D
# Direct cosmetic surface marks; no actual combat or weapon simulation.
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
func run()->void:
	var actor:CreatureBase=load("res://entities/zombie.tscn").instantiate()
	add_child(actor);actor.set_physics_process(false);actor.visual_root.set_process(false)
	var rig:Node=actor.visual_root.get("_body_rig")
	rig._set_direction(1)
	var surface:Dictionary={}
	mark(rig,surface,"torso",Vector2(.23,.27))
	var first:int=surface.torso
	mark(rig,surface,"torso",Vector2(.26,.29))
	var second:int=surface.torso
	check((first&65535)==(second&65535) and second>>16==2 and surface.size()==1,"repeat deepens original spot; no reset or drift")
	mark(rig,surface,"torso",Vector2(.76,.70))
	var extra:int=surface["torso@1"]
	mark(rig,surface,"torso",Vector2(.25,.78))
	var third:int=surface["torso@2"]
	check(surface.torso==second and extra>>16==1 and third>>16==1 and surface.size()==3,"separate areas coexist")
	var bounded:=true
	for i in 20:
		mark(rig,surface,"torso",Vector2(.72,.22),i%2==0)
		bounded=bounded and surface.size()==3 and (int(surface.torso)&65535)==(second&65535) and (int(surface["torso@1"])&65535)==(extra&65535) and (int(surface["torso@2"])&65535)==(third&65535)
	var before:=surface.duplicate()
	for d in 8:
		rig._set_direction(d)
		bounded=bounded and rig.trauma==before
		var art:Sprite2D=rig.get_part("torso")
		var one:Vector4=art.get_instance_shader_parameter("wound")
		var two:Vector4=art.get_instance_shader_parameter("wound_extra_1")
		var three:Vector4=art.get_instance_shader_parameter("wound_extra_2")
		bounded=bounded and one.z>=2. and two.z>=1. and three.z>=1.
		bounded=bounded and is_equal_approx(one.x,float(int(surface.torso)&255)/255.) and is_equal_approx(two.x,float(int(surface["torso@1"])&255)/255.)
	check(bounded,"bounded persistent state through all eight facings and repeated updates")
	print("SURFACE_PERSISTENCE_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
