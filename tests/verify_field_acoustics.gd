extends Node2D
var failures:=0
func ck(ok:bool,msg:String)->void:
	print("R225_AUDIO ",msg," ok=",ok)
	if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
	var sm:=get_node("/root/SoundManager")
	sm.sound_active=true;sm.sfx_volume=.65
	var plan:=MissionGenerator.generate(777,1)
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan);add_child(room)
	var actor:=load("res://entities/player.tscn").instantiate() as PlayerEntity
	actor.player_index=1;actor.input_locked=true;add_child(actor);actor.set_physics_process(false)
	await get_tree().process_frame
	var at:=room.get_atmosphere()
	var f:Node2D=at._field_acoustics
	f.set_process(false);at.set_process(false)
	at._soundscape.set_process(false)
	var river:Array=room.get_rivers()
	ck(not river.is_empty() and f._wind.stream.get_length()>12. and f._rain.stream.get_length()>12. and f._river.stream.get_length()>12.,"three imported original weather/river beds and actual generated water")
	var sample:Dictionary=f.river_sample([{"points":PackedVector2Array([Vector2(0,0),Vector2(1000,0)]),"width":100.}],Vector2(500,100))
	var far:Dictionary=f.river_sample([{"points":PackedVector2Array([Vector2(0,0),Vector2(1000,0)]),"width":100.}],Vector2(500,900))
	ck(float(sample.gain)>.3 and Vector2(sample.point)==Vector2(500,50) and float(far.gain)==0.,"actual width and nearest bank determine local river voice")
	var local_point:Vector2=river[0].points[river[0].points.size()/2]
	actor.global_position=room.to_global(local_point)
	f._refresh_context()
	for i in 12:f._process(.25)
	ck(f._river_gain>.3 and not f._river.stream_paused and f._listener.is_current() and f._listener.global_position==actor.global_position,"walk near real river opens local spatial stream")
	at.set_rain_enabled(false);at.set_wind_gust_override(0.)
	for i in 12:f._process(.25)
	var quiet:float=f._wind.volume_db
	ck(f._rain.stream_paused,"dry weather is not false rain")
	at.set_rain_enabled(true);at.set_wind_gust_override(1.)
	for i in 12:f._process(.25)
	ck(not f._rain.stream_paused and f._wind.volume_db>quiet and f._river.stream is AudioStreamOggVorbis,"visual weather and wind drive actual audio beds")
	var animals:Array=[]
	for i in 12:
		var zombie:=load("res://entities/zombie.tscn").instantiate() as ZombieEntity
		zombie.position=actor.global_position+Vector2(90.+i*17.,30.);add_child(zombie);zombie.set_physics_process(false);animals.append(zombie)
	await get_tree().physics_frame
	f._refresh_context()
	for i in 12:f._process(.25)
	ck(f._threat>.65 and at._soundscape._threat>.65,"near real infected suppress wildlife, not global enemy count")
	var cues:=[]
	f.local_cue.connect(func(kind,pos):cues.append([kind,pos]))
	f._infected.stop();f._enemy_cue()
	ck(not cues.is_empty() and cues.back()[0]=="infected" and cues.back()[1]==f._nearest_enemy.global_position and f._infected.global_position==f._nearest_enemy.global_position,"real spatial groan comes from nearest live infected")
	var pool:=f.get_child_count()
	for z in animals:z.global_position+=Vector2(1800,1200)
	f._refresh_context()
	for i in 12:f._process(.25)
	ck(f._nearest_enemy==null and f._threat<.1 and pool==6 and f.get_child_count()==pool,"far infected quiet, wildlife returns, six fixed local nodes including listener")
	sm.sound_active=false;f._process(.01)
	var quiet_voices:=true
	for voice in [f._wind,f._rain,f._river,f._infected,f._wildlife]:
		print("R225_MUTE ",voice.name," playing=",voice.playing," db=",voice.volume_db)
		quiet_voices=quiet_voices and not voice.playing and voice.volume_db<=-79.
	ck(quiet_voices,"mute stops all independent voices immediately")
	sm.sound_active=true;f._process(.5)
	ck(not f._wind.stream_paused and not f._rain.stream_paused,"unmute restores weather")
	print("R225_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
