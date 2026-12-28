extends Node
## Actual HUD, drink picker and operation board at supported compact/desktop sizes.
const MISSION=preload("res://world/missions/mission_world.tscn")
const BOARD=preload("res://screens/screen_operation.tscn")
var failed:=0
func _ready()->void:run.call_deferred()
func frames(count:int=5)->void:
 for i in count:await get_tree().process_frame
func check(ok:bool,label:String)->void:
 print("TEXT_FRAME ",label," = ",ok)
 if not ok:failed+=1
func lines_fit(lines:Array,font:Font,n:int,width:float)->bool:
 for line in lines:
  if font.get_string_size(str(line),HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>width+.05:return false
 return true
func label_visible(label:Label,frame:Control)->bool:
 return label.get_line_count()<=label.get_visible_line_count() and frame.get_global_rect().grow(1.).encloses(label.get_global_rect())
func run()->void:
 var save_state:=SaveData.get_oyster_bar_state().duplicate(true)
 for dims in [Vector2i(800,600),Vector2i(1280,720)]:
  var vp:=SubViewport.new()
  vp.size=dims;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
  add_child(vp)
  var world:=MISSION.instantiate() as MissionWorld
  vp.add_child(world)
  await frames(10)
  var player:=world._get_local_player()
  var hud:=world._hud
  var panel:=hud.command_surface
  world.process_mode=Node.PROCESS_MODE_DISABLED
  world.phase="station"
  player.airlift_active=false
  player.carrying_cargo=true
  player.is_crouching=true
  player.health=player.max_health*.2
  player.stun_timer=30.
  player.active_statuses[DamageSystem.STATUS_POISON]={"time_left":30.}
  panel._slot_ttl=10.
  panel.set_reveal(1.)
  hud._tactical_panel.visible=false
  player.global_position=world.objectives[0].zone
  world.station_index=0
  hud.active_task_label.text="Радиоархив дальнего участка"
  var instruction:="Сверьте журнал и доставьте документы к стойке приёма. После передачи дождитесь подтверждения связи."
  hud.active_desc_label.text=instruction
  hud.clear_messages()
  var notice:="ТРЕВОГА: на дальнем участке обнаружено новое движение. Подкрепление ожидает подтверждения связи."
  hud.add_message(notice)
  panel.queue_redraw()
  await frames()
  var layout:Dictionary=panel._last_layout
  var condition:Array=layout.get("condition_lines",[])
  var alert:Array=layout.get("alert_lines",[])
  var objective:Array=layout.get("objective_lines",[])
  var cond_rect:Rect2=layout.get("condition",Rect2())
  var alert_rect:Rect2=layout.get("alerts",Rect2())
  var obj_rect:Rect2=layout.get("objective",Rect2())
  var bounds:=Rect2(Vector2.ZERO,Vector2(dims))
  check(not condition.is_empty() and " ".join(condition).contains("G СБРОС") and " ".join(condition).contains("КРИТИЧЕСКОЕ ЗДОРОВЬЕ") and lines_fit(condition,panel.B,12,cond_rect.size.x-20.) and bounds.encloses(cond_rect) and not cond_rect.intersects(layout.squad) and not cond_rect.intersects(layout.get("slots",Rect2())),str(dims)+" all condition text and non-overlapping frames")
  check(" ".join(alert)==notice and lines_fit(alert,panel.B,11,alert_rect.size.x-26.) and bounds.encloses(alert_rect),str(dims)+" full bold notice")
  check(objective.size()<=2 and bool(layout.get("objective_folded",false)) and str(layout.get("objective_full_text",""))==instruction and lines_fit(objective,panel.F,12,obj_rect.size.x-20.) and bounds.encloses(obj_rect) and obj_rect.size.y<=96.,str(dims)+" compact objective, instructions retained")
  if OS.get_cmdline_user_args().has("--capture") and dims.x==800:
   await RenderingServer.frame_post_draw;vp.get_texture().get_image().save_png("/tmp/bl-font/hud.png")
  hud._tactical_panel.visible=true;panel.queue_redraw();await frames()
  var expanded:Dictionary=panel._last_layout
  check(" ".join(expanded.get("objective_lines",[]))==instruction and Rect2(expanded.objective).size.y>obj_rect.size.y,str(dims)+" TAB restores full instructions")
  world.queue_free();await frames()
  var tavern:=OysterTavernScene.new();vp.add_child(tavern)
  await frames()
  SaveData.get_oyster_bar_state()["mugs_used"]=OysterLoreData.MAX_MUGS_PER_LOBBY
  tavern.open_drinks("counter","ЛОТОС")
  await frames()
  var drink_ok:=tavern._drink_scroll.get_global_rect().grow(1.).encloses(tavern._drink_box.get_children().back().get_global_rect()) and bounds.encloses(tavern._panel.get_global_rect()) and label_visible(tavern._title_lbl,tavern._panel) and label_visible(tavern._speaker_lbl,tavern._panel) and label_visible(tavern._hint_lbl,tavern._panel)
  for button in tavern._drink_box.get_children():
   var width:float=button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x+button.get_theme_stylebox("normal").get_minimum_size().x
   drink_ok=drink_ok and width<=button.size.x+1.
  check(drink_ok,str(dims)+" drink picker captions and names fit")
  if OS.get_cmdline_user_args().has("--capture") and dims.x==800:
   await RenderingServer.frame_post_draw;vp.get_texture().get_image().save_png("/tmp/bl-font/drinks.png")
  tavern.queue_free();await frames()
  var board:=BOARD.instantiate() as ScreenOperation
  vp.add_child(board);await frames()
  var lobby:=LobbyWorld.new();var opts:=lobby._roll_operation_options();lobby.free()
  board.open_operation(opts,true)
  await frames();board._layout_map();await frames()
  var board_ok:=label_visible(board._op_stations_label,board._op_info_panel) and label_visible(board._sector_caption,board._sector_caption.get_parent()) and bounds.encloses(board._op_info_panel.get_global_rect())
  check(board_ok,str(dims)+" operation board labels fit")
  vp.queue_free();await frames()
 SaveData.progress["oyster_bar"]=save_state
 print("TEXT_FRAMES_RESULT failures=",failed)
 get_tree().quit(1 if failed>0 else 0)
