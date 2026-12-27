extends Node
## Three solo flows through the real lobby and GUI event dispatch, not direct selection.
var lobby:LobbyWorld
var failures:=0
func frames(count:int=4)->void:
	for i in count:await get_tree().physics_frame
	await get_tree().process_frame
func check(ok:bool,label:String)->void:
	print("DRINK_ACCESS ",label," ok=",ok)
	if not ok:failures+=1
func find_button(node:Node,caption:String)->Button:
	if node is Button and (node as Button).text==caption:return node
	for c in node.get_children():
		var b:=find_button(c,caption)
		if is_instance_valid(b):return b
	return null
func drink_button(hub:OysterBarHub,id:String)->Button:
	for b in hub._tavern._drink_box.get_children():
		if str(b.get_meta("drink_id",""))==id:return b
	return null
func click(button:Button)->void:
	if not is_instance_valid(button):return
	await get_tree().process_frame
	var point:=button.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new();move.position=point;get_viewport().push_input(move,true)
	var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.position=point;event.pressed=true;get_viewport().push_input(event,true)
	await get_tree().process_frame
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.position=point;release.pressed=false;get_viewport().push_input(release,true)
	await frames(3)
func _ready()->void:_run.call_deferred()
func _run()->void:
	var profile:=ProjectSettings.globalize_path(SaveData.SAVE_PATH)
	if not profile.begins_with("/tmp/lotus-bar/"):
		push_error("Use an isolated temporary QA profile");get_tree().quit(64);return
	SaveData.progress.erase("oyster_bar")
	lobby=load("res://world/lobby_world.tscn").instantiate();add_child(lobby);await frames(20)
	var actor:=lobby._get_local_player();var hub:OysterBarHub=lobby._oyster.hub
	if not is_instance_valid(actor) or not is_instance_valid(hub):check(false,"lobby loaded");get_tree().quit(1);return
	lobby.request_blue_oyster_entry(true);await frames(25)
	# Approach the counter stool; no lore chapter has yet been read.
	actor.accept_lobby_portal_position(lobby._bar_room.seat_release_point(actor,lobby.players,4));await frames(4)
	lobby._update_active_zone();var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;lobby._unhandled_input(e);await frames(4)
	var seated:=int(actor.get_meta("lobby_bar_seat",-1))>=0 and hub.is_seat_picker_open()
	await click(find_button(hub._seat_picker,"ВЫПИТЬ ОДНОМУ"))
	var menu:=hub._tavern.visible and hub._tavern.mode=="drinks" and not hub._tavern._group_order
	if OS.get_cmdline_user_args().has("--capture") and menu:
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-oyster-drinks.png")
	await click(drink_button(hub,"salt_lager"))
	check(seated and menu and SaveData.get_oyster_mugs_used()==1 and hub._tavern.mode=="toast","fresh profile E → seat → drink menu → click drink")
	if hub._tavern.visible:hub._tavern._close()
	await frames(4)
	# Mark introduction read, then reopen the group order with the same seat.
	SaveData.mark_oyster_chapter_read("counter",0,false)
	hub.open_seat_picker();await frames(3);await click(find_button(hub._seat_picker,"ЗАКАЗАТЬ ПИВО НА ВСЕХ"))
	var group_menu:=hub._tavern.visible and hub._tavern.mode=="drinks" and hub._tavern._group_order
	await click(drink_button(hub,"salt_lager"))
	for i in 120:
		if lobby._oyster.phase=="toast":break
		await get_tree().physics_frame
	var toast_started:=lobby._oyster.phase=="toast" and is_instance_valid(lobby._delta_table)
	if toast_started:
		lobby._oyster.elapsed=lobby._oyster.ToastRules.FINISH_TIME-.03
		await frames(6)
	check(group_menu and toast_started and SaveData.get_oyster_mugs_used()==2,"group order reaches existing toast and grants one mug")
	if is_instance_valid(lobby._delta_table):lobby._delta_table.queue_free();await frames(4)
	lobby._oyster._reset();await frames(4)
	# At the hidden limit, sober lager remains visible and usable in 800x600.
	SaveData.consume_oyster_beer("salt_lager",false)
	hub.open_seat_picker();await frames(3);await click(find_button(hub._seat_picker,"ВЫПИТЬ ОДНОМУ"))
	var sober:=drink_button(hub,"sober_lager")
	var full:bool=hub._tavern.visible and not sober.disabled and drink_button(hub,"salt_lager").disabled
	var visible_rect:=Rect2(Vector2.ZERO,get_viewport().get_visible_rect().size)
	var in_view:=visible_rect.encloses(sober.get_global_rect())
	await click(sober)
	var sober_reset:=SaveData.get_oyster_intoxication()==0 and SaveData.get_oyster_mugs_used()==0 and SaveData.get_oyster_active_buff()==""
	# Reopen the real menu; select another drink after the sober toast.
	if hub._tavern.visible:hub._tavern._close()
	await frames(4)
	hub.open_seat_picker();await frames(3);await click(find_button(hub._seat_picker,"ВЫПИТЬ ОДНОМУ"))
	var reopened:bool=hub._tavern.visible and not drink_button(hub,"salt_lager").disabled
	if OS.get_cmdline_user_args().has("--capture") and reopened:
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-oyster-reopened.png")
	await click(drink_button(hub,"salt_lager"))
	var legacy:Dictionary=SaveData._sanitize_oyster_state({"wins":2,"mugs_used":3,"intoxication_mugs":0,"active_buff":"","read_chapters":{"counter":[0]}})
	var migration:bool=legacy.mugs_used==0 and legacy.wins==2 and legacy.read_chapters.counter==[0]
	check(full and in_view and sober_reset and reopened and SaveData.get_oyster_mugs_used()==1 and migration,"capped menu -> sober -> reopened all drinks; old sober profile repaired")
	print("DRINK_ACCESS_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
