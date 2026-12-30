extends Node
const LOBBY:=preload("res://world/lobby_world.tscn")
var failed:=false
var dest:String
var lobby:LobbyWorld
var screen:ScreenOperation
var stored:Dictionary={}
func _ready()->void:run.call_deferred()
func ck(ok:bool,description:String)->void:
 print("FRONT_BRIEF ",description," ok=",ok)
 if not ok:failed=true
func frames(n:int=4)->void:
 for i in n:await get_tree().process_frame
func capture(name:String)->void:
 await frames(6);await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 ck(img!=null and not img.is_empty() and img.save_png(dest+"/"+name+".png")==OK,"real renderer "+name)
func layout_ok()->bool:
 var bounds:=screen.get_global_rect()
 if not bounds.encloses(screen._op_info_panel.get_global_rect()) or not bounds.encloses(screen._diff_panel.get_global_rect()):return false
 for pin in screen.operation_rows:
  if not bounds.encloses(pin.get_global_rect()) or pin.get_global_rect().intersects(screen._op_info_panel.get_global_rect()):return false
 return true
func validate_front(front:String)->bool:
 var real_front:=FactionRegistry.from_seed(int(screen._options[screen.selected_index].seed))
 if real_front!=front or screen._regional_catalog_front!=front:return false
 var guide:=ScreenOperation._front_guide(front)
 if not screen._op_briefing_label.text.begins_with(str(guide.headquarters)):return false
 if not screen._board_legend.text.contains("%d ТИПОВ ЦЕЛЕЙ"%FactionRegistry.operation_pool(front).size()):return false
 if screen._regional_catalog_entries.size()!=4:return false
 for i in 4:
  if not screen._regional_catalog_entries[i].text.contains(str(guide.features[i])):return false
 return true
func run()->void:
 dest=OS.get_environment("FRONT_OUTPUT")
 if dest.is_empty():dest="/tmp/front-briefing-review"
 DirAccess.make_dir_recursive_absolute(dest)
 lobby=LOBBY.instantiate() as LobbyWorld;add_child(lobby);await frames(6)
 lobby._open_operation_list();await frames();screen=lobby._operation_screen
 get_window().size=Vector2i(1600,900);await frames(10)
 var fronts:=[SovietFaction.INFECTED,SovietFaction.SOVIET,VietnamFaction.ID]
 # Scenario 1: actual host front buttons and all generated operation offers.
 for i in 3:
  var front:String=fronts[i]
  screen._front_buttons[i].pressed.emit();await frames()
  ck(screen._options.size()==4 and screen._options.all(func(o):return FactionRegistry.from_seed(int(o.seed))==front),"four same-front offers "+front)
  screen.operation_rows[0].pressed.emit();await frames()
  screen._layout_map();await frames()
  var scroll:=screen._regional_catalog.get_parent().get_parent() as ScrollContainer
  var fits:=scroll.get_global_rect().end.y+1.>=screen._regional_catalog.get_global_rect().end.y
  ck(validate_front(front) and screen._regional_catalog.visible and layout_ok() and fits,"wide matching regional briefing "+front)
  print("FRONT_GUIDE_FITS ",fits," guide=",screen._regional_catalog.get_global_rect()," area=",scroll.get_global_rect())
  print("FRONT_WIDE layout=",layout_ok()," guide=",screen._regional_catalog.visible," window=",get_window().size," logical=",screen.size)
  stored[front]=screen._options.duplicate(true)
  await capture(front)
 # Scenario 2: small-screen readable guide and no overlapping map hitboxes.
 get_window().size=Vector2i(800,600);await frames(12);screen._layout_map()
 ck(validate_front(VietnamFaction.ID) and screen._regional_catalog.visible==screen._show_regional_guide() and screen._op_briefing_label.visible and layout_ok(),"compact Delta still has briefing, no forced oversized regional list")
 await capture("delta_compact")
 # Scenario 3: reusing the board on a guest cannot leak previous faction details.
 for front in fronts:
  screen.open_operation(stored[front],false);screen.set_selected_mission(1);await frames()
  screen._on_front_pressed(fronts[(fronts.find(front)+1)%3]);screen._on_pin_pressed(2)
  ck(validate_front(front) and screen.selected_index==1 and screen._front_buttons.all(func(btn):return btn.disabled),"guest sees correct region and is read-only "+front)
 print("FRONT_BRIEF_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
