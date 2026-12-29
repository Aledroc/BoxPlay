extends Node2D
var failures:=0
func ck(ok:bool,msg:String)->void:
	print("R226_VOX ",msg," ok=",ok)
	if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
	var sm:=get_node("/root/SoundManager")
	sm.sound_active=true;sm.sfx_volume=.7
	var manifest:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/sounds/edited/INFECTED_VOX_SOURCES.json"))
	var unique:Dictionary={}
	var valid:=manifest.size()==40
	for item in manifest:
		var file:="res://assets/sounds/edited/"+str(item.file)
		var clip:=load(file) as AudioStreamOggVorbis
		valid=valid and clip!=null and clip.get_length()>=.15 and clip.get_length()<=1.2 and not clip.loop
		var hash:=FileAccess.get_sha256(file)
		valid=valid and hash==str(item.sha256) and not unique.has(hash)
		unique[hash]=true
	ck(valid and unique.size()==40,"40 distinct decoded short recorded clips match source-manifest hashes")
	var player:=load("res://entities/player.tscn").instantiate() as PlayerEntity
	player.position=Vector2(400.,400.);add_child(player);player.player_index=1;player.set_physics_process(false)
	var kinds:=["zombie","runner","zombie","swamper","spitter","screamer","bomber","tank","queen","devil"]
	var families:=["walker","runner","brute","swamper","spitter","screamer","bomber","tank","queen","commander"]
	var actors:Array[CreatureBase]=[]
	var catalog_ok:=true
	for i in kinds.size():
		var a:=load("res://entities/"+kinds[i]+".tscn").instantiate() as CreatureBase
		if i==2:(a as ZombieEntity).zombie_variant="brute"
		a.position=player.global_position+Vector2(60.+i*8.,35.);add_child(a);a.set_physics_process(false)
		actors.append(a)
		var a1:=InfectedVox.alert(a,1);var a2:=InfectedVox.alert(a,2)
		catalog_ok=catalog_ok and InfectedVox.family(a)==families[i] and a1!=a2 and sm.get_sound_stream(a1)!=null and sm.get_sound_stream(a2)!=null
		catalog_ok=catalog_ok and sm.get_sound_stream(InfectedVox.attack(a))!=null and sm.get_sound_stream(InfectedVox.hurt(a))!=null
	ck(catalog_ok and sm.get_sound_stream("Creature.Zombie.Ambience.1.wav").resource_path.ends_with("walker.alert.1.ogg"),"ten actual creature classes have distinct mappings; old ghost route replaced")
	await get_tree().physics_frame
	var heard:Array=[]
	sm.sound_played.connect(func(cue,pos):
		if str(cue).begins_with("Creature.Infected.") or cue=="Creature.Zombie.Attack.wav":heard.append([cue,pos]))
	var normal:=actors[0] as ZombieEntity
	for i in 12:normal.take_damage(.75)
	ck(heard.size()==1 and str(heard[0][0]).ends_with("hurt.1.ogg") and heard[0][1]==normal.global_position,"many HP changes create only one short local injury voice")
	sm.stop_all_sfx();heard.clear()
	for i in range(1,actors.size()):
		actors[i].play_infected_reaction()
	ck(heard.size()<=3 and sm._infected_reaction_pool.size()==3,"horde injury sounds bounded by independent three-voice pool")
	var remote:=actors[1]
	remote.global_position=Vector2(3000,3000)
	sm.stop_all_sfx();heard.clear();remote._last_infected_reaction_msec=-100000
	remote.play_infected_reaction()
	ck(heard.is_empty(),"distant enemy does not play an omnipresent injury moan")
	var dummy:=Node2D.new();dummy.position=player.global_position+Vector2(90,20);add_child(dummy)
	normal.perform_attack(dummy);(actors[2] as ZombieEntity).perform_attack(dummy)
	ck(heard.size()==2 and heard[0][0]=="Creature.Zombie.Attack.wav" and str(heard[1][0]).contains("brute.attack"),"normal and brute actual attacks choose different recordings")
	var spatial:=true
	for voice in sm._infected_action_pool:
		if voice.playing:spatial=spatial and voice is AudioStreamPlayer2D and voice.bus=="Creatures"
	ck(spatial and sm._infected_action_pool.size()==6,"six fixed spatial action voices, not per-zombie nodes")
	sm.sound_active=false
	ck(sm._infected_action_pool.all(func(v):return not v.playing) and sm._infected_reaction_pool.all(func(v):return not v.playing),"mute cancels queued spatial vocal playback")
	sm.sound_active=true
	print("R226_VOX_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
