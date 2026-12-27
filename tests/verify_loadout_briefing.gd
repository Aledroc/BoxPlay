extends Node
const SCENE:=preload("res://ui/loadout_screen.tscn")
var failures:=0
var ready_events:=0
var emitted_changes:=0
func _ready()->void:run.call_deferred()
func frames(n:int=12)->void:
 for i in n:await get_tree().process_frame
func check(ok:bool,label:String)->void:
 print("LOADOUT_BRIEFING ",label," ok=",ok)
 if not ok:failures+=1
func screen_for(dims:Vector2i)->LoadoutScreen:
 var vp:=SubViewport.new();vp.size=dims;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(vp)
 var screen:=SCENE.instantiate() as LoadoutScreen;vp.add_child(screen);return screen
func text_matches(screen:LoadoutScreen,info:Dictionary)->bool:
 var summary:=MissionGenerator.generate_summary(int(info.seed),int(info.difficulty))
 var cond:=screen._briefing_conditions.text
 var rows:=screen._briefing_objectives.get_children()
 var ok:bool=screen._briefing_name.text==str(summary.name).to_upper() and cond.contains(str(MapNoise.TITLES[MapNoise.dominant_for(int(info.seed))]).to_upper()) and cond.contains("НОЧЬ" if bool(summary.is_night) else "ДЕНЬ") and screen._briefing_counts.text=="%d ГЛАВНЫХ  /  %d ПОБОЧНЫХ"%[summary.station_count,summary.side_objective_count] and rows.size()==summary.stations.size()
 for i in mini(rows.size(),summary.stations.size()):
  var station:Dictionary=summary.stations[i]
  ok=ok and rows[i].text.contains(str(station.codename)) and rows[i].text.contains(str(station.objective.title))
 return ok
func capture(screen:LoadoutScreen,name:String)->void:
 if not OS.get_cmdline_user_args().has("--capture"):return
 await frames()
 await RenderingServer.frame_post_draw
 screen.get_viewport().get_texture().get_image().save_png("/tmp/lotus-brief/"+name+".png")
func run()->void:
 var lobby:=LobbyWorld.new();lobby.selected_difficulty=9
 var options:Array=lobby._roll_operation_options();lobby.free()
 if options.size()<2:check(false,"real operation choices");get_tree().quit(1);return
 var info:Dictionary=options[0]
 var roster:Dictionary={1:{"name":"БЕРЁЗА","ready":false},2:{"name":"ШОВ","ready":false},3:{"name":"РЯБЬ","ready":false},4:{"name":"КЛЁПКА","ready":false}}
 var wide:=screen_for(Vector2i(1280,720))
 wide.set_mission_info(info);wide.open_loadout(roster,1);await frames()
 var wide_base:=wide._content.get_global_rect()
 wide._briefing_button.pressed.emit();await frames()
 var wide_fit:bool=Rect2(Vector2.ZERO,Vector2(1280,720)).encloses(wide._briefing_panel.get_global_rect()) and wide._content.get_global_rect().is_equal_approx(wide_base)
 check(wide._briefing_overlay.visible and text_matches(wide,info) and wide_fit,"actual selected operation, all tasks and conditions, unchanged board")
 await capture(wide,"wide")
 var small:=screen_for(Vector2i(800,600))
 small.set_mission_info(info);small.open_loadout(roster,1);await frames()
 small.loadout_changed.connect(func(_a,_b):emitted_changes+=1)
 small.ready_changed.connect(func(_a):ready_events+=1)
 small._on_ready_pressed()
 small.set_all_ready(true)
 var weapons:=small.current_weapons.duplicate();var stratagems:=small.current_stratagems.duplicate()
 var before:=small._content.get_global_rect()
 var bound:=Rect2(Vector2.ZERO,Vector2(800,600))
 var button_rect:=small._briefing_button.get_global_rect()
 small._briefing_button.pressed.emit();await frames()
 var panel_rect:=small._briefing_panel.get_global_rect()
 var fit:bool=bound.encloses(before) and bound.encloses(button_rect) and bound.encloses(panel_rect) and bound.encloses(small._briefing_close.get_global_rect()) and before.is_equal_approx(small._content.get_global_rect())
 for row:Label in small._briefing_objectives.get_children():
  fit=fit and panel_rect.grow(1.).encloses(row.get_global_rect()) and row.get_theme_font_size("font_size")*row.get_global_transform().get_scale().y>=10.
 await capture(small,"compact")
 var esc:=InputEventKey.new();esc.keycode=KEY_ESCAPE;esc.pressed=true
 small._unhandled_input(esc);await frames()
 check(fit and small.visible and not small._briefing_overlay.visible and small.is_ready and small.all_ready and small.current_weapons==weapons and small.current_stratagems==stratagems and ready_events==1 and emitted_changes==0,"compact board and Esc preserve ready state and inventory")
 small.open_camp_loadout(roster,1);await frames()
 var private_ok:bool=small.camp_mode and not small._briefing_button.visible and not small._briefing_overlay.visible and small._mission.is_empty()
 var other:Dictionary=options[1]
 small.set_mission_info(other)
 small.open_loadout(roster,1);await frames()
 small._briefing_button.pressed.emit();await frames()
 var refreshed:bool=small._briefing_overlay.visible and text_matches(small,other) and small._briefing_key=="%d:%d"%[other.seed,other.difficulty]
 small._briefing_close.pressed.emit()
 check(private_ok and refreshed and not small._briefing_overlay.visible and small.visible,"camp hides briefing and next operation replaces its data")
 print("LOADOUT_BRIEFING_RESULT failures=",failures," panel=",panel_rect," board=",before)
 get_tree().quit(1 if failures else 0)
