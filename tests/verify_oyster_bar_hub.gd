extends Node

func _ready() -> void:
	var failures := 0
	if OysterLoreData.NPCS.size() != 4:
		print("FAIL: expected 4 NPCs, got %d" % OysterLoreData.NPCS.size())
		failures += 1
	if OysterLoreData.DRINKS.size() != 11:
		print("FAIL: expected 11 drinks, got %d" % OysterLoreData.DRINKS.size())
		failures += 1
	if OysterLoreData.BUFFS.size() != 12:
		print("FAIL: expected 12 buffs, got %d" % OysterLoreData.BUFFS.size())
		failures += 1
	if OysterLoreData.MAX_MUGS_PER_LOBBY != 3:
		print("FAIL: expected MAX_MUGS_PER_LOBBY=3")
		failures += 1

	var hub := OysterBarHub.new()
	add_child(hub)
	var actions := [0,0,0]
	hub.invite_declined.connect(func():actions[0]+=1)
	hub.waiting_cancelled.connect(func():actions[1]+=1)
	hub.spectate_requested.connect(func():actions[2]+=1)
	hub.set_waiting(4.5)
	if hub._invite_accept.visible or hub._invite_cancel.text!="ОТМЕНИТЬ" or hub._offer_time_left!=4.5:
		print("FAIL: waiting controls")
		failures += 1
	hub._invite_cancel.pressed.emit()
	hub.set_offer("АРМРЕСТЛИНГ","Боец #2",3.0)
	if not hub._invite_accept.visible or hub._invite_cancel.text!="ОТКАЗАТЬСЯ":
		print("FAIL: invite controls not restored")
		failures += 1
	hub._invite_cancel.pressed.emit()
	hub.set_watch_available(true)
	if not hub._watch_btn.visible:
		print("FAIL: spectate control")
		failures += 1
	hub._watch_btn.pressed.emit()
	hub.set_watch_available(false)
	if actions!=[1,1,1] or hub._watch_btn.visible:
		print("FAIL: distinct invite, cancellation and spectate signals")
		failures += 1

	hub.set_offer("АРМРЕСТЛИНГ", "Боец #2", 12.0)
	hub.open_npc_talk("counter")
	hub.open_npc_drinks("mai_lan")
	hub.clear_offer()

	var duel: Control = preload("res://ui/oyster_duel.gd").new()
	duel.skin = "rambo"
	duel.skins = ["rambo", "swat"]
	add_child(duel)
	if not is_instance_valid(duel._player_rig) or not is_instance_valid(duel._rival_rig):
		print("FAIL: duel rigs missing")
		failures += 1
	# Both chair and character must face the same isometric table axis.
	var duel_seats: Array = duel.stage.room.player_seats
	if duel_seats.size()!=2 or duel_seats[0].direction!=7 or duel_seats[1].direction!=3:
		print("FAIL: duel chair perspective")
		failures += 1
	elif duel_seats[0].position.y<=duel_seats[1].position.y:
		print("FAIL: local player is not in the foreground")
		failures += 1
	duel.start_round()
	duel.shared=true
	duel.elapsed=3.
	for value in [-1.,-.5,0.,.5,1.]:
		duel.balance=value
		duel.goal=value
		duel._process(0.)
		var palms:Array[Vector2]=[]
		for i in 2:
			var rig=duel.stage.actors[i]
			var side:String=duel.stage.HANDS[duel.stage.lanes[i]]
			palms.append(rig._palm_world(side))
			var unit:float=rig._skeleton.global_scale.x
			for segments in [["upper_arm_","forearm_"],["forearm_","hand_"]]:
				var length:float=rig._bones[segments[0]+side].global_position.distance_to(rig._bones[segments[1]+side].global_position)
				var base:float=Vector2(rig._bases[segments[1]+side]).length()*unit
				if absf(length/base-1.)>.04:failures+=1
		if palms[0].distance_to(palms[1])>3.:failures+=1
	duel.sync({"time": 1.2, "balance": 0.35})
	duel.finish("ПОБЕДА!")

	var uno: Control = preload("res://ui/delta9_table.gd").new()
	add_child(uno)
	if not uno.has_method("call_uno_self") or not uno.has_method("catch_uno_opponent"):
		print("FAIL: UNO callout methods missing")
		failures += 1

	# Проверка визуальных эффектов для всех 10 напитков
	for d in OysterLoreData.DRINKS:
		var vis := OysterLoreData.get_drink_visual(String(d.get("id", "")))
		if not vis.has("tint") or not vis.has("sway") or not vis.has("chroma") or not vis.has("double_vision") or not vis.has("vignette"):
			print("FAIL: invalid visual for drink %s" % String(d.get("id", "")))
			failures += 1

	# Host supplies three unique alphanumeric keys, not a hidden fourth Space key.
	var foam: Control = preload("res://ui/oyster_party.gd").new()
	foam.mode = "foam"
	foam.skin = "boxhead"
	foam.names = ["Игрок 1", "Игрок 2"]
	foam.seat = 0
	add_child(foam)
	var authority=preload("res://world/rooms/oyster_party_rules.gd").new("foam",2)
	authority.advance(3.+2*authority.POUR_SECONDS+.1)
	foam.sync(authority.snapshot())
	if foam.active_keys.size()!=3 or foam.controls.get_child_count()!=3:
		failures+=1
	for key in foam.active_keys:
		if not ((key>=KEY_A and key<=KEY_Z) or (key>=KEY_0 and key<=KEY_9)):
			failures+=1
	if not is_instance_valid(foam.bartender.rig) or not is_instance_valid(foam.bartender.pitcher):
		print("FAIL: foam bartender or pitcher missing")
		failures += 1

	print("OYSTER_BAR_HUB_RESULT failures=%d" % failures)
	await get_tree().process_frame
	get_tree().quit(failures)
