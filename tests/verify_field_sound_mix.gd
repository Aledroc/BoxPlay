extends Node2D
# R227 end-to-end imported catalogue and bounded audio presentation.
var sm:Node
var failures:=0
var checks:=0
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("R227 "+label)
func _ready()->void:run.call_deferred()
func run()->void:
	sm=get_node("/root/SoundManager")
	sm.sound_active=true;sm.sfx_volume=.7
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/sounds/edited/r227/SOURCES.json"))
	ck(manifest.size()>=90,"full remaster manifest")
	var hashes:Dictionary={}
	for id in manifest:
		var info:Dictionary=manifest[id]
		var clip:AudioStream=sm.get_sound_stream(id)
		var filename:String="res://assets/sounds/"+str(info.file)
		ck(clip is AudioStreamOggVorbis and clip.resource_path==filename and clip.get_length()>.035,"real remastered asset "+str(id))
		ck(FileAccess.get_sha256(filename)==str(info.sha256),"exact manifest SHA "+str(id))
		hashes[str(info.sha256)]=true
	ck(hashes.size()==manifest.size(),"distinct processed files")
	ck(sm.get_sound_stream("Click")==sm.get_sound_stream("CLICK.wav"),"old click alias no longer distant explosion")
	ck(sm.get_sound_stream("Creature.Zombie.Attack.wav").resource_path.contains("Creature.Infected.walker"),"R226 keeps actor recordings")
	ck(sm.get_sound_stream("airlift/insertion.ogg").resource_path=="res://assets/sounds/airlift/insertion.ogg","music unchanged")
	for bus in sm.GROUPS:
		var idx:=AudioServer.get_bus_index(bus)
		ck(idx>=0 and AudioServer.get_bus_send(idx)=="SFX","mixed child bus "+bus)
	ck(AudioServer.get_bus_send(AudioServer.get_bus_index("Voice"))=="Master" and AudioServer.get_bus_send(AudioServer.get_bus_index("Music"))=="Master","independent dialogue & music")
	var menu:AudioStreamPlayer=sm.play_sound("CLICK.wav")
	ck(menu.bus=="Interface","UI classification")
	for i in 100:sm.play_sound("Effect.Explosion.wav")
	for i in 100:sm.play_sound("bar/clink.ogg")
	ck(menu.playing and menu.stream==sm.get_sound_stream("CLICK.wav"),"busy effects do not steal UI")
	ck(sm.sfx_pool.size()==32 and sm._spatial_pool.size()==24,"fixed voices after burst")
	var left:AudioStreamPlayer2D=sm.play_sound_positional("Shot.HitWall.1.wav",Vector2(200,200),Vector2(110,200),500.)
	var right:AudioStreamPlayer2D=sm.play_sound_positional("Object.Barrel.Place.wav",Vector2(200,200),Vector2(290,200),500.)
	ck(is_instance_valid(left) and is_instance_valid(right) and left.global_position.x<200 and right.global_position.x>200 and left.bus=="Impacts" and right.bus=="Foley","opposite spatial emitters and material routing")
	ck(sm.play_sound_positional("Shot.HitWall.2.wav",Vector2.ZERO,Vector2(2000,0),400.)==null,"far sound culled")
	var priority:AudioStreamPlayer2D=sm.play_sound_positional("Effect.Explosion.wav",Vector2.ZERO,Vector2(20,0),500.)
	for i in 50:sm.play_sound_positional("Shot.HitWall.2.wav",Vector2.ZERO,Vector2(50+i,0),500.)
	ck(priority.playing and priority.bus=="Weapons","incidental spatial sounds cannot steal action lane")
	sm.sfx_volume=0.
	ck(not menu.playing and not left.playing and not right.playing and not priority.playing,"all fixed voices muted")
	ck(sm.play_sound_positional("Object.Barrel.Place.wav",Vector2.ZERO,Vector2.ZERO)==null,"no muted event")
	sm.sfx_volume=.7
	var car:=JeepM151.new();add_child(car);car.set_physics_process(false);car.set_process(false)
	var engine:=car.get_node("EngineLoop") as VehicleAudio;engine.set_process(false)
	var driver:=preload("res://entities/player.tscn").instantiate() as PlayerEntity;car.driver=driver
	car.velocity=Vector2.ZERO
	for i in 25:engine._process(.05)
	var idle:=engine.pitch_scale;var idle_db:=engine.volume_db
	car.velocity=Vector2(300,0)
	for i in 30:engine._process(.05)
	ck(engine.playing and idle<1.05 and engine.pitch_scale>1.20 and engine.pitch_scale<1.36 and engine.volume_db>idle_db and engine.bus=="Transport","recorded engine has smoother natural speed/load and transport mix")
	sm.sound_active=false;engine._process(.05)
	ck(not engine.playing and AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")),"explicit mute applies to direct bus")
	sm.sound_active=true;car.driver=null;car.queue_free();driver.free()
	print("R227_SOUND_RESULT checks=",checks," failures=",failures," clips=",manifest.size())
	get_tree().quit(1 if failures else 0)
