extends Node
var failures:=0
func ck(ok:bool,label:String)->void:
 print("CAMP_ITEM ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var sd:=get_node("/root/SaveData")
 var old:Dictionary=sd.progress.duplicate(true);var old_path:String=sd.SAVE_PATH
 sd.SAVE_PATH="user://camp_item_scene_test.cfg";sd.progress=sd._default_progress()
 sd.progress.xp=int(ProgressionData.get_rank_entry(12).xp_required)
 var lobby:=load("res://world/lobby_world.tscn").instantiate() as LobbyWorld
 get_tree().root.add_child(lobby);get_tree().current_scene=lobby
 await get_tree().process_frame
 var p:=lobby._get_local_player()
 for id in ["uzi","m3_grease_gun","ithaca_37"]:
  lobby._open_camp_loadout_screen()
  var screen:=lobby._loadout_screen
  screen.set_weapon("primary",id);screen._on_ready_pressed()
  await get_tree().process_frame
  var item:=p.active_weapon
  var selected:bool=is_instance_valid(item) and item.weapon_id==id and not p.input_locked
  if not selected:ck(false,id+" actual selection and controls");continue
  # The game scene may be an empty PackedScene after a cyclic preload.
  # Recover the digital resource, not a different player's item.
  item.projectile_scene=PackedScene.new()
  var valid_scene:bool=item._ensure_game_action_scene()
  var ok:bool=valid_scene and item.projectile_scene.can_instantiate() and p.fire_active_weapon()
  ck(ok,id+" active game item after Apply with recovered scene")
 # Explicitly release the real lobby and its ENet session before exit.
 # Without this teardown, the headless process can linger after PASS.
 get_tree().current_scene=null
 lobby.queue_free()
 await get_tree().process_frame
 get_node("/root/NetworkManager").disconnect_network()
 sd.progress=old;sd.SAVE_PATH=old_path
 print("CAMP_ITEM_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
