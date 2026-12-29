class_name AmbientSoundscape
extends Node

## These are existing licensed field recordings, not generated audio.
## Campfire remains positional (EnvironmentFire), never a blanket ambience.
const SOURCES := ["jungle","insects","swamp","nightjar","bird"]
# Distinct habitats: rainforest canopy, open rice birds, marsh frogs, sparse
# dry rocks, open scrub, and damp river margins. Avoid layering every file
# at the same volume; quiet layers are actually paused after a crossfade.
const DAY_MIX:Dictionary={
	"jungle":[.36,.055,0.,0.,.10],
	"rice_paddy":[.035,.10,.045,0.,.28],
	"swamp":[.08,.055,.34,0.,.03],
	"rocks":[0.,.055,0.,0.,.085],
	"clearing":[.09,.12,0.,0.,.22],
	"shore":[.075,.035,.16,0.,.075],
	"camp":[.12,.025,0.,0.,.085],
}
const NIGHT_MIX:Dictionary={
	"jungle":[.14,.28,0.,.14,0.],
	"rice_paddy":[.015,.15,.13,.025,0.],
	"swamp":[.045,.17,.34,.025,0.],
	"rocks":[0.,.13,0.,.025,0.],
	"clearing":[.025,.22,0.,.06,0.],
	"shore":[.035,.095,.23,.015,0.],
	"camp":[.035,.10,0.,.045,0.],
}
const SILENT_GAIN:=.0005
var _layers: Dictionary = {}
var _biome: String = "jungle"
var _dark: float = 0.0
var _camp: bool = false
var _threat: float = 0.0

func configure(biome: String, camp: bool = false) -> void:
	_biome = biome.to_lower()
	_camp = camp
	for key in SOURCES:
		if _layers.has(key):continue
		var path: String = "res://assets/sounds/ambient/" + str(key) + ".ogg"
		if not ResourceLoader.exists(path):continue
		var original := load(path) as AudioStreamOggVorbis
		if not original:continue
		var stream := original.duplicate() as AudioStreamOggVorbis
		stream.loop = true
		var layer := AudioStreamPlayer.new()
		layer.name = key.capitalize()
		layer.stream = stream
		layer.bus = "Environment" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		layer.volume_db = -80.0
		add_child(layer)
		layer.play()
		layer.stream_paused=true
		_layers[key] = layer

func set_local_biome(biome:String)->void:
	_biome=biome.to_lower()

func set_darkness(value: float) -> void:
	_dark = clampf(value,0.0,1.0)

func set_local_threat(value:float)->void:
	_threat=clampf(value,0.,1.)

func _mix_key()->String:
	if _camp:return "camp"
	if _biome.contains("rice"):return "rice_paddy"
	if _biome.contains("swamp"):return "swamp"
	if _biome.contains("mount") or _biome.contains("ridge"):return "rocks"
	return _biome if DAY_MIX.has(_biome) else "jungle"

func _process(delta: float) -> void:
	var sound := get_node_or_null("/root/SoundManager")
	var master := 1.0 if sound and sound.sound_active and sound.sfx_volume > 0. else 0.0
	var mix:=_mix_key()
	var day:Array=DAY_MIX[mix]
	var night:Array=NIGHT_MIX[mix]
	var smooth:=1.-exp(-maxf(delta,0.)*2.7)
	for i in SOURCES.size():
		var layer:=_layers.get(SOURCES[i]) as AudioStreamPlayer
		if not is_instance_valid(layer):continue
		var target:=lerpf(float(day[i]),float(night[i]),_dark)*master
		# Nearby real infected suppress the wildlife, not the entire environment.
		var retreat:float=[.82,.48,.72,.36,.33][i]
		target*=lerpf(1.,retreat,_threat)
		if master<=0.:
			# Global SFX mute must stop independent ambient voices immediately.
			layer.volume_db=-80.
			layer.stream_paused=true
			continue
		var current:=0. if layer.stream_paused else db_to_linear(layer.volume_db)
		var next:=lerpf(current,target,smooth)
		if target<=SILENT_GAIN and next<=SILENT_GAIN:
			layer.volume_db=-80.
			layer.stream_paused=true
		else:
			layer.volume_db=linear_to_db(maxf(next,.0001))
			layer.stream_paused=false
