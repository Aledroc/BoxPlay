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
	var first_mug:=seated and menu and SaveData.get_oyster_mugs_used()==1 and hub._tavern.mode=="toast"
	if hub._tavern.visible:hub._tavern._close()
	await frames(4)
	var world_gag:Node2D=hub._active_gags.get(actor.get_instance_id())
	var ordinary:bool=first_mug and is_instance_valid(world_gag) and world_gag.kind=="salt_lager" and actor.get_meta("oyster_gag","")=="salt_lager" and not hub.is_blackout_active() and hub.WORLD_GAG.DURATIONS.size()==13 and world_gag.ART.get_width()==1152 and is_instance_valid(world_gag._behind) and world_gag._behind.z_index+world_gag.z_index==-8
	if OS.get_cmdline_user_args().has("--capture") and ordinary:
		world_gag.age=1.45;actor.set_meta("oyster_gag_age",1.45);world_gag.queue_redraw()
		await frames(2);await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-oyster-gag.png")
	check(ordinary,"fresh order, native world gag, 12 unique drink IDs plus sober")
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
	var group_ok:=group_menu and toast_started and SaveData.get_oyster_mugs_used()==2
	if is_instance_valid(lobby._delta_table):lobby._delta_table.queue_free();await frames(4)
	lobby._oyster._reset();await frames(4)
	# A real third order culminates in a local fall and revival, never death.
	var health_before:=actor.health
	hub.open_seat_picker();await frames(3);await click(find_button(hub._seat_picker,"ВЫПИТЬ ОДНОМУ"))
	await click(drink_button(hub,"pier_rum"))
	var third:bool=hub._tavern.mode=="sleep" and SaveData.get_oyster_mugs_used()==3
	if hub._tavern.visible:hub._tavern._close()
	var start:=Time.get_ticks_msec()
	while (not hub.is_blackout_active() or hub._blackout_age<2.0) and Time.get_ticks_msec()-start<18000:await get_tree().process_frame
	var rig:Node2D=actor.visual_root.get("_body_rig")
	print("DRINK_DETAIL before age=",hub._blackout_age," locked=",actor.input_locked," dead=",actor.is_dead," hp=",actor.health," seat=",actor.get_meta("lobby_bar_seat",-1)," age_meta=",actor.get_meta("oyster_collapse_age",-1.)," angle=",rig._bones["torso"].rotation," social=",actor.get_meta("lobby_social_zone",false)," third=",third," group=",group_ok)
	var collapse_gag:Node2D=hub._active_gags.get(actor.get_instance_id())
	var laid:bool=is_instance_valid(collapse_gag) and collapse_gag.kind=="black_tide" and not collapse_gag._pose_owned and hub.is_blackout_active() and actor.input_locked and not actor.is_dead and actor.health==health_before and int(actor.get_meta("lobby_bar_seat",-1))<0 and float(actor.get_meta("oyster_collapse_age",-1.))>=1.8 and absf(float(rig._bones["torso"].rotation))>1.0
	if OS.get_cmdline_user_args().has("--capture") and laid:
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-oyster-collapse.png")
	start=Time.get_ticks_msec()
	while hub.is_blackout_active() and Time.get_ticks_msec()-start<18000:await get_tree().process_frame
	await frames(4)
	var awake:bool=not hub.is_blackout_active() and not actor.is_dead and not actor.input_locked and not actor.has_meta("oyster_collapse_age") and actor.health==health_before and absf(float(rig._bones["torso"].rotation))<.2
	print("DRINK_DETAIL laid=",laid," awake=",awake," lock=",actor.input_locked," angle=",rig._bones["torso"].rotation," age=",hub._blackout_age)
	check(group_ok and third and laid and awake,"group grant, third drink actually collapses on floor, natural recovery without death")
	# Re-seat using the same real doorway-accessible stool and select sober lager.
	actor.accept_lobby_portal_position(lobby._bar_room.seat_release_point(actor,lobby.players,4));await frames(4)
	lobby._update_active_zone();lobby._unhandled_input(e);await frames(4)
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
	var reopened_ok:bool=full and in_view and sober_reset and reopened and SaveData.get_oyster_mugs_used()==1 and migration
	# All catalogue entries use the real rig in the real room. Capture visible
	# representative frames at the animation's active point, not mockups.
	if hub._tavern.visible:hub._tavern._close()
	await frames(4);hub._clear_gag(actor)
	if int(actor.get_meta("lobby_bar_seat",-1))>=0:lobby.request_blue_oyster_seat()
	await frames(4)
	if hub.is_seat_picker_open():hub._seat_picker.hide()
	var room=lobby._bar_room
	var safe:Vector2=room.find_entry_slot(actor,lobby.players)
	# For the catalogue choose a real door-connected, clear central aisle
	# (not a fabricated background or a zoomed-in preview stage).
	var wanted:Vector2=room.iso(146.,145.)
	var nearest:=INF
	for cell in room._door_reachable:
		var point:Vector2=Vector2(cell)*room.WALK_CELL
		var distance:=point.distance_squared_to(wanted)
		if distance<nearest and room.is_clear_local(point,18.) and room._arrival_clear(point,actor,lobby.players):
			safe=room.global_position+point;nearest=distance
	if safe.is_finite():actor.accept_lobby_portal_position(safe)
	await frames(7)
	var catalogue_ok:=true
	var visual_ids:=["lotus_tea","pier_rum","ginger_spark","rain_bitter","tin_coffee","lime_tonic","salt_lager","smoked_plum","citrus_grogg","night_vermouth","rice_frost","sober_lager"]
	for d in OysterLoreData.DRINKS:
		var id:=str(d.id)
		if id=="black_tide":continue
		hub._start_gag(actor,id,false)
		var gag:Node2D=hub._active_gags.get(actor.get_instance_id())
		if not is_instance_valid(gag):catalogue_ok=false;continue
		gag.age=minf(.82,gag.duration*.5) if id in ["lime_tonic","citrus_grogg","night_vermouth"] else (.1+1./1.5 if id=="pier_rum" else minf(1.6,gag.duration*.5))
		actor.set_meta("oyster_gag_age",gag.age);gag.queue_redraw()
		await frames(2)
		catalogue_ok=catalogue_ok and actor.get_meta("oyster_gag","")==id and actor.health==health_before and not actor.is_dead
		catalogue_ok=catalogue_ok and is_instance_valid(gag._behind) and gag._behind.z_index+gag.z_index==-8
		if id=="lime_tonic":catalogue_ok=catalogue_ok and rig.scale.x<.6
		if id=="citrus_grogg":catalogue_ok=catalogue_ok and rig.scale.x>1.4
		if id=="rice_frost":catalogue_ok=catalogue_ok and actor.input_locked and hub.is_world_gag_locked()
		print("CATALOG ",id," rig scale=",rig.scale," social=",actor.get_meta("lobby_social_zone",false)," ok=",catalogue_ok)
		if OS.get_cmdline_user_args().has("--capture") and id in visual_ids:
			await RenderingServer.frame_post_draw
			var screen:=get_viewport().get_texture().get_image()
			screen.save_png("/tmp/lotus-gag-"+id+".png")
		hub._clear_gag(actor)
		await frames(1)
		catalogue_ok=catalogue_ok and not actor.has_meta("oyster_gag") and rig.scale.is_equal_approx(Vector2.ONE)
	var previous:Vector2=actor.global_position
	hub._start_gag(actor,"night_vermouth",true)
	var night:Node2D=hub._active_gags.get(actor.get_instance_id())
	if is_instance_valid(night):
		night.age=1.6;hub._tick_gags(.01)
		catalogue_ok=catalogue_ok and night.teleported and actor.global_position.distance_to(previous)>=35. and lobby.is_in_blue_oyster(actor) and lobby._bar_room.is_clear_local(actor.global_position-lobby._bar_room.global_position)
	else:catalogue_ok=false
	hub._clear_gag(actor)
	hub._start_gag(actor,"black_tide",true)
	catalogue_ok=catalogue_ok and hub.is_blackout_active()
	hub._finish_blackout()
	await frames(2)
	catalogue_ok=catalogue_ok and not actor.input_locked and actor.health==health_before
	print("CATALOG_END reopened=",reopened_ok," catalog=",catalogue_ok," locked=",actor.input_locked," gag=",actor.has_meta("oyster_gag"))
	check(reopened_ok and catalogue_ok,"sober resets, all 12 world gags clean up and new blackout is nonlethal")
	print("DRINK_ACCESS_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
