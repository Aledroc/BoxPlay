extends Node2D
## Presentation ownership only. An ordinary CharacterBody2D fixture models
## a vehicle replica that has disappeared before the seat-release frame.
var failures:=0
func check(ok:bool,label:String)->void:
 print("VEHICLE_INPUT ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
 p.is_network_puppet=true;p.is_local_network_player=true
 add_child(p);p.set_physics_process(false)
 var hull:=CharacterBody2D.new();add_child(hull)
 p.set_network_mech(hull)
 check(p.input_locked and not p.visible,"mounted actor is hidden and input is owned by hull")
 # Normal dismount.
 p.set_network_mech(null)
 check(not p.input_locked and p.visible,"ordinary seat release restores visibility and input")
 p.set_network_mech(hull)
 hull.queue_free()
 await get_tree().process_frame
 await get_tree().process_frame
 p.set_network_mech(null)
 var baseline:=OS.get_cmdline_user_args().has("--baseline")
 print("VEHICLE_INPUT_STATE baseline=",baseline," input_locked=",p.input_locked," visible=",p.visible," hull_valid=",is_instance_valid(p.network_mech))
 if baseline:check(p.input_locked or not p.visible,"reproduced stale ownership after missing vehicle")
 else:
  check(not p.input_locked and p.visible and not is_instance_valid(p.network_mech),"lost vehicle still restores independent avatar")
  await get_tree().physics_frame
  check(not p.collision_shape.disabled,"collision restored on former rider")
  p.set_network_mech(null)
  check(not p.input_locked and p.visible,"repeat safe release")
 print("VEHICLE_INPUT_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
