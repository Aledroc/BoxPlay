class_name AmbientSoundscape
extends Node

## Real public-domain/CC0 recordings, not procedural audio. Track-specific
## gains crossfade without restarts. License details accompany each file.
const SOURCES := ["jungle","insects","swamp","nightjar","bird","campfire"]
var _layers: Dictionary = {}
var _biome: String = "jungle"
var _dark: float = 0.0
var _camp: bool = false

func configure(biome: String, camp: bool = false) -> void:
	_biome = biome.to_lower()
	_camp = camp
	for key in SOURCES:
		if key == "campfire":
			continue
		var path: String = "res://assets/sounds/ambient/" + str(key) + ".ogg"
		if not ResourceLoader.exists(path):
			continue
		var original := load(path) as AudioStreamOggVorbis
		if not original:
			continue
		var stream := original.duplicate() as AudioStreamOggVorbis
		stream.loop = true
		var layer := AudioStreamPlayer.new()
		layer.name = key.capitalize()
		layer.stream = stream
		layer.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		layer.volume_db = -60.0
		add_child(layer)
		layer.play()
		_layers[key] = layer

func set_local_biome(biome:String)->void:
	_biome=biome.to_lower()

func set_darkness(value: float) -> void:
	_dark = clampf(value,0.0,1.0)

func _process(delta: float) -> void:
	var sound := get_node_or_null("/root/SoundManager")
	var master := float(sound.sfx_volume) if sound and sound.sound_active else 0.0
	var wet := _biome.contains("swamp") or _biome.contains("rice")
	var shore := _biome=="shore"
	var open := _biome.contains("mount") or _biome.contains("ridge") or _biome=="rocks" or _biome=="clearing" or shore
	var amounts := {
		"jungle": lerpf(0.35 if not wet and not open else 0.15 if open else 0.17,0.08,_dark),
		"bird": lerpf(0.15 if not open else 0.25,0.01,_dark),
		"insects": lerpf(0.05,0.27 if not wet else 0.17,_dark),
		"swamp": lerpf(0.12 if shore else 0.03 if not wet else 0.20,0.13 if shore else 0.25 if wet else 0.04,_dark),
		"nightjar": lerpf(0.0,0.12,_dark),
		"campfire":0.14 if _camp else 0.0
	}
	for key in _layers:
		var layer := _layers[key] as AudioStreamPlayer
		var gain := float(amounts[key])*master*(0.62 if _camp else 1.0)
		var db := linear_to_db(maxf(gain,0.0001))
		layer.volume_db = move_toward(layer.volume_db,db,delta*24.0)
