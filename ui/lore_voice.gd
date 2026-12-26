extends AudioStreamPlayer
## One local, prerecorded voice channel. Audio playback is the subtitle clock.
const DATA=preload("res://assets/voices/lore_manifest.gd")
const ROOT="res://assets/voices/lore/"
const BANK_ROOT="res://assets/voices/banks/"
class IntonationEffect extends RichTextEffect:
	var bbcode="voice_shake"
	var intensity:=0.0
	func _process_custom_fx(fx:CharFXTransform)->bool:
		var phase:=float(fx.relative_index)*1.71+fx.elapsed_time*34.0
		fx.offset+=Vector2(sin(phase*1.17),cos(phase*.91))*intensity
		return true
static var _active:AudioStreamPlayer
var _caption:Control
var _effect:IntonationEffect
var _clip:Dictionary={}
var _envelope:=PackedByteArray()
var _typing:=false
var _prefix:=0
var _last_count:=0
var _mood:=1.0
var _saved_rotation:=0.0
var _original_text:=""

static func key_for(speaker:String,line:String)->String:
	return str(DATA.BY_TEXT.get(speaker+"\n"+line,""))

static func length_for(key:String)->float:
	return float(DATA.CLIPS.get(key,{}).get("duration",0.))

static func load_clip(key:String)->AudioStreamOggVorbis:
	if not DATA.CLIPS.has(key):return null
	var bank:=str(DATA.CLIPS[key].get("bank",""))
	if not bank.is_empty():
		var reader:=ZIPReader.new()
		if reader.open(BANK_ROOT+bank+".zip")==OK:
			var bytes:=reader.read_file(key+".ogg")
			reader.close()
			if not bytes.is_empty():return AudioStreamOggVorbis.load_from_buffer(bytes)
	var path:=ROOT+key+".ogg"
	return load(path) as AudioStreamOggVorbis if ResourceLoader.exists(path) else null

static func say(caption:Control,key:String,typing:bool=false,prefix:int=0,mood:String="quiet")->float:
	stop_current()
	if not is_instance_valid(caption) or not DATA.CLIPS.has(key) or not SoundManager.sound_active or SoundManager.sfx_volume<=0.:return 0.
	var clip:=load_clip(key)
	if clip==null:return 0.
	var voice:=new()
	voice._caption=caption
	voice._clip=DATA.CLIPS[key]
	voice._envelope=Marshalls.base64_to_raw(str(voice._clip.get("envelope","")))
	voice._typing=typing
	voice._prefix=prefix
	voice._mood=float({"angry":1.45,"tense":1.2,"amused":1.0,"warm":.8,"dry":.8,"quiet":.68}.get(mood,1.))
	voice._saved_rotation=caption.rotation
	if caption is RichTextLabel:
		var effect:IntonationEffect=caption.get_meta("lore_intonation") if caption.has_meta("lore_intonation") else null
		if effect==null:
			effect=IntonationEffect.new()
			caption.install_effect(effect)
			caption.set_meta("lore_intonation",effect)
		voice._effect=effect
		if not caption.text.begins_with("[voice_shake]"):
			caption.text="[voice_shake]"+caption.text+"[/voice_shake]"
	voice._original_text=caption.text
	if typing:caption.visible_characters=prefix
	voice.bus=&"SFX" if AudioServer.get_bus_index("SFX")>=0 else &"Master"
	voice.volume_db=linear_to_db(SoundManager.sfx_volume)
	voice.stream=clip
	caption.add_child(voice)
	_active=voice
	voice.finished.connect(voice.cancel.bind(true))
	voice.play()
	return clip.get_length()

static func stop_current()->void:
	if is_instance_valid(_active):_active.cancel(false)

static func silence(caption:Control,reveal:bool=false)->void:
	if is_instance_valid(_active) and _active._caption==caption:_active.cancel(reveal)

static func is_speaking(caption:Control)->bool:
	return is_instance_valid(_active) and _active._caption==caption and _active.playing

static func caption_count(caption:Control)->int:
	return int(caption.visible_characters) if is_instance_valid(caption) else 0

func cancel(reveal:bool=false)->void:
	stop()
	set_process(false)
	if is_instance_valid(_caption):
		if reveal and _typing:_caption.visible_ratio=1.
		if _effect!=null:_effect.intensity=0.
		_caption.rotation=_saved_rotation
	if _active==self:_active=null
	queue_free()

static func count_at(meta:Dictionary,t:float)->int:
	var timeline:Array=meta.get("timings",[])
	var previous_time:=0.
	var previous_count:=0
	for point in timeline:
		var time:=float(point[0]);var count:=int(point[1])
		if t<time:
			return int(lerpf(float(previous_count),float(count),clampf((t-previous_time)/maxf(.001,time-previous_time),0.,1.)))
		previous_time=time;previous_count=count
	return str(meta.get("text","")).length()

func _process(_delta:float)->void:
	if not is_instance_valid(_caption) or not _caption.is_visible_in_tree() or _caption.text!=_original_text or not SoundManager.sound_active or SoundManager.sfx_volume<=0.:
		cancel(true);return
	volume_db=linear_to_db(SoundManager.sfx_volume)
	var t:=maxf(0.,get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency())
	if _typing:
		_last_count=maxi(_last_count,count_at(_clip,t))
		_caption.visible_characters=_prefix+_last_count
	var i:=int(t*25.)
	var vowel:=float(_envelope[i])/255. if i<_envelope.size() else 0.
	var target:=pow(vowel,1.7)*3.2*_mood
	if _effect!=null:_effect.intensity=lerpf(_effect.intensity,target,.36)
	else:_caption.rotation=_saved_rotation+sin(t*43.)*target*.0018
