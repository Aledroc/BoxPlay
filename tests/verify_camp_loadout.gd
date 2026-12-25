extends Node
## Existing UI, local preset and abstract training counts only.
const LOBBY_SCENE:=preload("res://world/lobby_world.tscn")
var failures:=0
func check(ok:bool,label:String)->void:
 print("CAMP_LOADOUT ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var lobby:=LOBBY_SCENE.instantiate() as LobbyWorld
 get_tree().root.add_child(lobby);get_tree().current_scene=lobby
 await get_tree().process_frame
 var nm:=get_node("/root/NetworkManager")
 var sd:=get_node("/root/SaveData")
 var p:=lobby._get_local_player()
 check(is_instance_valid(p),"actual local lobby avatar")
 var finite:=0
 for item in p.weapons:
  if item.max_ammo!=WeaponBase.INFINITE_AMMO or item.ammo!=WeaponBase.INFINITE_AMMO or (item.uses_magazines() and item.magazines_left!=-1):finite+=1
 check(finite==0,"all existing training inventory count sentinels")
 lobby._open_armory_screen();lobby._armory_screen.loadout_requested.emit()
 var screen:=lobby._loadout_screen
 check(screen.visible and screen.camp_mode and not screen._start_button.visible and not screen.is_ready and not nm.operation_preparing,"armory opens personal editor without deployment or READY")
 var chosen:="uzi"
 screen.set_weapon("primary",chosen)
 var available:Array[String]=screen._available_stratagem_ids
 for sid in available:
  screen.set_stratagem(0,sid)
  check(screen.current_stratagems[0]==sid,"existing independent select card "+sid)
 var chosen_card:=available[available.size()-1]
 screen._on_ready_pressed()
 check(not screen.visible and not screen.is_ready and not nm.operation_preparing,"Apply saves and closes instead of READY")
 check(sd.loadout_presets[sd.selected_loadout_preset].weapons[0]==chosen and sd.loadout_presets[sd.selected_loadout_preset].stratagems[0]==chosen_card,"saved local preset")
 check(WeaponData.resolve_id(p.active_weapon.weapon_id)==WeaponData.resolve_id(chosen),"own avatar selects applied existing primary")
 check(p.active_weapon.ammo==WeaponBase.INFINITE_AMMO and p.active_weapon.max_ammo==WeaponBase.INFINITE_AMMO,"applied lobby card retains training count")
 lobby._open_camp_loadout_screen()
 check(screen.current_weapons[0]==chosen and screen.current_stratagems[0]==chosen_card,"reopened personal preset keeps saved choices")
 screen.set_weapon("primary","shotgun");screen.close()
 lobby._open_camp_loadout_screen()
 check(screen.current_weapons[0]==chosen,"closing unsaved changes leaves saved preset")
 screen.close()
 print("CAMP_LOADOUT_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
