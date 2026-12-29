extends Node
const FIELD_ART=preload("res://assets/stratagems/visuals/field_art.gd")
const PREP=preload("res://scripts/squad_preparation.gd")
var failures:=0
func ck(ok:bool,msg:String)->void:
 print("SLOT_REVIEW ",msg," ok=",ok)
 if not ok:failures+=1
var output_dir:=OS.get_environment("BL_CATALOG_QA_OUT")
var captures:Array=[]
var exported:Dictionary={}
func visit_sprites(n:Node,parent_z:int,rows:Array,bounds:Rect2)->bool:
 var z:=parent_z
 if n is CanvasItem:z=parent_z+n.z_index if n.z_as_relative else n.z_index
 var ok:=true
 if n is Sprite2D and n.is_visible_in_tree() and is_instance_valid(n.texture):
  var im:Image=n.texture.get_image()
  if im and not im.is_empty():
   var rect:Rect2=n.get_rect();var used:=im.get_used_rect();var t:Transform2D=n.global_transform
   if used.has_area():
    var f:=Vector2(im.get_size());var u0:=Vector2(used.position)/f;var u1:=Vector2(used.end)/f
    if n.flip_h:var left:=u0.x;u0.x=1.-u1.x;u1.x=1.-left
    if n.flip_v:var top:=u0.y;u0.y=1.-u1.y;u1.y=1.-top
    for point in [u0,Vector2(u1.x,u0.y),u1,Vector2(u0.x,u1.y)]:
     if not bounds.has_point(t*(rect.position+rect.size*point)):ok=false
    if not output_dir.is_empty():
     var key:=str(n.texture.get_instance_id())
     if not exported.has(key):
      if im.is_compressed():im.decompress()
      im.save_png(output_dir+"/"+key+".png");exported[key]=true
     rows.append({"path":key+".png","z":z,"order":rows.size(),"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"x":[t.x.x,t.x.y],"y":[t.y.x,t.y.y],"origin":[t.origin.x,t.origin.y],"flip_h":n.flip_h,"flip_v":n.flip_v})
 for child in n.get_children():ok=visit_sprites(child,z,rows,bounds) and ok
 return ok
func _ready()->void:run.call_deferred()
func run()->void:
 if not output_dir.is_empty():DirAccess.make_dir_recursive_absolute(output_dir)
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
  if id in StratagemPreview.NATIVE_PACK_IDS:
   ck(is_instance_valid(view._native_owner) and view._native_owner.is_configured() and view._native_wear.current==id and view._native_wear.texture.atlas==view._native_wear.PACKS[id] and view._native_wear.rendered_direction==7 and view._native_wear.straps.texture.atlas==view._native_wear.PACKS[id],"preview uses the actual fitted body and straps: "+id)
   view.elapsed=3.1;view._update_native_pack_pose(.033)
   var rows:Array=[];ck(visit_sprites(view._native_stage,0,rows,Rect2(Vector2(-1,-1),view.size-Vector2(-1,27))),"all visible native pose pieces fit preview "+id)
   if not output_dir.is_empty():captures.append({"id":id,"rows":rows})
  if id=="field_stasis":ck(view._head.get_width()==320 and StratagemData.load_icon(id).get_width()==128 and StratagemData.get_lore(id).contains("контакте"),"separate native wire sprite and catalogue icon")
 # Compare the complete cargo to the old single-layer atlas. The newly
 # opaque pixels prove the missing rear cabin / chassis are restored.
 var jeep:=FIELD_ART.cargo_texture("jeep_m151")
 var medical:=FIELD_ART.cargo_texture("transport_evacuator")
 var front:Image=load("res://assets/missions/jeep.svg").get_image().get_region(Rect2i(0,288,288,288))
 var full:=jeep.get_image()
 var extra:=0
 for y in range(288):
  for x in range(288):
   if front.get_pixel(x,y).a<.2 and full.get_pixel(x,y).a>.8:extra+=1
 ck(extra>2000 and jeep.resource_path.ends_with("jeep_delivery.svg") and medical.get_width()==288 and StratagemPreview.MEDICAL_OCCUPIED.get_width()==288,"whole vehicle payload retains native chassis and cabin")
 # Minimum card size: same scene and footer dimensions as other cards.
 view.size=Vector2(300,170)
 for id in StratagemPreview.FIELD_ACTION_PREVIEWS:
  view.select_item(id)
  view.elapsed=3.1;view._update_native_pack_pose(.033);view.queue_redraw();await get_tree().process_frame
  if id in StratagemPreview.NATIVE_PACK_IDS:
   ck(visit_sprites(view._native_stage,0,[],Rect2(Vector2(-1,-1),view.size-Vector2(-1,27))),"compact card fits "+id)
 view.size=Vector2(420,230)
 view.select_item("resupply")
 for t in [.1,1.3,2.4,3.3,4.2]:
  view.elapsed=t;view.queue_redraw();await get_tree().process_frame
 ck(view.item_id=="resupply" and StratagemData.get_icon_path("resupply").ends_with("catalog/resupply.svg") and StratagemData.get_lore("resupply").contains("Alt+E") and int(UpgradeManager.get_stratagem_modifiers("resupply",2,"a").resupply_bonus)==2 and int(UpgradeManager.get_stratagem_modifiers("resupply",2,"b").resupply_bonus)==1,"shared delivery presentation and both branch descriptions")
 if not output_dir.is_empty():
  var f:=FileAccess.open(output_dir+"/native_poses.json",FileAccess.WRITE);f.store_string(JSON.stringify(captures))
 print("SLOT_REVIEW_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
