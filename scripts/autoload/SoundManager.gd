extends Node

# Signal for sound events
signal sound_played(sound_id: String, position: Vector2)
const SOVIET_AUDIO:=preload("res://scripts/audio/soviet_audio.gd")

# Predefined Sound IDs matching Boxhead 2Play AS2 LinkIDs / Names
const SOUND_CREATURE_HIT_FLOOR := "Creature.HitFloor.wav"
const SOUND_PLAYER_SCREAM_1 := "Creature.Player.Scream.1.wav"
const SOUND_PLAYER_SCREAM_2 := "Creature.Player.Scream.2.wav"
const SOUND_ZOMBIE_AMBIENCE_1 := "Creature.Zombie.Ambience.1.wav"
const SOUND_ZOMBIE_AMBIENCE_2 := "Creature.Zombie.Ambience.2.wav"
const SOUND_ZOMBIE_AMBIENCE_3 := "Creature.Zombie.Ambience.3.wav"
const SOUND_ZOMBIE_AMBIENCE_4 := "Creature.Zombie.Ambience.4.wav"
const SOUND_ZOMBIE_ATTACK := "Creature.Zombie.Attack.wav"
const SOUND_ZOMBIE_HIT := "Creature.Zombie.Hit.wav"
const SOUND_EXPLOSION := "Effect.Explosion.wav"
const SOUND_BARREL_PLACE := "Object.Barrel.Place.wav"
const SOUND_MINE_DETONATE := "Object.Mine.Detonate.wav"
const SOUND_PICKUP := "Object.Pickup.wav"
const SOUND_GRENADE_BOUNCE := "Shot.Grenade.Bounce.wav"
const SOUND_SHOT_HIT_WALL_1 := "Shot.HitWall.1.wav"
const SOUND_SHOT_HIT_WALL_2 := "Shot.HitWall.2.wav"
const SOUND_SHOT_HIT_WALL_3 := "Shot.HitWall.3.wav"
const SOUND_SHOT_ROCKET_FIRE := "Shot.Rocket.Fire.wav"
const SOUND_MINE_PLACE := "Weapon.Mine.Place.wav"
const SOUND_PISTOL_FIRE := "Weapon.Pistol.Fire.wav"
const SOUND_RAILGUN_FIRE := "Weapon.Railgun.Fire.wav"
const SOUND_ROCKET_FIRE := "Weapon.Rocket.Fire.wav"
const SOUND_SHOTGUN_FIRE := "Weapon.ShotGun.Fire.wav"
const SOUND_UZI_FIRE := "Weapon.UZI.Fire.wav"
const SOUND_RELOAD_START := "Weapon.Reload.Start.wav"
const SOUND_RELOAD_FINISH := "Weapon.Reload.Finish.wav"
const SOUND_EMPTY_CLICK := "Weapon.Empty.Click.wav"
const SOUND_WORLD_END := "World.End.wav"
const SOUND_CLICK := "CLICK.wav"
const SOUND_INTRO_CMG_1 := "174.wav"
const SOUND_INTRO_CMG_2 := "175.wav"
const SOUND_INTRO_CMG_3 := "184.wav"
const SOUND_INTRO_SEAN_1 := "192.wav"
const SOUND_INTRO_SEAN_2 := "193.wav"

# Sound Master Settings
var sound_active: bool = true:
	set(val):
		sound_active = val
		var bus_index:=AudioServer.get_bus_index("SFX")
		if bus_index>=0:AudioServer.set_bus_mute(bus_index,not val or sfx_volume<=0.)
		if not sound_active:
			stop_all_sfx()

var music_active: bool = true:
	set(val):
		music_active = val
		if not music_active:
			stop_music()

var sfx_volume: float = 0.4:
	set(val):
		sfx_volume=clampf(val,0.,1.)
		set_level("SFX", sfx_volume)
		if not sound_active and AudioServer.get_bus_index("SFX")>=0:AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"),true)
		# A zero slider is an immediate mute, not a tiny new voice. Do not
		# stop the independent music player or replay old queued cues.
		if sfx_volume<=0.:stop_all_sfx()
var music_volume: float = 0.7:
	set(val):
		music_volume = clampf(val, 0.0, 1.0)
		set_level("Music", music_volume)

# Sound configurations: base volume matching CSound.as
var sound_base_volumes: Dictionary = {
	SOUND_CREATURE_HIT_FLOOR: 1.0,
	SOUND_PLAYER_SCREAM_1: 0.7,
	SOUND_PLAYER_SCREAM_2: 0.7,
	SOUND_ZOMBIE_AMBIENCE_1: 0.4,
	SOUND_ZOMBIE_AMBIENCE_2: 0.4,
	SOUND_ZOMBIE_AMBIENCE_3: 0.4,
	SOUND_ZOMBIE_AMBIENCE_4: 0.4,
	SOUND_ZOMBIE_ATTACK: 1.0,
	SOUND_ZOMBIE_HIT: 0.3,
	SOUND_EXPLOSION: 1.0,
	SOUND_BARREL_PLACE: 1.0,
	SOUND_MINE_DETONATE: 1.0,
	SOUND_PICKUP: 1.0,
	SOUND_GRENADE_BOUNCE: 0.4,
	SOUND_SHOT_HIT_WALL_1: 1.0,
	SOUND_SHOT_HIT_WALL_2: 1.0,
	SOUND_SHOT_HIT_WALL_3: 1.0,
	SOUND_SHOT_ROCKET_FIRE: 1.0,
	SOUND_MINE_PLACE: 1.0,
	SOUND_PISTOL_FIRE: 1.0,
	SOUND_RAILGUN_FIRE: 1.0,
	SOUND_ROCKET_FIRE: 1.0,
	SOUND_SHOTGUN_FIRE: 1.0,
	SOUND_UZI_FIRE: 1.0,
	SOUND_RELOAD_START: 0.85,
	SOUND_RELOAD_FINISH: 0.9,
	SOUND_EMPTY_CLICK: 0.7,
	SOUND_WORLD_END: 1.0,
	SOUND_CLICK: 1.0,
	SOUND_INTRO_CMG_1: 1.0,
	SOUND_INTRO_CMG_2: 1.0,
	SOUND_INTRO_CMG_3: 1.0,
	SOUND_INTRO_SEAN_1: 1.0,
	SOUND_INTRO_SEAN_2: 1.0,
}

# Cache loaded AudioStream resources
var sound_cache: Dictionary = {}

# Sound aliases for AS2 identifiers or shorthand names (matching CSound.as)
const SOUND_ALIASES: Dictionary = {
	"Creature.Zombie.Ambience.1.wav":"Creature.Infected.walker.alert.1.ogg",
	"Creature.Zombie.Ambience.2.wav":"Creature.Infected.walker.alert.2.ogg",
	"Creature.Zombie.Ambience.3.wav":"Creature.Infected.walker.alert.1.ogg",
	"Creature.Zombie.Ambience.4.wav":"Creature.Infected.walker.alert.2.ogg",
	"Creature.Zombie.Attack.wav":"Creature.Infected.walker.attack.1.ogg",
	"Creature.Zombie.Hit.wav":"Creature.Infected.walker.hurt.1.ogg",
	"Creature.Devil.Cast.wav":"Creature.Infected.commander.cast.1.ogg",
	"Creature.Screamer.Cast.wav":"Creature.Infected.screamer.cast.1.ogg",
	"Creature.Spitter.Cast.wav":"Creature.Infected.spitter.cast.1.ogg",
	"Creature.Acid.Cast.wav":"Creature.Infected.queen.cast.1.ogg",
	"Click": SOUND_CLICK,
	"Click2": SOUND_CLICK,
	"CLICK": SOUND_CLICK,
	"World_End_wav": SOUND_WORLD_END,
	"Effect_Explosion_wav": SOUND_EXPLOSION,
	"Object_Pickup_wav": SOUND_PICKUP,
	"pickup": SOUND_PICKUP, # Existing generic armory UI acknowledgment.
	"Object_Barrel_Place_wav": SOUND_BARREL_PLACE,
	"Object_Mine_Detonate_wav": SOUND_MINE_DETONATE,
	"Creature_HitFloor_wav": SOUND_CREATURE_HIT_FLOOR,
	"Creature_Player_Scream_1_wav": SOUND_PLAYER_SCREAM_1,
	"Creature_Player_Scream_2_wav": SOUND_PLAYER_SCREAM_2,
	"Creature_Zombie_Hit_1_wav": SOUND_ZOMBIE_AMBIENCE_1,
	"Creature_Zombie_Hit_2_wav": SOUND_ZOMBIE_AMBIENCE_2,
	"Creature_Zombie_Hit_3_wav": SOUND_ZOMBIE_AMBIENCE_3,
	"Creature_Zombie_Hit_4_wav": SOUND_ZOMBIE_AMBIENCE_4,
	"Creature_Zombie_Ambience_1_wav": SOUND_ZOMBIE_AMBIENCE_1,
	"Creature_Zombie_Ambience_2_wav": SOUND_ZOMBIE_AMBIENCE_2,
	"Creature_Zombie_Ambience_3_wav": SOUND_ZOMBIE_AMBIENCE_3,
	"Creature_Zombie_Ambience_4_wav": SOUND_ZOMBIE_AMBIENCE_4,
	"Creature_Zombie_Attack_wav": SOUND_ZOMBIE_ATTACK,
	"Creature_Zombie_Hit_wav": SOUND_ZOMBIE_HIT,
	"Shot_Grenade_Bounce_wav": SOUND_GRENADE_BOUNCE,
	"Shot_HitWall_1_wav": SOUND_SHOT_HIT_WALL_1,
	"Shot_HitWall_2_wav": SOUND_SHOT_HIT_WALL_2,
	"Shot_HitWall_3_wav": SOUND_SHOT_HIT_WALL_3,
	"Shot_Rocket_Fire_wav": SOUND_SHOT_ROCKET_FIRE,
	"Weapon_Mine_Place_wav": SOUND_MINE_PLACE,
	"Weapon_Pistol_Fire_wav": SOUND_PISTOL_FIRE,
	"Weapon_Railgun_Fire_wav": SOUND_RAILGUN_FIRE,
	"Weapon_Rocket_Fire_wav": SOUND_ROCKET_FIRE,
	"Weapon_Shotgun_Fire_wav": SOUND_SHOTGUN_FIRE,
	"Weapon_ShotGun_Fire_wav": SOUND_SHOTGUN_FIRE,
	"Weapon_UZI_Fire_wav": SOUND_UZI_FIRE,
}

# Audio Players Pool
const MAX_POOL_SIZE: int = 32
var sfx_pool: Array[AudioStreamPlayer] = []
var _pool_cursor: int = 0
var _spatial_pool:Array[AudioStreamPlayer2D]=[]
const SPATIAL_COUNT:=24
# Lazy, fixed C-7 lanes. A vocal cue cannot be stolen by busy footsteps;
# no pool allocation on the ordinary infected front.
const SOVIET_LANE_SIZE:=6
var _soviet_pool:Array[AudioStreamPlayer2D]=[]
var _soviet_listener:AudioListener2D
# Small dedicated lanes: UI/dialogue feedback cannot be displaced by field clutter.
const MIX_LEVELS:Dictionary={"Weapons":.86,"Creatures":.73,"Environment":.63,"Interface":.78,"Foley":.81,"Impacts":.74,"Transport":.77,"Interior":.80,"Devices":.83}
# Reserve a tiny independent pool: a horde cannot steal gunfire/UI voices
# or the local operative's next footfall.
var _local_step_pool:Array[AudioStreamPlayer]=[]
var _other_step_pool:Array[AudioStreamPlayer]=[]
# The infected never steal UI or weapon voices; fixed pools.
var _infected_action_pool:Array[AudioStreamPlayer2D]=[]
var _infected_reaction_pool:Array[AudioStreamPlayer2D]=[]
var _reaction_times:Array[int]=[]
const INFECTED_REACTIONS_PER_SECOND:=5
const STEP_VARIANTS:=5
const STEP_SURFACE_GAIN:Dictionary={"grass":.72,"gravel":1.0,"water":.88,"wood":.70}

var music_player: AudioStreamPlayer = null

# Active fading sounds (for fade-in / fade-out loops)
var fade_sounds: Array[Dictionary] = []

# Dynamic Zombie Ambience System
var zombie_ambience_active: bool = false
var current_zombie_count: int = 0
var zombie_ambience_timer: float = 0.0
const ZOMBIE_AMBIENCE_SOUNDS: Array[String] = [
	SOUND_ZOMBIE_AMBIENCE_1,
	SOUND_ZOMBIE_AMBIENCE_2,
	SOUND_ZOMBIE_AMBIENCE_3,
	SOUND_ZOMBIE_AMBIENCE_4
]

# Background Music Configuration
# Boxhead 2Play AS2 (CSound.as / CWorld.as) has no gameplay BGM;
# 174/175/184.wav and 192/193.wav are intro logo SFX in DefineSprite_186 / DefineSprite_194.
var current_bgm_track: String = ""
var is_music_looping: bool = true
const BGM_TRACKS: Array[String] = []


const GROUPS := ["Weapons", "Creatures", "Environment", "Interface", "Foley", "Impacts", "Transport", "Interior", "Devices"]

func set_level(channel: String, gain: float) -> void:
	var index := AudioServer.get_bus_index(channel)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(gain, .0001)))
	AudioServer.set_bus_mute(index, gain <= 0.)

func _channel(id: String) -> String:
	if id.begins_with("Soviet."):
		if id.contains(".Hit"):return "Impacts"
		if id.contains(".Move") or id.contains(".Pass"):return "Transport"
		if id.contains(".Fire") or id.contains(".Impact"):return "Weapons"
		if id.contains(".Paw"):return "Foley"
		return "Creatures"
	if id == SOUND_CLICK or id.begins_with("mission/") or id == SOUND_PICKUP or id.begins_with("Stratagem.Input"):
		return "Interface"
	if id.begins_with("bar/"):return "Interior"
	if id.begins_with("Stratagem.") or id.begins_with("Field."):return "Devices"
	if id.begins_with("airlift/"):return "Transport"
	if id.begins_with("footsteps/") or id.begins_with("brush/") or id.contains("Reload") or id.contains("Empty.Click") or id.contains(".Place"):
		return "Foley"
	if id.begins_with("Shot.HitWall.") or id.contains(".Bounce") or id.contains("HitFloor") or id.contains("Limb.Lost"):
		return "Impacts"
	if id.begins_with("Weapon.") or id.begins_with("Shot.") or id.contains("Explosion") or id.contains("Detonate"):
		return "Weapons"
	if id.begins_with("Creature."):return "Creatures"
	if id.begins_with("ambient/"):return "Environment"
	return "Foley"

func _lane(channel:String)->Vector2i:
	if channel=="Interface" or channel=="Devices":return Vector2i(0,8)
	if channel=="Weapons":return Vector2i(8,24)
	return Vector2i(24,32)

func _spatial_lane(channel:String)->Vector2i:
	# Two independent lanes: nearby important action and incidental foley.
	return Vector2i(0,14) if channel in ["Weapons","Devices","Transport"] else Vector2i(14,24)

func _ready() -> void:
	for channel in ["SFX", "Music", "Voice"] + GROUPS:
		if AudioServer.get_bus_index(channel) < 0:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, channel)
			AudioServer.set_bus_send(index, "SFX" if channel in GROUPS else "Master")
	for channel in GROUPS:set_level(channel,float(MIX_LEVELS.get(channel,1.0)))
	var compressor:=AudioEffectCompressor.new()
	compressor.threshold=-9.0;compressor.ratio=1.8
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"),compressor)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(0, limiter)
	set_level("SFX", sfx_volume)
	set_level("Music", music_volume)
	set_level("Voice",.90)
	# Build player pool
	for i in range(MAX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
		add_child(player)
		sfx_pool.append(player)
	for i in SPATIAL_COUNT:
		var spatial:=AudioStreamPlayer2D.new()
		spatial.name="FieldVoice%d"%i;spatial.attenuation=1.3;spatial.panning_strength=1.0
		spatial.bus="Foley";add_child(spatial);_spatial_pool.append(spatial)
	
	for i in range(8):
		var step_player:=AudioStreamPlayer.new()
		step_player.bus="Foley"
		add_child(step_player)
		if i<2:_local_step_pool.append(step_player)
		else:_other_step_pool.append(step_player)
	for i in 9:
		var voice:=AudioStreamPlayer2D.new()
		voice.name="InfectedVoice%d"%i;voice.bus="Creatures";voice.attenuation=1.15;voice.panning_strength=1.15
		add_child(voice)
		if i<6:_infected_action_pool.append(voice)
		else:_infected_reaction_pool.append(voice)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	music_player.finished.connect(_on_music_player_finished)
	add_child(music_player)

	if has_node("/root/Settings"):
		var settings := get_node("/root/Settings")
		sfx_volume = settings.sfx_volume
		music_volume = settings.music_volume
		set_level("Voice",settings.voice_volume)
	_connect_soviet_audio_network.call_deferred()


func _process(delta: float) -> void:
	_process_fades(delta)
	_process_zombie_ambience(delta)


func get_sound_stream(sound_id: String) -> AudioStream:
	var resolved_id: String = SOUND_ALIASES.get(sound_id, sound_id)
	resolved_id = SOUND_ALIASES.get(resolved_id,resolved_id)
	# The original numeric-prefixed exports were byte-identical copies.
	# Preserve compatibility with callers using those old IDs.
	if resolved_id.length() > 4 and resolved_id[3] == "_" and resolved_id.substr(0, 3).is_valid_int():
		var prefix := int(resolved_id.substr(0, 3))
		if prefix >= 539 and prefix <= 564:
			var canonical := resolved_id.substr(4)
			if not canonical.ends_with(".wav"):
				canonical += ".wav"
			if ResourceLoader.exists("res://assets/sounds/" + canonical):
				resolved_id = canonical
	if not resolved_id.ends_with(".wav") and not resolved_id.ends_with(".ogg") and not resolved_id.ends_with(".mp3"):
		if ResourceLoader.exists("res://assets/sounds/" + resolved_id + ".wav"):
			resolved_id += ".wav"

	resolved_id=SOUND_ALIASES.get(resolved_id,resolved_id)
	if sound_cache.has(resolved_id):
		return sound_cache[resolved_id]

	var possible_paths: Array[String] = [
		"res://assets/sounds/edited/r227/" + resolved_id.get_basename() + ".ogg",
		"res://assets/sounds/edited/" + resolved_id,
		"res://assets/sounds/" + resolved_id,
		"res://assets/sounds/" + resolved_id.to_lower(),
		"res://sounds/" + resolved_id,
		"res://sounds/" + resolved_id.to_lower()
	]
	
	# If sound_id doesn't start with a number prefix, also check prefixed variations (e.g. 542_Creature.Zombie.Ambience.1.wav)
	if not resolved_id.begins_with("5") and not resolved_id.begins_with("1"):
		for prefix in ["539_", "540_", "541_", "542_", "543_", "544_", "545_", "546_", "547_", "548_", "549_", "550_", "551_", "552_", "553_", "554_", "555_", "556_", "557_", "558_", "559_", "560_", "561_", "562_", "563_", "564_"]:
			possible_paths.append("res://assets/sounds/" + prefix + resolved_id)
	
	for path in possible_paths:
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				sound_cache[resolved_id] = stream
				sound_cache[sound_id] = stream
				return stream
	
	push_warning("SoundManager: sound stream not found for id: " + sound_id)
	return null


func _get_available_player(channel:String)->AudioStreamPlayer:
	var lane:=_lane(channel)
	for i in range(lane.x,lane.y):
		if not sfx_pool[i].playing:return sfx_pool[i]
	# Reuse oldest admitted cue within the same lane only.
	var oldest:=sfx_pool[lane.x]
	for i in range(lane.x+1,lane.y):
		if int(sfx_pool[i].get_meta("mix_seq",0))<int(oldest.get_meta("mix_seq",0)):oldest=sfx_pool[i]
	return oldest


func _play_sound_internal(sound_id: String, volume_scale: float = 1.0, pitch_variance: float = 0.0, pitch_override: float = -1.0) -> AudioStreamPlayer:
	if not sound_active or sfx_volume<=0.:
		return null
	
	var resolved_id: String = SOUND_ALIASES.get(sound_id, sound_id)
	var stream := get_sound_stream(resolved_id)
	if stream == null:
		return null
	
	var channel:=_channel(resolved_id)
	var player := _get_available_player(channel)
	_pool_cursor+=1;player.set_meta("mix_seq",_pool_cursor)
	player.stop();player.bus = channel
	player.stream = stream
	
	var base_vol: float = sound_base_volumes.get(resolved_id, sound_base_volumes.get(sound_id, 1.0))
	var final_vol: float = clampf(base_vol * volume_scale, 0.0001, 1.0)
	player.volume_db = linear_to_db(final_vol)
	
	var base_pitch: float = pitch_override if pitch_override > 0.0 else 1.0
	if pitch_variance > 0.0:
		player.pitch_scale = base_pitch * randf_range(1.0 - pitch_variance, 1.0 + pitch_variance)
	else:
		player.pitch_scale = base_pitch
	
	player.play()
	return player


func play_sound(sound_id: String, volume_scale: float = 1.0, pitch_variance: float = 0.0, pitch_override: float = -1.0) -> AudioStreamPlayer:
	var player := _play_sound_internal(sound_id, volume_scale, pitch_variance, pitch_override)
	if player != null:
		sound_played.emit(sound_id, Vector2.ZERO)
	return player


# Only actual footsteps from the rig call this method. The cue is one of
# five pre-recorded samples per surface, with no generated audio.
func play_footstep(actor:Node2D,contact:Vector2,mode:String,variation:int)->AudioStreamPlayer:
	if not sound_active or sfx_volume<=0.0 or not is_instance_valid(actor):return null
	var nm:=get_node_or_null("/root/NetworkManager")
	var networked:bool=nm!=null and nm.is_network_active()
	var local_slot:int=nm.get_local_player_index() if networked else 1
	# The camera already follows this viewer's living spectator target.
	# Follow the same presentation listener, not the dead avatar or every
	# connected player. This is purely local foot-contact playback.
	var scene:=get_tree().current_scene
	var watched:PlayerEntity=null
	if scene is WorldScene and scene.is_spectating():
		if is_instance_valid(scene.spectator_target) and not scene.spectator_target.is_dead:
			watched=scene.spectator_target
		else:
			var alive:Array[PlayerEntity]=scene.get_alive_players()
			if not alive.is_empty():watched=alive[0]
	var observing:=is_instance_valid(watched)
	var local_actor:bool=actor is PlayerEntity and (actor==watched if observing else (not networked or actor.player_index==local_slot))
	var listener:Node2D=null
	var radius:=300.0 if actor is PlayerEntity else 155.0
	var distance:=radius
	if not local_actor:
		if observing:
			distance=watched.global_position.distance_to(actor.global_position)
			if distance>=radius:return null
			listener=watched
		else:
			for candidate in get_tree().get_nodes_in_group("players"):
				if not is_instance_valid(candidate) or not candidate is PlayerEntity or candidate.is_dead:continue
				if networked and candidate.player_index!=local_slot:continue
				var d:float=candidate.global_position.distance_to(actor.global_position)
				if d<distance:distance=d;listener=candidate
		if listener==null:return null
	var pool:=_local_step_pool if local_actor else _other_step_pool
	var player:AudioStreamPlayer=null
	for voice in pool:
		if not voice.playing:player=voice;break
	if player==null:return null
	var surface:="gravel"
	if bool(actor.get_meta("in_deep_water",false)) or bool(actor.get_meta("in_river_ford",false)) or bool(actor.get_meta("in_swamp",false)) or bool(actor.get_meta("in_rice_paddy",false)):
		surface="water"
	else:
		var room:Node=null
		if scene is WorldScene or scene is LobbyWorld:
			room=scene.current_room
		else:room=get_tree().get_first_node_in_group("footstep_surface_provider")
		if is_instance_valid(room) and room.has_method("footstep_surface_at"):
			surface=room.footstep_surface_at(contact)
	var id:="footsteps/%s_%d.ogg"%[surface,posmod(variation,STEP_VARIANTS)]
	if mode=="crawl":
		id="Creature.Crawl.wav"
	var stream:=get_sound_stream(id)
	if stream==null:return null
	var gain:=.42
	match mode:
		"run":gain=.58
		"crouch":gain=.23
		"stop":gain=.29
		"crawl":gain=.22
	if not local_actor:
		gain*=pow(1.0-distance/radius,1.35)*(.82 if actor is PlayerEntity else .43)
	player.stream=stream
	player.volume_db=linear_to_db(maxf(.0001,gain*float(STEP_SURFACE_GAIN.get(surface,1.0))))
	player.pitch_scale=1.0+float(posmod(variation,3)-1)*.025
	player.play()
	sound_played.emit(id,contact)
	return player

func get_zombie_variant_pitch(variant: String) -> float:
	match variant.strip_edges().to_lower():
		"runner":
			return randf_range(1.25, 1.35)
		"brute":
			return randf_range(0.65, 0.75)
		_:
			return 1.0


func play_zombie_sound(sound_id: String, variant: String = "normal", volume_scale: float = 1.0) -> AudioStreamPlayer:
	var normalized := variant.strip_edges().to_lower()
	var custom_id := ""
	if normalized == "runner":
		custom_id = sound_id.replace("Creature.Zombie.", "ZombieRunner.")
	elif normalized == "brute":
		custom_id = sound_id.replace("Creature.Zombie.", "ZombieBrute.")
	if not custom_id.is_empty() and custom_id != sound_id and ResourceLoader.exists("res://assets/sounds/" + custom_id):
		return play_sound(custom_id, volume_scale, 0.0, 1.0)
	return play_sound(sound_id, volume_scale, 0.0, get_zombie_variant_pitch(normalized))


func play_sound_positional(sound_id: String, listener_pos: Vector2, source_pos: Vector2, max_distance: float = 800.0, gain:float=1.0) -> AudioStreamPlayer2D:
	if not sound_active or sfx_volume<=0. or not listener_pos.is_finite() or not source_pos.is_finite() or max_distance<=0.:return null
	var distance:=listener_pos.distance_to(source_pos)
	if distance>=max_distance:return null
	var resolved_id:String=SOUND_ALIASES.get(sound_id,sound_id)
	var channel:=_channel(resolved_id)
	var stream:=get_sound_stream(resolved_id)
	if not stream:return null
	var lane:=_spatial_lane(channel)
	var voice:AudioStreamPlayer2D
	for i in range(lane.x,lane.y):
		if not _spatial_pool[i].playing:voice=_spatial_pool[i];break
	if voice==null:
		# Prefer nearest event over a distant one; never silence UI.
		var worst:=_spatial_pool[lane.x]
		for i in range(lane.x+1,lane.y):
			if float(_spatial_pool[i].get_meta("distance_rank",0.))>float(worst.get_meta("distance_rank",0.)):worst=_spatial_pool[i]
		if distance/max_distance>float(worst.get_meta("distance_rank",0.))+.1:return null
		voice=worst
	voice.stop();voice.stream=stream;voice.bus=channel;voice.global_position=source_pos
	voice.max_distance=max_distance
	voice.set_meta("distance_rank",distance/max_distance)
	# Godot's current 2D listener supplies distance roll-off and stereo pan.
	# Do not multiply a second linear distance factor.
	var base:float=sound_base_volumes.get(resolved_id,sound_base_volumes.get(sound_id,1.))
	voice.volume_db=linear_to_db(clampf(base*gain,.0001,1.))
	voice.pitch_scale=randf_range(.975,1.025);voice.play()
	sound_played.emit(sound_id,source_pos)
	return voice



func _connect_soviet_audio_network()->void:
	var nm:=get_node_or_null("/root/NetworkManager")
	if is_instance_valid(nm) and not nm.world_event_received.is_connected(_on_soviet_audio_network_event):
		nm.world_event_received.connect(_on_soviet_audio_network_event)

func _on_soviet_audio_network_event(event_name:String,payload:Dictionary)->void:
	if event_name!=SOVIET_AUDIO.EVENT:return
	var nm:=get_node_or_null("/root/NetworkManager")
	var scene:=get_tree().current_scene
	if not is_instance_valid(nm) or not nm.is_client() or not is_instance_valid(scene):return
	if not scene.has_method("is_soviet_operation") or not scene.call("is_soviet_operation"):return
	SOVIET_AUDIO.receive(self,payload)

func ensure_soviet_local_listener(actor:Node2D)->void:
	# Godot normally measures 2D distance from Camera2D's screen center.
	# In this moving/clamped shared camera it can be far from the local
	# operative. An actual AudioListener2D follows the local audience.
	if not is_instance_valid(actor) or not actor.is_inside_tree():return
	if is_instance_valid(_soviet_listener) and _soviet_listener.get_parent()==actor and not _soviet_listener.is_queued_for_deletion():
		if not _soviet_listener.is_current():_soviet_listener.make_current()
		return
	if is_instance_valid(_soviet_listener):_soviet_listener.queue_free()
	_soviet_listener=AudioListener2D.new()
	_soviet_listener.name="SovietLocalAudioListener"
	actor.add_child(_soviet_listener)
	_soviet_listener.make_current()

func _ensure_soviet_pool()->void:
	if not _soviet_pool.is_empty():return
	for i in SOVIET_LANE_SIZE*2:
		var voice:=AudioStreamPlayer2D.new()
		voice.name="SovietFieldVoice%d"%i
		voice.attenuation=.86
		voice.panning_strength=1.
		add_child(voice)
		_soviet_pool.append(voice)

func play_soviet_positional(id:String,listener:Vector2,source:Vector2,settings:Vector4)->AudioStreamPlayer2D:
	if not sound_active or sfx_volume<=0. or not listener.is_finite() or not source.is_finite() or settings.x<=0.:return null
	var distance:=listener.distance_to(source)
	if distance>=settings.x:return null
	var stream:=get_sound_stream(id)
	if not stream:return null
	_ensure_soviet_pool()
	var start:=SOVIET_LANE_SIZE if settings.w>0. else 0
	var finish:=start+SOVIET_LANE_SIZE
	var rank:=distance/settings.x
	var voice:AudioStreamPlayer2D
	for i in range(start,finish):
		if not _soviet_pool[i].playing:voice=_soviet_pool[i];break
	if voice==null:
		var worst:=_soviet_pool[start]
		for i in range(start+1,finish):
			var candidate:=_soviet_pool[i]
			var priority:=float(candidate.get_meta("audio_priority",0.))
			var old_priority:=float(worst.get_meta("audio_priority",0.))
			if priority<old_priority or (priority==old_priority and float(candidate.get_meta("distance_rank",0.))>float(worst.get_meta("distance_rank",0.))):worst=candidate
		var worst_priority:=float(worst.get_meta("audio_priority",0.))
		if settings.z<worst_priority or (settings.z==worst_priority and rank>float(worst.get_meta("distance_rank",0.))+.07):return null
		voice=worst
	voice.stop()
	voice.stream=stream
	voice.bus=_channel(id)
	voice.global_position=source
	voice.max_distance=settings.x
	voice.volume_db=linear_to_db(clampf(settings.y,.0001,1.))
	voice.pitch_scale=randf_range(.975,1.025)
	voice.set_meta("audio_priority",settings.z)
	voice.set_meta("distance_rank",rank)
	voice.play()
	sound_played.emit(id,source)
	return voice

# Local audience is checked before admitting a positional voice.
func play_infected_positional(cue_id:String,listener_pos:Vector2,source_pos:Vector2,max_distance:float,gain:float,reaction:bool=false)->AudioStreamPlayer2D:
	if not sound_active or sfx_volume<=0. or not listener_pos.is_finite() or not source_pos.is_finite() or listener_pos.distance_squared_to(source_pos)>=max_distance*max_distance:return null
	var stream:=get_sound_stream(cue_id)
	if not stream:return null
	var pool:=_infected_reaction_pool if reaction else _infected_action_pool
	var voice:AudioStreamPlayer2D
	for candidate in pool:
		if not candidate.playing:voice=candidate;break
	var priority:=2 if cue_id in InfectedVox.CASTS else 1
	if voice==null and not reaction and priority==2:
		for candidate in pool:
			if int(candidate.get_meta("vox_priority",0))<priority:voice=candidate;break
	if voice==null:return null
	if reaction:
		var now:=Time.get_ticks_msec()
		while not _reaction_times.is_empty() and now-_reaction_times[0]>=1000:_reaction_times.pop_front()
		if _reaction_times.size()>=INFECTED_REACTIONS_PER_SECOND:return null
		_reaction_times.append(now)
	voice.stop();voice.stream=stream;voice.global_position=source_pos
	voice.max_distance=maxf(max_distance,1.);voice.volume_db=linear_to_db(clampf(gain,.0001,1.))
	voice.pitch_scale=randf_range(.97,1.03)
	voice.set_meta("vox_priority",priority);voice.play()
	sound_played.emit(cue_id,source_pos)
	return voice

func play_random_zombie_ambience() -> AudioStreamPlayer:
	var choice: String = ZOMBIE_AMBIENCE_SOUNDS[randi() % ZOMBIE_AMBIENCE_SOUNDS.size()]
	# Random pitch 0.9..1.1, base volume with slight variation (0.35..0.45)
	var vol_scale: float = randf_range(0.9, 1.1)
	var pitch_var: float = randf_range(0.9, 1.1)
	
	var player := play_sound(choice, vol_scale, 0.0)
	if player != null:
		player.pitch_scale = pitch_var
	return player


func start_zombie_ambience() -> void:
	zombie_ambience_active = true
	_schedule_next_zombie_ambience()


func stop_zombie_ambience() -> void:
	zombie_ambience_active = false
	zombie_ambience_timer = 0.0


func update_zombie_count(count: int) -> void:
	var previous_count: int = current_zombie_count
	current_zombie_count = maxi(0, count)
	if current_zombie_count == 0:
		zombie_ambience_timer = 0.0
	elif zombie_ambience_active:
		if zombie_ambience_timer <= 0.0 or previous_count == 0:
			_schedule_next_zombie_ambience()
		else:
			# Re-clamp or scale current timer if count increased significantly
			var factor: float = clampf(float(current_zombie_count) / 30.0, 0.0, 1.0)
			var max_delay: float = lerpf(8.0, 1.8, factor)
			if zombie_ambience_timer > max_delay:
				zombie_ambience_timer = max_delay


func _schedule_next_zombie_ambience() -> void:
	if current_zombie_count <= 0:
		zombie_ambience_timer = 0.0
		return
	
	# Higher zombie count -> shorter delay between groans
	# e.g.: 1 zombie -> 4..8s, 10 zombies -> 2..4s, 30+ zombies -> 0.8..1.8s
	var factor: float = clampf(float(current_zombie_count) / 30.0, 0.0, 1.0)
	var min_delay: float = lerpf(4.0, 0.8, factor)
	var max_delay: float = lerpf(8.0, 1.8, factor)
	zombie_ambience_timer = randf_range(min_delay, max_delay)


func _process_zombie_ambience(delta: float) -> void:
	if not zombie_ambience_active or current_zombie_count <= 0 or not sound_active:
		return
	
	zombie_ambience_timer -= delta
	if zombie_ambience_timer <= 0.0:
		play_random_zombie_ambience()
		_schedule_next_zombie_ambience()


func play_random_hit_wall() -> void:
	var list: Array[String] = [
		SOUND_SHOT_HIT_WALL_1,
		SOUND_SHOT_HIT_WALL_2,
		SOUND_SHOT_HIT_WALL_3
	]
	var choice: String = list[randi() % list.size()]
	play_sound(choice, 1.0, 0.1)


func _configure_wav_loop(stream: AudioStream, loop: bool) -> void:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		# Only enable hardware LOOP_FORWARD when a valid loop range is defined;
		# otherwise _on_music_player_finished handles seamless replay.
		if loop and wav.loop_end > wav.loop_begin:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED


func play_bgm(track_name: String, loop: bool = true) -> void:
	current_bgm_track = track_name
	is_music_looping = loop
	
	var stream := get_sound_stream(track_name)
	if stream == null:
		push_warning("SoundManager: BGM track not found: " + track_name)
		return
	
	_configure_wav_loop(stream, loop)
	play_music(stream, loop)


func play_random_bgm(loop: bool = true) -> void:
	if BGM_TRACKS.is_empty():
		return
	var choice: String = BGM_TRACKS[randi() % BGM_TRACKS.size()]
	play_bgm(choice, loop)


func play_music(stream: AudioStream, loop: bool = true) -> void:
	if not music_active or stream == null:
		return
	
	is_music_looping = loop
	_configure_wav_loop(stream, loop)
	
	music_player.stream = stream
	music_player.volume_db = 0.0
	music_player.play()


func stop_music() -> void:
	if music_player != null and music_player.playing:
		music_player.stop()


func _on_music_player_finished() -> void:
	if music_active and is_music_looping and music_player.stream != null:
		music_player.play()


func stop_all_sfx() -> void:
	for player in sfx_pool:
		if player.playing:
			player.stop()
	for player in _local_step_pool+_other_step_pool:
		player.stop()
	for voice in _infected_action_pool+_infected_reaction_pool+_spatial_pool+_soviet_pool:
		voice.volume_db=-80.;voice.stop()
	_reaction_times.clear()
	fade_sounds.clear()


func _process_fades(delta: float) -> void:
	var step: float = delta * 5.0
	for i in range(fade_sounds.size() - 1, -1, -1):
		var item: Dictionary = fade_sounds[i]
		var player: AudioStreamPlayer = item.get("player")
		var action: String = item.get("action")
		var current_vol: float = db_to_linear(player.volume_db)
		
		if action == "fadeout":
			current_vol = maxf(current_vol - step, 0.0)
			player.volume_db = linear_to_db(maxf(current_vol, 0.0001))
			if current_vol <= 0.0:
				player.stop()
				fade_sounds.remove_at(i)
		elif action == "fadein":
			current_vol = minf(current_vol + step, 1.0)
			player.volume_db = linear_to_db(current_vol)
			if current_vol >= 1.0:
				fade_sounds.remove_at(i)
