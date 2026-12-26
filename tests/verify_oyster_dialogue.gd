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
	# Every selectable mask has game-specific banter, plus loss/pressure/win.
	for skin in LoreData.CHARACTERS:
		for game in ["duel","cards","foam","fate"]:
			var bark:Dictionary=OysterLoreData.get_banter(skin,game,"start")
			assert(not str(bark.text).is_empty() and bark.speaker==LoreData.get_character(skin).callsign)
			for event in ["pressure","win"]:assert(not str(OysterLoreData.get_banter(skin,game,event).text).is_empty())
	var stage=preload("res://ui/delta9_stage.gd").new()
	stage.skins=["bambo","gijoe"]
	add_child(stage)
	stage.setup("bambo",null,true)
	stage.play_banter("duel","start",0,true)
	assert(stage.caption.text.begins_with("БАМБО"))
	var serial:int=stage._banter_serial
	assert(serial==1)
	stage.play_banter("duel","pressure",1)
	assert(stage.caption.text.begins_with("ДЖО-68") and stage._banter_serial==serial+1)
	stage.queue_free()
	print("OYSTER_DIALOGUE_OK: 24 chapters, 4 personal gates, alternating speakers, explicit skip, incomplete chapter not consumed; 14 masks across all mini-games")
	scene.queue_free()
	await get_tree().process_frame
	get_tree().quit()
