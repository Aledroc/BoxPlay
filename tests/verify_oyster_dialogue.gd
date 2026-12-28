extends Node
## Run only with an isolated Documents/profile root.
func _ready()->void:
	var sd=get_node("/root/SaveData")
	var qa_root:=OS.get_environment("BLACK_LOTUS_QA_PROFILE_ROOT").simplify_path()
	assert(not qa_root.is_empty() and ProjectSettings.globalize_path(sd.SAVE_PATH).simplify_path().begins_with(qa_root+"/"))
	sd.progress.erase("oyster_bar")
	var scene=OysterTavernScene.new()
	add_child(scene)
	scene.set_player_skin("bambo")
	for npc in OysterLoreData.NPCS:
		assert(npc.chapters.size()==6)
		for chapter in npc.chapters:
			assert(chapter.lines.size()>=3)
			var speakers:Dictionary={}
			for line in chapter.lines:
				assert(not str(line.text).is_empty())
				speakers[line.speaker]=true
			assert(speakers.has("npc") and speakers.has("player"))
		scene.open_talk(npc.id,"БАМБО")
		assert(is_instance_valid(scene._npc_portrait) and scene._npc_portrait.part_count()==15)
		assert(scene._npc_portrait._skin==({"counter":"oyster_counter","mai_lan":"oyster_ripple","filing":"oyster_filing","seam":"oyster_seam"}[npc.id]))
		assert(scene._chapter_idx==0 and scene._current_meta().speaker=="npc")
		scene._advance()
		assert(scene._text_lbl.visible_characters==scene._current_line().length())
		scene._advance()
		assert(scene._current_meta().speaker=="player")
		assert(scene._speaker_lbl.text=="БАМБО")
		scene._close()
		assert(sd.get_oyster_available_chapter(npc.id)==0)
		scene.open_talk(npc.id,"БАМБО")
		while scene.visible:scene._advance()
		assert(sd.get_oyster_available_chapter(npc.id)==-1)
		scene.open_talk(npc.id,"БАМБО")
		assert(scene._chapter_idx==-1 and scene._current_meta().speaker=="npc")
		scene._close()
	assert(not sd.record_oyster_operation_result(false,[1],1,false))
	assert(not sd.record_oyster_operation_result(true,[2],1,false))
	assert(sd.record_oyster_operation_result(true,[1],1,false))
	for npc in OysterLoreData.NPCS:assert(sd.get_oyster_available_chapter(npc.id)==1)
	# Physical new NPCs have door-connected approaches and do not consume chairs.
	var room:=BlueOysterRoom.new()
	add_child(room)
	assert(room.npc_rigs.size()==4 and room.player_seats.size()==8)
	assert(room.seat_measurements.size()==1)
	for measurement in room.seat_measurements:
		assert(float(measurement.pelvis_error)<1.,str(measurement.npc)+" seat contact")
		for error in measurement.sole_errors:assert(float(error)<1.5,str(measurement.npc)+" sole contact")
	for rig in room.npc_rigs:
		for part in rig._parts.values():
			assert(part.scale.is_equal_approx(Vector2.ONE/rig._art_density),"NPC art density in seated pose")
	assert(room._door_reachable.size()>=105)
	var actor:=Node2D.new()
	add_child(actor)
	for id in room.STORY_NPCS:
		var found:=false
		for cell in room._door_reachable:
			actor.global_position=room.global_position+Vector2(cell)*room.WALK_CELL
			if room.near_story_npc(actor)==id:found=true;break
		assert(found)
	for i in room.player_seats.size():
		var found:=false
		for cell in room._door_reachable:
			var d:=Vector2(cell).distance_to(Vector2(room.player_seats[i].position)/room.WALK_CELL)*room.WALK_CELL
			if d>=17. and d<=49.:found=true;break
		assert(found)
	actor.queue_free()
	room.queue_free()
	# Every selectable mask has game-specific banter, plus loss/pressure/win.
	for skin in LoreData.CHARACTERS:
		for game in ["duel","cards","foam","fate"]:
			var bark:Dictionary=OysterLoreData.get_banter(skin,game,"start")
			assert(not str(bark.text).is_empty() and bark.speaker==LoreData.get_character(skin).callsign)
			for event in ["pressure","win","lose"]:assert(not str(OysterLoreData.get_banter(skin,game,event).text).is_empty())
	var stage=preload("res://ui/delta9_stage.gd").new()
	stage.skins=["bambo","gijoe"]
	add_child(stage)
	stage.setup("bambo",null,true)
	stage.play_banter("duel","start",0,true)
	assert(stage.caption.get_parsed_text().begins_with("БАМБО"))
	var serial:int=stage._banter_serial
	assert(serial==1)
	stage.play_banter("duel","pressure",1)
	assert(stage.caption.get_parsed_text().begins_with("ДЖО-68") and stage._banter_serial==serial+1)
	for game in ["duel","cards","foam","fate"]:
		for who in stage.skins.size():
			var exchange:Array[Dictionary]=stage.result_banter_lines(game,who)
			assert(exchange.size()==2 and exchange[0].seat==who and exchange[0].event=="win")
			assert(exchange[1].seat!=who and exchange[1].event=="lose")
			assert(exchange[0].line.text!=exchange[1].line.text)
	# Run the real cinematic queue once: winner's caption, then loser's.
	stage.play_result_banter("duel",1)
	await get_tree().create_timer(.75).timeout
	assert(stage.caption.get_parsed_text().begins_with("ДЖО-68"),"winner speaks first")
	var winner_line:Dictionary=OysterLoreData.get_banter("gijoe","duel","win")
	var hold:=maxf(clampf(str(winner_line.text).length()*.042+1.6,2.4,5.2),preload("res://ui/lore_voice.gd").length_for(str(winner_line.voice_key))+.25)
	await get_tree().create_timer(hold+.35).timeout
	assert(stage.caption.get_parsed_text().begins_with("БАМБО"),"loser answers second")
	stage.skins=["bambo","gijoe","bond","chief"]
	var exchange4:Array[Dictionary]=stage.result_banter_lines("cards",2)
	assert(exchange4.size()==4 and exchange4[0].seat==2)
	for i in range(1,4):assert(exchange4[i].event=="lose")
	stage.queue_free()
	var seen:Dictionary={}
	for skin in OysterLoreData.GAME_BANTER:
		for game in ["duel","cards","foam","fate"]:
			for event in ["win","lose"]:
				var line:Dictionary=OysterLoreData.get_banter(skin,game,event)
				assert(not seen.has(line.text),line.text);seen[line.text]=true
	assert(seen.size()==120)
	print("OYSTER_DIALOGUE_OK: 24 chapters, 4 personal gates, alternating speakers, explicit skip, incomplete chapter not consumed; 14 masks across all mini-games")
	scene.queue_free()
	await get_tree().process_frame
	get_tree().quit()
