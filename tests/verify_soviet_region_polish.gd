extends Node2D
const LOBBY:=preload("res://world/lobby_world.tscn")
var failed:=false
var dest:String
func ck(condition:bool,description:String)->void:
 if not condition:failed=true;push_error("REGION_QA "+description)
func _ready()->void:_run.call_deferred()
func capture(name:String)->void:
 for i in 4:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if img==null or img.is_empty():ck(false,"empty "+name);return
 var err:=img.save_png(dest+"/"+name+".png")
 ck(err==OK,"capture "+name)
 print("REGION_CAPTURE ",name," ",img.get_size())
func layout_ok(screen:ScreenOperation)->bool:
 var bounds:=screen.get_global_rect()
 var good:=bounds.encloses(screen._op_info_panel.get_global_rect()) and bounds.encloses(screen._diff_panel.get_global_rect())
 print("REGION_LAYOUT screen=",bounds," panel=",screen._op_info_panel.get_global_rect()," diff=",screen._diff_panel.get_global_rect()," board=",screen._board_art.get_global_rect())
 for i in screen.operation_rows.size():
  var pin:Button=screen.operation_rows[i]
  var rect:=pin.get_global_rect()
  good=good and bounds.encloses(rect) and not rect.intersects(screen._op_info_panel.get_global_rect())
  for j in i:good=good and not rect.intersects(screen.operation_rows[j].get_global_rect())
  var biome:=MapNoise.dominant_for(int(screen._options[i].seed))
  var spot:Vector2=screen.NORTHERN_PIN_SPOTS[biome]
  var tex_size:Vector2=screen._board_art.texture.get_size()
  var board_rect:=screen._board_art.get_global_rect()
  var board_size:Vector2=board_rect.size
  var drawn:=tex_size*minf(board_size.x/tex_size.x,board_size.y/tex_size.y)
  var expected:=board_rect.position+(board_size-drawn)*.5+spot*drawn
  var anchor_offset:=22.*screen.get_global_transform().get_scale().y
  print("REGION_PIN ",i," ",biome," rect=",rect," expected=",expected," delta=",expected.distance_to(rect.position+Vector2(rect.size.x*.5,anchor_offset)))
  good=good and expected.distance_to(rect.position+Vector2(rect.size.x*.5,anchor_offset))<1.6
 return good
func _run()->void:
 dest=OS.get_environment("REGION_OUTPUT")
 if dest.is_empty():dest=ProjectSettings.globalize_path("user://region-qa")
 DirAccess.make_dir_recursive_absolute(dest)
 var lobby:=LOBBY.instantiate() as LobbyWorld
 add_child(lobby);await get_tree().process_frame;await get_tree().process_frame
 # 1. Actual lobby radio/map entry and faction button, not fabricated options.
 lobby._soviet_front=false
 lobby._open_operation_list()
 await get_tree().process_frame
 var screen:ScreenOperation=lobby._operation_screen
 ck(screen.visible and screen.operation_rows.size()==4 and not screen._is_northern_front(),"native lobby entry")
 await capture("delta_native")
 screen._front_buttons[1].pressed.emit()
 await get_tree().process_frame;await get_tree().process_frame
 ck(screen.visible and screen._is_northern_front() and screen._front_buttons[1].button_pressed and screen.operation_rows.size()==4,"real Soviet front button")
 # 2. Four generated biome offers and their actual briefings / nine catalog entries.
 var seen:Dictionary={}
 for i in screen.operation_rows.size():
  var opt:Dictionary=screen._options[i]
  var seed_value:=int(opt.seed)
  ck(SovietFaction.from_seed(seed_value)==SovietFaction.SOVIET,"separate front seed")
  var biome:=MapNoise.dominant_for(seed_value);seen[biome]=true
  screen.operation_rows[i].pressed.emit()
  await get_tree().process_frame
  ck(screen.selected_index==i and lobby._selected_operation==i,"real pin selection")
  ck(screen._sector_preview.texture is AtlasTexture,"proper front-specific crop")
  var crop:=screen._sector_preview.texture as AtlasTexture
  ck(crop.region==screen.NORTHERN_SECTOR_RECTS[biome] and screen._sector_caption.text.contains(MapNoise.TITLES[biome].to_upper()),"biome crop matches pin")
  var summary:Dictionary=MissionGenerator.generate_summary(seed_value,int(opt.difficulty))
  for station in summary.stations:
   ck(str(station.objective.id).begins_with("sov_") and screen._op_tasks_label.text.contains(str(station.objective.title)),"actual Soviet objective briefing")
 ck(seen.size()==4 and SovietFaction.operation_pool().size()==9,"four biomes / nine objective types")
 # 3. Compact and larger layout, guest cannot change front or mission.
 screen.set_selected_mission(0);await get_tree().process_frame
 screen._layout_map();ck(layout_ok(screen),"compact layout")
 await capture("northern_compact")
 get_window().content_scale_size=Vector2i(1280,720)
 await get_tree().process_frame;await get_tree().process_frame
 screen._layout_map();ck(layout_ok(screen),"wide layout")
 await capture("northern_wide")
 var opts:Array=screen._options.duplicate(true)
 screen.open_operation(opts,false);screen.set_selected_mission(2)
 screen._on_front_pressed(false);screen._on_pin_pressed(1)
 ck(screen._is_northern_front() and screen.selected_index==2 and screen._front_buttons[0].disabled and screen._front_buttons[1].disabled,"guest readonly")
 print("REGION_QA_RESULT scenarios=3 four_biomes=",seen.size()," objective_catalog=",SovietFaction.operation_pool().size()," failed=",failed)
 get_tree().quit(1 if failed else 0)
