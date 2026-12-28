extends Sprite2D
## Presentation only. Hide the canvas smoothly for the local viewer,
## leaving the physical ward, its cots and documents visible.
var mission:Node
var fade_radius:=178.
func _process(delta:float)->void:
 if not is_instance_valid(mission):return
 var p:PlayerEntity=mission._get_local_player()
 var near:=is_instance_valid(p) and p.global_position.distance_to(global_position)<fade_radius
 var alpha:=0. if near else 1.
 modulate.a=move_toward(modulate.a,alpha,delta*5.)
