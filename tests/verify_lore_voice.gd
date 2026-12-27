extends Node
const Voice=preload("res://ui/lore_voice.gd")
const Data=preload("res://assets/voices/lore_manifest.gd")
func _ready()->void:
	# Verify every live story line for every possible selected operative.
	var expected:=0
	for npc in OysterLoreData.NPCS:
		var lines:Array=[]
		for chapter in npc.chapters:lines.append_array(chapter.lines)
		lines.append_array(npc.repeat_lines)
		lines.append({"speaker":"npc","text":npc.refuse_mug_line})
		for line in lines:
			var variants:Array=LoreData.CHARACTERS.keys() if line.speaker=="player" or "{PLAYER}" in str(line.text) else [""]
			for skin in variants:
				var callsign:=str(LoreData.CHARACTERS[skin].callsign) if skin!="" else "БОЕЦ"
				var text:=OysterLoreData.resolve_line(str(line.text),callsign)
				var speaker:=str(skin) if line.speaker=="player" else str(npc.id)
				var key:=Voice.key_for(speaker,text)
				assert(not key.is_empty() and Data.CLIPS[key].timing_source=="fish_word_alignment",speaker+": "+text)
				expected+=1
	for skin in OysterLoreData.GAME_BANTER:
		for event in ["duel","cards","foam","fate","win","pressure","tie"]:
			var key:="banter_%s_%s"%[skin,event]
			assert(Data.CLIPS.has(key),key)
			expected+=1
	assert(expected==665)
	var result_count:=0
	for skin in OysterLoreData.GAME_BANTER:
		for game in ["duel","cards","foam","fate"]:
			for event in ["win","lose"]:
				var row:=OysterLoreData.get_banter(skin,game,event)
				assert(Data.CLIPS.has(row.voice_key) and Data.CLIPS[row.voice_key].text==row.text,row.voice_key)
				result_count+=1
	assert(result_count==120)
	var checked:=0
	var timed:=0
	for key in Data.CLIPS:
		var entry:Dictionary=Data.CLIPS[key]
		var clip:=Voice.load_clip(str(key))
		assert(clip!=null and clip.get_length()>.2,key)
		assert(absf(clip.get_length()-float(entry.duration))<.32,key)
		var last_time:=-1.
		var last_chars:=-1
		for point in entry.timings:
			assert(float(point[0])>=last_time and float(point[0])<=float(entry.duration)+.03,key)
			assert(int(point[1])>=last_chars and int(point[1])<=str(entry.text).length(),key)
			last_time=float(point[0]);last_chars=int(point[1])
		assert(last_chars==str(entry.text).length(),key)
		if entry.timing_source=="fish_word_alignment":timed+=1
		checked+=1
	assert(timed==878 and checked==950)
	var camp:=preload("res://scripts/camp_npc_data.gd")
	for id in camp.ACTORS:
		for line in camp.ACTORS[id].lines:
			if line.speaker=="npc":assert(not Voice.key_for(id,line.text).is_empty(),line.text)
			else:
				for skin in LoreData.CHARACTERS:assert(not Voice.key_for(skin,line.text).is_empty(),line.text)
	for who in OysterLoreData.IDLE_LINES:
		for line in OysterLoreData.IDLE_LINES[who]:assert(not Voice.key_for(str(who),str(line)).is_empty(),line)
	for line in OysterLoreData.BARTENDER_TOASTS:assert(not Voice.key_for("counter",line).is_empty(),line)
	var caption:=RichTextLabel.new()
	caption.bbcode_enabled=true
	caption.text="Садись, КОРОБОЧНЫЙ. На этой доске нет фамилий. Только количество ушедших и вернувшихся."
	caption.size=Vector2(640,100)
	add_child(caption)
	SoundManager.sound_active=true;SoundManager.sfx_volume=.5
	var key:=Voice.key_for("counter",caption.text)
	assert(key=="story_counter_0_boxhead")
	assert(Voice.say(caption,key,true)>0.)
	assert(Voice.is_speaking(caption))
	assert(caption.has_meta("lore_intonation"))
	assert(caption.get_parsed_text().begins_with("Садись"))
	await get_tree().create_timer(.7).timeout
	assert(caption.visible_characters>0 and caption.visible_characters<caption.get_total_character_count())
	Voice.silence(caption,true)
	assert(not Voice.is_speaking(caption))
	assert(caption.visible_ratio>=.999)
	assert(Voice.say(caption,key,true)>0.)
	SoundManager.sfx_volume=0.
	await get_tree().process_frame
	await get_tree().process_frame
	assert(Voice.is_speaking(caption))
	Settings.voice_volume=0.
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index("Voice")))
	Voice.silence(caption,true)
	Settings.voice_volume=.90
	SoundManager.sfx_volume=.5
	print("LORE_VOICE_OK clips=",checked," timed=",timed," speech clock, intonation effect, word mapping, mute and skip")
	caption.queue_free()
	await get_tree().process_frame
	get_tree().quit()
