extends Node
## A local playback voice. State contains only a track ID and clock; audio
## bytes stay on the listener's machine. Dedicated filter never alters SFX.
const Catalog=preload("res://effects/field_music_catalog.gd")
signal track_ended
var track_id:=""
var age:=0.
var _player:=AudioStreamPlayer.new()
var _filter:AudioEffectLowPassFilter
var _bus_name:=""
var _gain:=0.
var _cutoff:=20000.
var _end_notified:=false
var _voice_ready:=false

func _ready()->void:
	add_child(_player)
	_player.volume_db=-80.
	_voice_ready=true

func _ensure_bus()->void:
	if not _bus_name.is_empty():return
	_bus_name="FieldRadio_%d"%get_instance_id()
	AudioServer.add_bus()
	var index:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(index,_bus_name)
	AudioServer.set_bus_send(index,"Music" if AudioServer.get_bus_index("Music")>=0 else "Master")
	_filter=AudioEffectLowPassFilter.new()
	_filter.cutoff_hz=20000.
	AudioServer.add_bus_effect(index,_filter)
	_player.bus=_bus_name

func _exit_tree()->void:
	_player.stop()
	if not _bus_name.is_empty():
		var index:=AudioServer.get_bus_index(_bus_name)
		if index>0:AudioServer.remove_bus(index)

func select(id:String,position:=0.)->void:
	if not _voice_ready:return
	track_id=id
	age=maxf(0.,position)
	_end_notified=false
	if id.is_empty():return # _process fades the previous record to silence.
	_player.stop()
	_player.stream=null
	_player.volume_db=-65.
	var clip:=Catalog.load_track(id)
	if clip==null:return
	# Imported files may have looping enabled; radio advances its own queue.
	clip=clip.duplicate() as AudioStream
	if clip is AudioStreamOggVorbis or clip is AudioStreamMP3:clip.set("loop",false)
	elif clip is AudioStreamWAV:clip.set("loop_mode",AudioStreamWAV.LOOP_DISABLED)
	_ensure_bus()
	_player.stream=clip
	if age<clip.get_length():_player.play(age)

func sync(id:String,position:float)->void:
	if id!=track_id:
		select(id,position)
		return
	if absf(age-position)>.65:
		age=maxf(0.,position)
		if _player.stream and age<_player.stream.get_length():
			if _player.playing:_player.seek(age)
			else:_player.play(age)

func set_audibility(gain:float,cutoff:float)->void:
	_gain=clampf(gain,0.,1.)
	_cutoff=clampf(cutoff,250.,20000.)

func _process(delta:float)->void:
	if track_id.is_empty():
		if _player.playing:
			_player.volume_db=move_toward(_player.volume_db,-80.,delta*90.)
			if _player.volume_db<=-75.:
				_player.stop()
				_player.stream=null
		return
	age+=delta
	var sm:=get_node_or_null("/root/SoundManager")
	var volume:=float(sm.music_volume) if sm and sm.music_active else 0.
	# The Music bus already applies the global slider exactly once.
	var target:=linear_to_db(maxf(.0001,_gain))
	_player.volume_db=move_toward(_player.volume_db,target,delta*36.) if volume>0. else -80.
	if _filter:_filter.cutoff_hz=lerpf(_filter.cutoff_hz,_cutoff,1.-exp(-delta*8.))
	if _player.stream and age>=_player.stream.get_length() and not _end_notified:
		_end_notified=true
		track_ended.emit()
