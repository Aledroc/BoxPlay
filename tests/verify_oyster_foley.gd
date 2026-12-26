extends Node
## Real bar stage events must share volume/mute and never replay on repeated state.
func _ready()->void:
	var sm=get_node("/root/SoundManager")
	sm.sound_active=true;sm.sfx_volume=1.
	var events:Array[String]=[]
	sm.sound_played.connect(func(id:String,_pos:Vector2):events.append(id))
	var stage=preload("res://ui/delta9_stage.gd").new()
	add_child(stage)
	for kind in stage.BAR_FOLEY:
		for variant in stage.BAR_FOLEY[kind]:
			var id="bar/"+variant+".ogg"
			assert(sm.get_sound_stream(id)!=null)
		stage.sound(kind)
		assert(events.back().begins_with("bar/"))
	stage.sound("card")
	var first:String=events.back()
	stage.sound("card")
	assert(first!=events.back())
	var before:=events.size()
	sm.sound_active=false
	stage.sound("pour")
	assert(events.size()==before)
	sm.sound_active=true
	sm.sfx_volume=0.
	stage.sound("sip")
	assert(events.size()==before)
	stage.room.free()
	stage.camera.free()
	stage.free()
	sm.stop_all_sfx()
	print("OYSTER_FOLEY_OK: 11 streams, alternating card takes, SFX mute and zero-volume")
	get_tree().quit()
