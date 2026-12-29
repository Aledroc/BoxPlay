extends Node2D
## A small, listener-local soundscape: 2 weather beds, one actual river
## emitter, one foreground wildlife voice and one nearby infected voice.
## Fixed voice budget; no per-enemy audio nodes or all-actor work each frame.
signal local_cue(kind:String,at:Vector2)
const RIVER_GEOMETRY=preload("res://world/missions/river_generator.gd")
const WIND_PATH="res://assets/sounds/ambient/weather_wind.ogg"
const RAIN_PATH="res://assets/sounds/ambient/weather_rain.ogg"
const RIVER_PATH="res://assets/sounds/ambient/river_current.ogg"
const NEAR_DISTANCE:=680.
const UPDATE_INTERVAL:=.45
const GROANS:Array[String]=["Creature.Zombie.Ambience.1.wav","Creature.Zombie.Ambience.2.wav","Creature.Zombie.Ambience.3.wav","Creature.Zombie.Ambience.4.wav"]
var atmosphere:Node2D
var soundscape:AmbientSoundscape
var room:Node2D
var _actor:Node2D
var _listener:AudioListener2D
var _wind:AudioStreamPlayer
var _rain:AudioStreamPlayer
var _river:AudioStreamPlayer2D
var _wildlife:AudioStreamPlayer2D
var _infected:AudioStreamPlayer2D
var _infected_ref:WeakRef
var _rng:=RandomNumberGenerator.new()
var _refresh:=0.
var _nature_wait:=2.5
var _nature_left:=0.
var _enemy_wait:=.75
var _enemy_left:=0.
var _nearest_enemy:Node2D
var _threat:=0.
var _threat_target:=0.
var _river_gain:=0.
var _river_target:=Vector2.INF
var _biome:="jungle"
var _muted:=false

func configure(at:Node2D,sc:AmbientSoundscape,seed_value:int)->void:
	atmosphere=at;soundscape=sc;room=at.get_parent() as Node2D
	_rng.seed=seed_value ^ 0x6759af
	_listener=AudioListener2D.new();_listener.name="OperativeAudioListener";add_child(_listener)
	_wind=_bed(WIND_PATH,"WindBed")
	_rain=_bed(RAIN_PATH,"RainBed")
	_river=_positional("RiverCurrent","Environment",900.)
	var current:=_load_recording(RIVER_PATH,true)
	if current:
		_river.stream=current;_river.play();_river.stream_paused=true
	_wildlife=_positional("WildlifeForeground","Environment",680.)
	_infected=_positional("NearInfected","Creatures",850.)

func _load_recording(path:String,looped:bool)->AudioStreamOggVorbis:
	var source:=load(path) as AudioStreamOggVorbis if ResourceLoader.exists(path) else null
	if not source:return null
	var stream:=source.duplicate() as AudioStreamOggVorbis
	stream.loop=looped
	return stream

func _bed(path:String,title:String)->AudioStreamPlayer:
	var voice:=AudioStreamPlayer.new();voice.name=title;voice.bus="Environment";voice.volume_db=-80.
	add_child(voice)
	voice.stream=_load_recording(path,true)
	if voice.stream:
		voice.play();voice.stream_paused=true
	return voice

func _positional(title:String,bus:String,distance:float)->AudioStreamPlayer2D:
	var voice:=AudioStreamPlayer2D.new();voice.name=title;voice.bus=bus
	voice.max_distance=distance;voice.attenuation=1.35;voice.panning_strength=1.1
	voice.volume_db=-80.;add_child(voice);return voice

func _find_listener()->Node2D:
	var nm:=get_node_or_null("/root/NetworkManager")
	var slot:int=nm.get_local_player_index() if nm and nm.is_network_active() else 1
	for actor in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(actor) and actor is PlayerEntity and actor.player_index==slot and not actor.is_dead:return actor
	var scene:=get_tree().current_scene
	if is_instance_valid(scene) and "spectator_target" in scene:
		var actor:Variant=scene.get("spectator_target")
		if is_instance_valid(actor) and actor is PlayerEntity and not actor.is_dead:return actor
	return null

# Nearest edge along actual generated river segments. No off-map or global
# water track. Testable geometry in room-local coordinates.
static func river_sample(rivers:Array,point:Vector2,radius:float=620.)->Dictionary:
	var best:=INF
	var source:=Vector2.INF
	for river in rivers:
		var points:PackedVector2Array=river.get("points",PackedVector2Array())
		for i in range(points.size()-1):
			var center:=Geometry2D.get_closest_point_to_segment(point,points[i],points[i+1])
			var width:=RIVER_GEOMETRY.width_at(river,i,.5)
			var direction:=point-center
			var distance:=maxf(0.,direction.length()-width*.5)
			if distance<best:
				best=distance
				source=center+direction.limit_length(width*.5)
	if best>=radius:return {"gain":0.,"point":Vector2.INF}
	return {"gain":.42*pow(1.-best/radius,1.3),"point":source}

func _refresh_context()->void:
	_actor=_find_listener()
	_nearest_enemy=null;_threat_target=0.;_river_gain=0.;_river_target=Vector2.INF
	if not is_instance_valid(_actor):return
	var at:=_actor.global_position
	if room.has_method("get_biome_at"):_biome=str(room.get_biome_at(at))
	_listener.global_position=at
	if not _listener.is_current():_listener.make_current()
	if room.has_method("get_rivers"):
		var sample:=river_sample(room.get_rivers(),room.to_local(at))
		_river_gain=float(sample.gain)
		if Vector2(sample.point).is_finite():_river_target=room.to_global(Vector2(sample.point))
	var closest:=NEAR_DISTANCE*NEAR_DISTANCE
	var danger:=0.
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy is CreatureBase or enemy.is_dead or enemy.is_emerging:continue
		var distance:float=enemy.global_position.distance_squared_to(at)
		if distance>=NEAR_DISTANCE*NEAR_DISTANCE:continue
		danger+=1.-sqrt(distance)/NEAR_DISTANCE
		if distance<closest:
			closest=distance;_nearest_enemy=enemy
	_threat_target=clampf(danger/7.,0.,1.)
	if is_instance_valid(_nearest_enemy):_threat_target=maxf(_threat_target,.30*(1.-sqrt(closest)/NEAR_DISTANCE))

func _loop(voice:Node,target:float,delta:float,enabled:bool)->void:
	if not is_instance_valid(voice) or not voice.stream:return
	if not enabled:
		voice.volume_db=-80.;voice.stream_paused=true;voice.stop();return
	var current:=0. if voice.stream_paused else db_to_linear(voice.volume_db)
	var next:=lerpf(current,target,1.-exp(-delta*2.7))
	if target<.0005 and next<.0005:
		voice.volume_db=-80.;voice.stream_paused=true
	else:
		voice.volume_db=linear_to_db(maxf(next,.0001));voice.stream_paused=false
		if not voice.playing:voice.play()

func _nature_cue()->void:
	if not is_instance_valid(_actor) or not is_instance_valid(atmosphere):return
	var pos:=_actor.global_position+Vector2.from_angle(_rng.randf_range(0.,TAU))*_rng.randf_range(115.,260.)
	var windy:bool=atmosphere.get_wind_strength()>.92
	var id:=""
	if windy and _rng.randf()<.38:
		id="brush/leaves_%d.ogg"%_rng.randi_range(0,2)
		pos=_actor.global_position+atmosphere.get_wind_direction()*_rng.randf_range(85.,190.)
	elif _biome=="swamp" or _biome=="shore":
		id="ambient/swamp.ogg"
	elif atmosphere.darkness>.55:
		id="ambient/nightjar.ogg" if _rng.randf()<.45 else "ambient/insects.ogg"
	else:
		id="ambient/bird.ogg"
	var stream:=_load_recording("res://assets/sounds/"+id,false)
	if not stream:return
	_wildlife.stream=stream;_wildlife.global_position=pos
	_wildlife.pitch_scale=_rng.randf_range(.94,1.06)
	_wildlife.volume_db=linear_to_db(.22*(1.-_threat*.72))
	var duration:=minf(stream.get_length(),_rng.randf_range(2.4,4.2))
	_wildlife.play(_rng.randf_range(0.,maxf(0.,stream.get_length()-duration)))
	_nature_left=duration
	local_cue.emit("wildlife",pos)

func _enemy_cue()->void:
	if not is_instance_valid(_nearest_enemy) or not is_instance_valid(_actor):return
	var enemy:=_nearest_enemy as CreatureBase
	if not enemy or enemy.is_dead or enemy.is_emerging or enemy.global_position.distance_to(_actor.global_position)>=NEAR_DISTANCE:return
	var sm:=get_node("/root/SoundManager")
	var id:=GROANS[_rng.randi_range(0,GROANS.size()-1)]
	var stream:AudioStream=sm.get_sound_stream(id)
	if not stream:return
	_infected.stream=stream;_infected.global_position=enemy.global_position
	_infected.volume_db=linear_to_db(.34)
	_infected.pitch_scale=_rng.randf_range(.85,1.07) * (.78 if enemy.monster_id in ["tank","queen","devil"] else 1.)
	_infected_ref=weakref(enemy);_infected.play();_enemy_left=minf(stream.get_length(),4.)
	local_cue.emit("infected",enemy.global_position)

func _process(delta:float)->void:
	if not is_instance_valid(_wind) or not is_instance_valid(atmosphere):return
	var sm:=get_node_or_null("/root/SoundManager")
	var enabled:bool=is_instance_valid(sm) and sm.sound_active and sm.sfx_volume>0.
	if not enabled:
		if not _muted:
			_loop(_wind,0.,delta,false);_loop(_rain,0.,delta,false);_loop(_river,0.,delta,false)
			_wildlife.volume_db=-80.;_infected.volume_db=-80.
			_wildlife.stop();_infected.stop();_refresh=0.
			if is_instance_valid(soundscape):soundscape.set_local_threat(0.)
		_muted=true
		return
	_muted=false
	_refresh-=delta
	if _refresh<=0.:
		_refresh=UPDATE_INTERVAL;_refresh_context()
	if is_instance_valid(_actor):_listener.global_position=_actor.global_position
	_threat=lerpf(_threat,_threat_target,1.-exp(-delta*1.65))
	if is_instance_valid(soundscape):soundscape.set_local_threat(_threat)
	var alive:=is_instance_valid(_actor)
	var wind_strength:=clampf(atmosphere.get_wind_strength()/2.15,0.,1.)
	_loop(_wind,(.065+.31*wind_strength) if alive else 0.,delta,true)
	_loop(_rain,.43 if alive and atmosphere.is_rain_enabled() else 0.,delta,true)
	if _river_target.is_finite():
		_river.global_position=_river_target if _river.stream_paused else _river.global_position.lerp(_river_target,1.-exp(-delta*5.))
	_loop(_river,_river_gain if alive else 0.,delta,true)
	_nature_wait-=delta;_enemy_wait-=delta
	if _wildlife.playing:
		_nature_left-=delta
		if _nature_left<=0. or not alive:_wildlife.stop()
		elif _nature_left<.35:_wildlife.volume_db=linear_to_db(maxf(.0001,.22*(1.-_threat*.72)*_nature_left/.35))
	elif alive and _nature_wait<=0.:
		if _rng.randf()>_threat*.82:_nature_cue()
		_nature_wait=_rng.randf_range(5.5,11.)+_threat*9.
	if _infected.playing:
		_enemy_left-=delta
		var source:Variant=_infected_ref.get_ref() if _infected_ref else null
		if is_instance_valid(source) and not source.is_dead:_infected.global_position=source.global_position
		if _enemy_left<=0. or not alive or not is_instance_valid(source) or source.is_dead:_infected.stop()
	elif alive and _enemy_wait<=0.:
		_enemy_cue()
		_enemy_wait=_rng.randf_range(2.8,5.5)*(1.-_threat*.65)
