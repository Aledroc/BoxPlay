extends Node2D
## Only the independent G card state, no confirmation/use is exercised.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func check(ok:bool,label:String)->void:
 print("G_SELECTION ",label," ok=",ok)
 if not ok:failures+=1
func press_g(world:MissionWorld)->void:
 var key:=InputEventKey.new();key.keycode=KEY_G;key.physical_keycode=KEY_G;key.pressed=true
 world._unhandled_input(key)
func _ready()->void:call_deferred("run")
func run()->void:
 var world:=SCENE.instantiate() as MissionWorld
 world.mission_seed=777;world.difficulty_index=1;world.strict_operation_slots=true
 add_child(world);world.set_process(false);world._end_intro();world.phase="station"
 var p:=world._get_local_player()
 var count:=p.operation_grenade.ammo
 var slot:=p.operation_selected_slot
 press_g(world)
 check(p.operation_grenade_selected and p.operation_grenade.ammo==count and p.operation_selected_slot==slot,"G chooses the separate card without consumption or replacing main card")
 press_g(world)
 check(not p.operation_grenade_selected and p.operation_grenade.ammo==count,"second G cancels")
 press_g(world)
 var right:=InputEventMouseButton.new();right.button_index=MOUSE_BUTTON_RIGHT;right.pressed=true
 world._unhandled_input(right)
 check(not p.operation_grenade_selected and p.operation_grenade.ammo==count,"right click cancels without use")
 press_g(world)
 var other:=InputEventKey.new();other.keycode=KEY_2;other.pressed=true
 world._unhandled_input(other)
 check(not p.operation_grenade_selected and p.operation_grenade.ammo==count,"other slot cancels independent selection")
 p.carrying_cargo=true
 press_g(world)
 check(not p.operation_grenade_selected and p.operation_grenade.ammo==count,"cargo interaction keeps priority")
 p.carrying_cargo=false;p.map_open=true
 press_g(world)
 check(not p.operation_grenade_selected and p.operation_grenade.ammo==count,"map prevents selection")
 p.map_open=false
 p.operation_grenade_selected=true;p.operation_selection_seq=8;p.operation_selection_pending=true
 p.acknowledge_operation_selection(7,false)
 check(p.operation_grenade_selected and p.operation_selection_pending,"old confirmation does not undo new selection")
 p.acknowledge_operation_selection(8,true)
 check(p.operation_grenade_selected and not p.operation_selection_pending and p.operation_grenade.ammo==count,"current confirmation only acknowledges UI state")
 # The actual mission input route: press holds, release consumes, RMB cancels.
 var left:=InputEventMouseButton.new();left.button_index=MOUSE_BUTTON_LEFT;left.pressed=true
 world._unhandled_input(left)
 check(p.game_throw_charging and p.operation_grenade.ammo==count,"left press begins charge without consumption")
 var far:=p.global_position+Vector2(1000.,0.)
 var near_distance:=p.global_position.distance_to(p.game_throw_destination(far))
 world._update_game_throw_preview(p,.5)
 check(is_instance_valid(world._game_throw_preview) and world._game_throw_preview.visible,"charge creates visible arcade preview")
 var mid_distance:=p.global_position.distance_to(p.game_throw_destination(far))
 p.advance_game_throw_charge(2.)
 var full_distance:=p.global_position.distance_to(p.game_throw_destination(far))
 check(near_distance<mid_distance and mid_distance<full_distance and full_distance<=p.operation_grenade.range_px+.01,"hold meter increases distance within game range")
 world._unhandled_input(right)
 check(not p.game_throw_charging and p.operation_grenade.ammo==count and not world._game_throw_preview.visible,"cancel charge hides preview without consuming item")
 press_g(world);world._unhandled_input(left);p.advance_game_throw_charge(.5)
 left=InputEventMouseButton.new();left.button_index=MOUSE_BUTTON_LEFT;left.pressed=false
 world._unhandled_input(left)
 check(not p.game_throw_charging and not p.operation_grenade_selected and p.operation_grenade.ammo==count-1,"release consumes exactly one item")
 print("G_SELECTION_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
