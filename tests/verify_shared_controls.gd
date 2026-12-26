extends Node
const LOBBY=preload("res://world/lobby_world.tscn")
const HUD_SCENE=preload("res://ui/hud.tscn")
const STORAGE=preload("res://scripts/util/PlayerProfileStorage.gd")
var n:=0
var fails:=0
func ck(ok:bool,msg:String)->void:
	n+=1;print("CONTROLS ",msg," = ",ok)
	if not ok:fails+=1
func _ready()->void:process_mode=Node.PROCESS_MODE_ALWAYS;call_deferred("run")
func frames()->void:
	for i in 6:await get_tree().process_frame
func fits(node:Control,dims:Vector2i,top:float=0.)->bool:
	return Rect2(Vector2(0,top),Vector2(dims.x,dims.y-top)).grow(2.).encloses(node.get_global_transform()*Rect2(Vector2.ZERO,node.size))
func key(vp:SubViewport,k:int,pressed:bool=true)->void:
	var e:=InputEventKey.new();e.physical_keycode=k;e.pressed=pressed;vp.push_input(e,true)
func physical_binding(action:String,k:int)->bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and e.physical_keycode==k:return true
	return false
func valid_layout(screen:ScreenSettings,dims:Vector2i,top:float)->bool:
	var ok:=true
	for c:Control in [screen.get_node("Card"),screen._controls_tab,screen._av_tab,screen._control_scroll,screen._control_status,screen._controls_reset_button,screen.back_button,screen.find_child("ProfileLocation",true,false)]:
		if not c.is_visible_in_tree():continue
		var f:=fits(c,dims,top)
		if not f:print("CONTROL_LAYOUT ",c.name," ",c.get_global_transform()*Rect2(Vector2.ZERO,c.size)," at ",dims," top=",top)
		ok=ok and f
	return ok
# Require a disposable profile root supplied by the test launcher. These
# fixtures intentionally change the profile; never run against real saves.
func fixture_is_isolated()->bool:
	var root:=OS.get_environment("BLACK_LOTUS_QA_PROFILE_ROOT").simplify_path().trim_suffix("/")
	if not root.is_absolute_path() or root.length()<12:return false
	for path in [STORAGE.get_profile_path(),STORAGE.LEGACY_PATH]:
		if not ProjectSettings.globalize_path(path).simplify_path().begins_with(root+"/"):return false
	return true
func run()->void:
	if not fixture_is_isolated():
		push_error("Use an explicit disposable BLACK_LOTUS_QA_PROFILE_ROOT and isolated OS profile paths.")
		get_tree().quit(64);return
	var im:=get_node("/root/InputManager");var s:=get_node("/root/Settings");var sd:=get_node("/root/SaveData")
	s.player_name="CONTROL-TEST";s.player_skin="leon";s.master_volume=.37;sd.progress.xp=987
	ck(s.save_settings() and sd.save_data(),"Disposable saved profile prepared")
	sd.control_overrides={"game_pause":KEY_J}
	im.register_input_actions()
	ck(im.get_control_key("game_pause")==KEY_J and im.get_control_key("jeep_radio_toggle")==KEY_NONE,"existing pause alias retains priority over new radio default")
	ck(im.reset_personal_controls(),"transport defaults restored after legacy fixture")
	ck(physical_binding("jeep_radio_toggle",KEY_J) and physical_binding("jeep_radio_next",KEY_N) and physical_binding("jeep_headlights",KEY_H),"independent vehicle controls")
	for dims in [Vector2i(800,600),Vector2i(1280,720)]:
		ck(im.reset_personal_controls(),"%s starting tested default configuration"%dims)
		var vp:=SubViewport.new();vp.size=dims;add_child(vp)
		var lobby:=LOBBY.instantiate() as LobbyWorld;vp.add_child(lobby);await frames()
		lobby.set_process(false);lobby.set_physics_process(false)
		var pl:Node=lobby._get_local_player();pl.set_process(false);pl.set_physics_process(false)
		lobby._open_settings_overlay();await frames();lobby._section_navigation.refresh();await frames()
		var screen:=lobby._settings_overlay as ScreenSettings
		ck(is_instance_valid(screen) and screen.is_overlay and pl.input_locked,"%s actual camp settings modal locks own player"%dims)
		screen._controls_tab.pressed.emit();await frames();lobby._section_navigation.refresh();await frames()
		ck(screen._control_rows.size()==25 and screen._controls_page.visible and screen._control_scroll.get_v_scroll_bar().max_value>screen._control_scroll.size.y,"%s shared scrollable 25-key catalogue"%dims)
		ck(valid_layout(screen,dims,72.),"%s controls card and buttons fit below camp nav"%dims)
		ck(screen.find_child("ProfileLocation",true,false).text.begins_with("Сохранения: Документы"),"%s location shown"%dims)
		Input.action_press("p1_move_up");Input.action_press("p1_move_left")
		screen._control_rows["p1_move_up"].pressed.emit();key(vp,KEY_T);await frames();key(vp,KEY_T,false)
		ck(im.get_control_key("p1_move_up")==KEY_T and physical_binding("p1_move_up",KEY_T) and not physical_binding("p1_move_up",KEY_W),"%s key-capture changes live moving alias"%dims)
		ck(not Input.is_action_pressed("p1_move_up") and Input.is_action_pressed("p1_move_left"),"%s changed held movement cancelled; unrelated held movement retained"%dims)
		Input.action_release("p1_move_left")
		screen._control_rows["p1_move_up"].pressed.emit();key(vp,KEY_S);await frames();key(vp,KEY_S,false)
		ck(screen._conflict_row.visible and im.get_control_key("p1_move_up")==KEY_T and im.get_control_key("p1_move_down")==KEY_S,"%s duplicate assignment asks before swap"%dims)
		ck(valid_layout(screen,dims,72.) and fits(screen._conflict_row,dims,72.),"%s conflict buttons in frame"%dims)
		screen._swap_button.pressed.emit();await frames()
		ck(im.get_control_key("p1_move_up")==KEY_S and im.get_control_key("p1_move_down")==KEY_T,"%s explicit swap persists both aliases"%dims)
		screen._control_rows["p1_sprint"].pressed.emit();key(vp,KEY_E);await frames();key(vp,KEY_E,false)
		ck(im.get_control_key("p1_sprint")==KEY_SHIFT and screen._control_status.text.contains("закреплена"),"%s reserved world/context E not reassigned"%dims)
		key(vp,KEY_ESCAPE);await frames();key(vp,KEY_ESCAPE,false)
		ck(screen._capture_action.is_empty() and screen.is_visible_in_tree() and lobby._active_modal=="settings","%s Esc cancels key capture, not entire screen"%dims)
		screen._control_rows["game_pause"].pressed.emit();key(vp,KEY_U);await frames();key(vp,KEY_U,false)
		ck(im.get_control_key("game_pause")==KEY_U and physical_binding("game_pause",KEY_ESCAPE) and physical_binding("game_pause",KEY_U),"%s personal pause key plus fixed Escape"%dims)
		screen.back_button.pressed.emit();await frames()
		ck(not is_instance_valid(lobby._settings_overlay) and not pl.input_locked,"%s closing restores lobby input"%dims)
		lobby.queue_free();await frames()
		var hud:=HUD_SCENE.instantiate();vp.add_child(hud);await frames();hud.set_process(false)
		hud.set_paused(true);hud._on_settings_pressed();await frames()
		var mission_screen:=hud._settings_overlay as ScreenSettings
		ck(is_instance_valid(mission_screen) and mission_screen.scene_file_path=="res://screens/screen_settings.tscn" and mission_screen._control_rows.size()==25,"%s real operation HUD opens exact same settings scene"%dims)
		mission_screen._controls_tab.pressed.emit();await frames()
		ck(valid_layout(mission_screen,dims,0.) and mission_screen._control_rows["p1_move_up"].text=="S" and mission_screen._control_rows["p1_move_down"].text=="T","%s mission sees same mappings and fits"%dims)
		ck(hud._pause_control_labels["move"].text.begins_with("S A T D"),"%s live HUD tips reflect actual personal keys"%dims)
		mission_screen._controls_reset_button.pressed.emit();await frames()
		ck(im.get_control_key("p1_move_up")==KEY_W and im.get_control_key("p1_move_down")==KEY_S and im.get_control_key("game_pause")==KEY_P,"%s reset defaults all key aliases only"%dims)
		ck(s.player_skin=="leon" and s.player_name=="CONTROL-TEST" and sd.progress.xp==987 and is_equal_approx(s.master_volume,.37),"%s key reset preserves name, skin, XP and audio"%dims)
		mission_screen._control_rows["p1_move_up"].pressed.emit();key(vp,KEY_T);await frames();key(vp,KEY_T,false)
		mission_screen._av_tab.pressed.emit();await frames();mission_screen.reset_button.pressed.emit();await frames()
		ck(s.player_skin=="leon" and s.player_name=="CONTROL-TEST" and sd.progress.xp==987 and im.get_control_key("p1_move_up")==KEY_T and is_equal_approx(s.master_volume,.5),"%s AV reset preserves identity, progress and keys"%dims)
		ck(valid_layout(mission_screen,dims,0.) and fits(mission_screen.reset_button,dims),"%s audio/video page remains in viewport"%dims)
		mission_screen.back_button.pressed.emit();hud.set_paused(false);await frames()
		ck(not is_instance_valid(hud._settings_overlay) and not hud.is_paused and not get_tree().paused,"%s return from mission settings restores modal state"%dims)
		s.master_volume=.37;s.save_settings();vp.queue_free();await frames()
	print("CONTROLS_RESULT ",n-fails,"/",n);get_tree().quit(fails)
