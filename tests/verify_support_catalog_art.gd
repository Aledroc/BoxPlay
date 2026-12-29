extends Node
const Prep=preload("res://scripts/squad_preparation.gd")
const FieldArt=preload("res://assets/stratagems/visuals/field_art.gd")
const BOOSTS=["link_route","buddy_med","crew_logistics","recovery_team","crew_vehicle","shared_focus"]
var failures:=0
func check(ok:bool,msg:String)->void:
 print("SUPPORT_ART ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func frames()->void:
 for i in 4:await get_tree().process_frame
func run()->void:
 var sd:=get_node("/root/SaveData")
 var old:Dictionary=sd.progress.duplicate(true)
 sd.progress=sd._default_progress();sd.progress.xp=int(ProgressionData.get_rank_entry(12).xp_required)
 var ui:=load("res://ui/loadout_screen.tscn").instantiate() as LoadoutScreen
 add_child(ui);ui.open_loadout({1:{"name":"QA","rank":12,"ready":false}},1)
 await frames();ui._open_stratagem(0);await frames()
 var digests:Dictionary={}
 for id in StratagemData.FIELD_EQUIPMENT_IDS:
  var tex:=StratagemData.load_icon(id)
  var prop:=StratagemData.load_field_art(id)
  var image:=tex.get_image() if tex else null
  var field_ok:=prop!=null and prop.resource_path.ends_with("/"+id+".svg") and not prop.resource_path.contains("/catalog/") and FieldArt.cargo_texture(id)==prop
  check(image!=null and image.get_size()==Vector2i(128,128) and image.get_pixel(64,64).a>.99 and field_ok and tex!=prop,"separate native 128px symbol and field drawing: "+id)
  if image:digests[hash(image.get_data())]=true
  var row_found:=false
  for row in ui._drawer_list.get_children():
   if row is Button and row.icon==tex:row_found=true;break
  ui.set_stratagem(0,id)
  ui._inspect(id);await frames()
  check(row_found and ui._cards[0].stratagems[0].icon.texture==tex and ui._strategy_preview._head==prop,"actual catalogue row, slot and separate illustrative preview: "+id)
 check(digests.size()==15,"all symbols distinct")
 ui._open_support();await frames()
 for id in BOOSTS:
  var tex:=Prep.icon(id);var found:=false
  for row in ui._drawer_list.get_children():
   if row is Button and row.icon==tex:found=true;break
  ui._inspect(id);await frames()
  var img:=tex.get_image() if tex else null
  var b:=img.get_used_rect() if img else Rect2i()
  check(found and ui._drawer_icon.texture==tex and ui._drawer_icon.stretch_mode==TextureRect.STRETCH_KEEP_ASPECT_CENTERED and img!=null and b.position.x>0 and b.position.y>0 and b.end.x<img.get_width() and b.end.y<img.get_height(),"actual booster row and uncut preview: "+id)
 sd.progress=old
 print("SUPPORT_ART_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
