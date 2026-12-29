extends Node
const PREP=preload("res://scripts/squad_preparation.gd")
var failures:=0
func ck(ok:bool,msg:String)->void:
 print("SLOT_REVIEW ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var eligible:=StratagemData.unlocked_selectable(25)
 var ids:=StratagemData.RETIRED_FIELD_IDS
 ck(ids.all(func(id):return id not in eligible and id not in UpgradeManager.get_stratagem_ids() and StratagemData.STRATAGEMS.has(id)),"six rejected items hidden but preserved")
 var normalized:=StratagemData.normalize_selection(["pack_courier","pack_supply","field_lantern","field_stretcher"],25)
 ck(normalized.size()==4 and normalized[1]=="pack_supply" and normalized[3]=="field_stretcher" and normalized.all(func(id):return id in eligible),"stale presets fall back without losing valid picks")
 ck(not PREP.unlocked_at_rank("link_route",25) and not PREP.unlocked_at_rank("crew_vehicle",25) and PREP.unlocked_at_rank("shared_focus",12),"retired boosters excluded, approved available")
 var view:=StratagemPreview.new();add_child(view);view.size=Vector2(420,230)
 for id in StratagemPreview.FIELD_ACTION_PREVIEWS:
  view.select_item(id)
  for t in [.1,1.3,2.4,4.2]:
   view.elapsed=t;view.queue_redraw();await get_tree().process_frame
  ck(view._head!=null and view.item_id==id,"native action preview "+id)
  if id=="field_stasis":ck(view._head.get_width()==320 and StratagemData.load_icon(id).get_width()==128 and StratagemData.get_lore(id).contains("контакте"),"separate native wire sprite and catalogue icon")
 view.select_item("resupply")
 for t in [.1,1.3,2.4,3.3,4.2]:
  view.elapsed=t;view.queue_redraw();await get_tree().process_frame
 ck(view.item_id=="resupply" and StratagemData.get_lore("resupply").contains("Alt+E") and int(UpgradeManager.get_stratagem_modifiers("resupply",2,"a").resupply_bonus)==2 and int(UpgradeManager.get_stratagem_modifiers("resupply",2,"b").resupply_bonus)==1,"shared delivery presentation and both branch descriptions")
 print("SLOT_REVIEW_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
