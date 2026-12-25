extends Node
## Actual game armory, not a mockup. Verify profile level, existing art and
## compact layout while changing tabs on the production control.
var errs:=0
func check(ok:bool,msg:String)->void:
 print("PASS " if ok else "FAIL ",msg)
 if not ok:errs+=1
func _ready()->void:
 var sd:=get_node("/root/SaveData");var previous:Dictionary=sd.progress.duplicate(true)
 sd.progress["upgrades"]={};sd.progress["rank"]=12
 var lobby=load("res://world/lobby_world.tscn").instantiate();add_child(lobby)
 await get_tree().process_frame
 lobby._open_armory_screen()
 var ui:ArmoryScreen=lobby._armory_screen;ui.select_item("m14")
 await get_tree().process_frame
 check(ui._weapon_preview.visible and ui._weapon_preview_icon.texture!=null and "СРЕДНЕЕ" in ui._weapon_preview_class.text,"base existing art + actual medium game class")
 sd.progress["upgrades"]={UpgradeManager.storage_key("m14","weapon"):2};ui.select_item("m14")
 await get_tree().process_frame
 check("ТЯЖЁЛОЕ" in ui._weapon_preview_class.text,"actual installed game upgrade changes displayed grade")
 var displayed:=ui._weapon_preview_stats.text
 var w:=MissionWorld._make_weapon("m14");UpgradeManager.apply_to_weapon(w,2)
 check(str(w.max_ammo) in displayed and str(w.mag_size) in displayed,"actual upgraded runtime magazine and reserve")
 w.free()
 var all_art:=true
 for id in WeaponData.get_all_ids():
  ui.select_item(id)
  if ui._weapon_preview_icon.texture==null:all_art=false
 check(all_art,"existing separate art present for all 24 catalogued game items")
 ui.select_item("m14");await get_tree().process_frame
 check(ui.get_viewport_rect().encloses(ui._panel.get_global_rect()),"real panel within viewport "+str(ui._panel.get_global_rect()))
 if OS.get_cmdline_user_args().has("--capture"):
  for i in 3:await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/armory-profile-preview.png")
 ui.select_tab("stratagem");await get_tree().process_frame
 check(not ui._weapon_preview.visible,"other tab does not retain irrelevant preview")
 sd.progress=previous
 print("ARMORY_PROFILE_RESULT failures=",errs);get_tree().quit(0 if errs==0 else 1)
