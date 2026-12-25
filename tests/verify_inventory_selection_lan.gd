extends Node
## Real ENet selection/cancellation only. Existing confirmation action is
## deliberately not exercised; no item is consumed or used.
const PORT:=18002
var nm:Node
var world:MissionWorld
var host:=true
var t0:=0
var step:=0
var failures:=0
var count:=0
var slot:=0
func check(ok:bool,label:String)->void:
 print("G_SELECTION_LAN ", "host" if host else "client"," ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager")
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func g()->void:
 var key:=InputEventKey.new();key.keycode=KEY_G;key.physical_keycode=KEY_G;key.pressed=true
 world._unhandled_input(key)
func _process(_delta:float)->void:
 if step==5:return
 if Time.get_ticks_msec()-t0>90000:push_error("inventory selection LAN timeout "+str(step));get_tree().quit(1);return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.operation_loadouts={1:["shotgun","pistol","grenade"],2:["shotgun","pistol","grenade"]};nm.operation_ready={1:true,2:true};nm.operation_preparing=true
  nm.start_operation(777,1,nm.operation_loadouts)
 if not is_instance_valid(world):
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  world.set_process(false);world._end_intro();world.phase="station"
  var actor:=world._get_player_by_index(2)
  count=actor.operation_grenade.ammo;slot=actor.operation_selected_slot
  if host:
   for node in world.entities.get_children():
    if node is CreatureBase and not node is PlayerEntity:node.set_physics_process(false);node.set_process(false)
  else:step=1;g()
 var p:=world._get_player_by_index(2)
 if not is_instance_valid(p):return
 if host:
  if step==1 and p.operation_selection_seq>=1:
   check(p.operation_grenade_selected and p.operation_grenade.ammo==count and p.operation_selected_slot==slot,"first reliable G selection no inventory use")
   step=2
  elif step==2 and p.operation_selection_seq>=2:
   check(not p.operation_grenade_selected and p.operation_grenade.ammo==count,"reliable G cancellation")
   step=3
  elif step==3 and p.operation_selection_seq>=3:
   check(p.operation_grenade_selected and p.operation_grenade.ammo==count,"reselections remain non-consuming")
   step=4
  elif step==4 and p.operation_selection_seq>=4:
   check(not p.operation_grenade_selected and p.operation_grenade.ammo==count and p.operation_selected_slot==slot,"mouse cancellation acknowledged")
   step=5
   await get_tree().create_timer(.7).timeout
   finish()
 else:
  if step==1 and p.operation_selection_seq==1 and not p.operation_selection_pending:
   check(p.operation_grenade_selected and p.operation_grenade.ammo==count and p.operation_selected_slot==slot,"local selection confirmed, unchanged actual card")
   step=2;g()
  elif step==2 and p.operation_selection_seq==2 and not p.operation_selection_pending:
   check(not p.operation_grenade_selected and p.operation_grenade.ammo==count,"local cancellation confirmed")
   step=3;g()
  elif step==3 and p.operation_selection_seq==3 and not p.operation_selection_pending:
   check(p.operation_grenade_selected and p.operation_grenade.ammo==count,"local re-selection confirmed")
   step=4
   var right:=InputEventMouseButton.new();right.button_index=MOUSE_BUTTON_RIGHT;right.pressed=true
   world._unhandled_input(right)
  elif step==4 and p.operation_selection_seq==4 and not p.operation_selection_pending:
   check(not p.operation_grenade_selected and p.operation_grenade.ammo==count and p.operation_selected_slot==slot,"local mouse cancellation and same count")
   step=5;await get_tree().create_timer(.3).timeout;finish()
func finish()->void:
 print("G_SELECTION_LAN_RESULT host=",host," failures=",failures)
 get_tree().quit(1 if failures else 0)
