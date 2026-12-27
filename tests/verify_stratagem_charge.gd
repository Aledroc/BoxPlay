extends Node
## Arcade marker UI, not an actual weapon operation.
var failures:=0
func check(ok:bool,label:String)->void:
 print("MARKER_CHARGE ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;add_child(w);w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:PlayerEntity=w.players[0];p.set_physics_process(false);p.input_locked=false
 var c:=w.stratagem_controller;c.armed_stratagem_id="resupply"
 var left:=InputEventMouseButton.new();left.button_index=MOUSE_BUTTON_LEFT;left.pressed=true
 var right:=InputEventMouseButton.new();right.button_index=MOUSE_BUTTON_RIGHT;right.pressed=true
 var pointer:=p.global_position+Vector2(1000,0)
 w._unhandled_input(left)
 var start:=p.global_position.distance_to(w._stratagem_charge_destination(p,pointer))
 w._update_game_throw_preview(p,.5)
 var mid:=p.global_position.distance_to(w._stratagem_charge_destination(p,pointer))
 w._update_game_throw_preview(p,2.)
 var full:=p.global_position.distance_to(w._stratagem_charge_destination(p,pointer))
 check(c.active_beacons.is_empty() and w._game_throw_preview.visible and start<mid and mid<full and full<=280.1,"hold previews longer arcade path, no beacon or cooldown")
 w._unhandled_input(right)
 check(c.active_beacons.is_empty() and c.armed_stratagem_id.is_empty() and not w._game_throw_preview.visible,"cancel hides path and uses nothing")
 c.armed_stratagem_id="resupply";w._unhandled_input(left);w._update_game_throw_preview(p,.45)
 var expected:=w._stratagem_charge_destination(p,pointer)
 var ok:=w._release_stratagem_charge(p,pointer)
 check(ok and c.active_beacons.size()==1 and Vector2(c.active_beacons[0].pos).is_equal_approx(expected) and c.armed_stratagem_id.is_empty() and not w._game_throw_preview.visible,"release creates exactly one confirmed marker at preview endpoint")
 print("MARKER_CHARGE_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
