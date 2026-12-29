extends Node
## Three targeted audio-state checks; no physical speaker or network test.
func _ready()->void:
	_run.call_deferred()

func _run()->void:
	var sm:=get_node("/root/SoundManager")
	var previous_active:bool=sm.sound_active
	var previous_volume:float=sm.sfx_volume
	sm.sound_active=true;sm.sfx_volume=.7
	var car:=JeepM151.new()
	add_child(car)
	car.set_physics_process(false);car.set_process(false)
	var engine:=car.get_node("EngineLoop") as VehicleAudio
	engine.set_process(false)
	var driver:=preload("res://entities/player.tscn").instantiate() as PlayerEntity
	car.driver=driver
	var clip:=engine.stream as AudioStreamWAV
	var a:=clip!=null and clip.get_length()>4.0 and clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and clip.loop_end>128000 and engine.max_distance==400.0
	car.velocity=Vector2.ZERO
	for i in 12:engine._process(.05)
	var idle_pitch:=engine.pitch_scale;var idle_db:=engine.volume_db
	car.velocity=Vector2(300,0)
	for i in 30:engine._process(.05)
	var b:=engine.playing and idle_pitch<1.05 and engine.pitch_scale>1.20 and engine.pitch_scale<1.36 and engine.volume_db>idle_db
	sm.sound_active=false;engine._process(.05)
	var muted:=not engine.playing
	sm.sound_active=true;car.driver=null
	engine._process(.05)
	var c:=muted and not engine.playing
	sm.sound_active=previous_active;sm.sfx_volume=previous_volume
	car.queue_free();driver.free()
	print("JEEP_AUDIO recorded_loop=",a," speed=",b," mute_exit=",c)
	get_tree().quit(0 if a and b and c else 1)
