extends Node
## Three targeted interactions with the actual seated lobby picker.
var lobby:LobbyWorld
func frames(n:int=4)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func click(button:Button)->void:
	var point:=button.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new();move.position=point;get_viewport().push_input(move,true)
	var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.position=point;down.pressed=true;get_viewport().push_input(down,true)
	await get_tree().process_frame
	var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;up.position=point;up.pressed=false;get_viewport().push_input(up,true)
	await frames(4)
func button_for(node:Node,id:String)->Button:
	if node is Button and str(node.get_meta("game_id",""))==id:return node
	for c in node.get_children():
		var b:=button_for(c,id)
		if is_instance_valid(b):return b
	return null
func _ready()->void:_run.call_deferred()
func layout_ok(picker:OysterGamePicker)->bool:
	var rect:=get_viewport().get_visible_rect()
	if not rect.encloses(picker._panel.get_global_rect()) or picker._cards.size()!=4 or picker._photos.size()!=4:return false
	for i in 4:
		var card_rect:=picker._cards[i].get_global_rect()
		if not rect.encloses(card_rect) or picker._photos[i].texture==null or not card_rect.encloses(picker._photos[i].get_global_rect()):return false
		var inner:VBoxContainer=picker._cards[i].get_child(0)
		if not card_rect.encloses(inner.get_child(2).get_global_rect()):return false
	return true
func _run()->void:
	lobby=load("res://world/lobby_world.tscn").instantiate();add_child(lobby);await frames(20)
	var actor:=lobby._get_local_player();var hub:OysterBarHub=lobby._oyster.hub
	if not is_instance_valid(actor) or not is_instance_valid(hub):get_tree().quit(1);return
	lobby.request_blue_oyster_entry(true);await frames(25)
	actor.accept_lobby_portal_position(lobby._bar_room.seat_release_point(actor,lobby.players,4));await frames(4)
	lobby._update_active_zone();var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;lobby._unhandled_input(e);await frames(5)
	var picker:=hub._seat_picker
	var a:bool=hub.is_seat_picker_open() and layout_ok(picker)
	if OS.get_cmdline_user_args().has("--capture") and a:
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-picker/menu.png")
	await click(button_for(picker,"arm"))
	a=a and is_instance_valid(lobby._delta_table) and not hub.is_seat_picker_open()
	print("OYSTER_PICKER seated_layout_arm=",a)
	if is_instance_valid(lobby._delta_table):lobby._delta_table.queue_free();await frames(4)
	lobby._oyster._reset();await frames(4)
	hub.open_seat_picker();await frames(4)
	await click(button_for(picker,"group_beer"))
	var group:bool=hub._tavern.visible and hub._tavern.mode=="drinks" and hub._tavern._group_order
	if hub._tavern.visible:hub._tavern._close()
	await frames(4)
	hub.open_seat_picker();await frames(4)
	await click(button_for(picker,"solo_beer"))
	var b:bool=group and hub._tavern.visible and hub._tavern.mode=="drinks" and not hub._tavern._group_order
	if hub._tavern.visible:hub._tavern._close()
	await frames(4)
	print("OYSTER_PICKER drink_routes=",b)
	get_window().size=Vector2i(800,600)
	await frames(8)
	hub.open_seat_picker();await frames(4)
	var compact:bool=hub.is_seat_picker_open() and layout_ok(picker) and button_for(picker,"group_beer")!=null and button_for(picker,"solo_beer")!=null
	if OS.get_cmdline_user_args().has("--capture") and compact:
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-picker/compact.png")
	var esc:=InputEventKey.new();esc.keycode=KEY_ESCAPE;esc.pressed=true
	picker._input(esc);await frames(4)
	var c:bool=compact and not hub.is_seat_picker_open() and int(actor.get_meta("lobby_bar_seat",-1))>=0
	print("OYSTER_PICKER_RESULT arm=",a," drinks=",b," compact_esc=",c)
	get_tree().quit(0 if a and b and c else 1)
