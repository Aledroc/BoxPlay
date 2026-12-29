extends Node
const Finish=preload("res://scripts/gear_finish_art.gd")
var failures:=0
func ck(ok:bool,msg:String)->void:
 print("FINISH_ART ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var sd:=get_node("/root/SaveData")
 var prev:Dictionary=sd.progress.duplicate(true);var old_path:String=sd.SAVE_PATH
 sd.SAVE_PATH="user://gear_finish_art_test.cfg";sd.progress=sd._default_progress();sd.progress.rank=12
 var id:="ithaca_37";var key:=Finish.storage_key(id)
 var ui:ArmoryScreen=load("res://ui/armory_screen.tscn").instantiate()
 add_child(ui);ui.open_screen();ui.select_item(id)
 await get_tree().process_frame
 var picker:OptionButton=ui._finish_selector
 var all_locked:=true
 for i in range(1,picker.item_count):all_locked=all_locked and picker.is_item_disabled(i)
 var initially_locked:=picker.item_count==10 and picker.selected==0 and all_locked and not Finish.select(id,"a1",false)
 # Controlled progression state for presentation tests only; actual tier
 # unlocks are read from the existing profile, not invented by the picker.
 sd.set_upgrade_branch(key,"a",false);sd.set_upgrade_level(key,2,false)
 ui.select_item(id);await get_tree().process_frame
 var wanted:=-1;var allowed:=true
 for i in picker.item_count:
  var choice:=str(picker.get_item_metadata(i))
  if choice=="a2":wanted=i
  allowed=allowed and picker.is_item_disabled(i)==(choice not in ["base","a1","a2"])
 var stored_ok:=false
 if wanted>=0:
  picker.select(wanted);ui._on_finish_selected(wanted)
  stored_ok=sd.get_gear_finish(key)=="a2" and Finish.selected("shotgun")=="a2" and ui._weapon_preview_icon.texture.resource_path.ends_with("ithaca_37_a2.png") and Finish.selected_texture(id)==Finish.selected_texture(id)
 ck(initially_locked and allowed and stored_ok and not Finish.select(id,"b1",false),"actual armory picker honors existing branch tiers, alias and cached illustrated selection")
 # Persist in an isolated profile file, reload; reset invalidates selection.
 var saved:bool=sd.save_data()
 sd.progress=sd._default_progress()
 var loaded:bool=sd.load_data()
 var reload_ok:bool=loaded and Finish.selected(id)=="a2" and sd.get_gear_finish(key)=="a2"
 sd.set_upgrade_branch(key,"",false);sd.set_upgrade_level(key,0,false)
 ui.select_item(id);await get_tree().process_frame
 var reset_ok:bool=Finish.selected(id)=="base" and sd.get_gear_finish(key)=="base" and ui._finish_selector.selected==0
 ui.select_tab("archive");await get_tree().process_frame
 ck(saved and reload_ok and reset_ok and not ui._weapon_preview.visible,"isolated profile save/reload and reset return to standard art")
 # Exact RGBA alpha from native source, entire image and transparent padding.
 var count:=0;var exact:=true
 for canonical in Finish.SUPPORTED.keys():
  var src:Texture2D=load("res://assets/weapons/held_hd/%s.png"%canonical)
  var a:=src.get_image();if a.is_compressed():a.decompress()
  a.convert(Image.FORMAT_RGBA8)
  var origin:=a.get_data()
  for finish in Finish.choices(canonical):
   if finish=="base":continue
   var tex:=Finish.texture_for(canonical,finish)
   if tex==null:exact=false;continue
   var b:=tex.get_image();if b.is_compressed():b.decompress()
   b.convert(Image.FORMAT_RGBA8)
   var altered:=b.get_data()
   exact=exact and a.get_size()==b.get_size() and a.get_used_rect()==b.get_used_rect() and origin.size()==altered.size()
   if origin.size()!=altered.size():continue
   for i in range(3,origin.size(),4):
    if origin[i]!=altered[i]:exact=false;break
   count+=1
 ck(count==30 and exact,"all 30 decorative illustrations retain exact source canvas and alpha silhouettes")
 sd.progress=prev;sd.SAVE_PATH=old_path
 ui.queue_free();await get_tree().process_frame
 print("FINISH_ART_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
