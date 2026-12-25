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
 print("G_SELECTION_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
