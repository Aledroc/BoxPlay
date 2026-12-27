class_name VehicleAudio
extends AudioStreamPlayer2D

## Recorded jeep motor; the existing heavy vehicle loop remains unchanged.
## Pitch and level follow movement; inactive vehicles are silent.
var heavy:bool=false
var body:CharacterBody2D
func _ready()->void:
	body=get_parent() as CharacterBody2D
	var path:="res://assets/sounds/jeep_engine_loop.wav" if heavy else "res://assets/sounds/jeep_engine_recorded.wav"
	var original:=load(path) as AudioStreamWAV
	if not original:return
	var clip:=original.duplicate() as AudioStreamWAV
	clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
	clip.loop_begin=0
	clip.loop_end=maxi(1,roundi(original.get_length()*original.mix_rate))
	stream=clip
	bus="Environment" if AudioServer.get_bus_index("SFX")>=0 else "Master"
	max_distance=400.0
	volume_db=-65.0
func _process(delta:float)->void:
	if not is_instance_valid(body) or not stream:return
	var occupied:=is_instance_valid(body.get("driver")) and not bool(body.get("is_dead"))
	var sm:=get_node_or_null("/root/SoundManager")
	var master:=1.0 if sm and sm.sound_active and sm.sfx_volume > 0. else 0.0
	var speed:=clampf(body.velocity.length()/300.0,0.0,1.0)
	if master<=0.0:
		volume_db=-65.0
		if playing:stop()
		return
	if occupied and not playing:play()
	var gain:=master*(lerpf(.18,.48,speed) if heavy else lerpf(.24,.60,smoothstep(0.0,1.0,speed))) if occupied else 0.0
	volume_db=move_toward(volume_db,linear_to_db(maxf(gain,.0001)),delta*36.0)
	pitch_scale=lerpf(pitch_scale,lerpf(.69,.94,speed) if heavy else lerpf(.98,1.65,speed),1.0-exp(-delta*5.5))
	if not occupied and playing and volume_db<-58:stop()
