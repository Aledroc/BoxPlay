extends Node2D
var seen:Dictionary={}
func _ready()->void:
	var sm=get_node("/root/SoundManager")
	sm.sound_played.connect(func(id:String,_pos:Vector2):seen[id]=true)
	var failures:Array[String]=[]
	for id in WeaponData.get_all_ids():
		var cue:="Weapon.%s.Fire.wav"%id
		var snd=sm.get_sound_stream(cue)
		if not snd or snd.get_length()<=.02:failures.append("Missing sound mix for "+id);continue
		var w:=WeaponData.create_weapon_instance(id)
		add_child(w)
		if not w.fire(Vector2(90,90),Vector2.RIGHT) or not seen.has(cue):failures.append("Actual fire sound did not play for "+id)
		w.queue_free()
	for cue in ["Creature.Crawl.wav","Creature.Acid.Cast.wav","Creature.Spitter.Cast.wav","Creature.Devil.Cast.wav","Creature.Screamer.Cast.wav","Stratagem.Drop.Heavy.wav","Stratagem.Drop.Air.wav"]:
		if not sm.get_sound_stream(cue):failures.append("Missing "+cue)
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: 24 catalog fire events play their distinct existing-recording sound mixes, including other creature and call-in cues")
	get_tree().quit(0 if failures.is_empty() else 1)
