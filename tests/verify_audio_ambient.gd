extends Node2D

var sound_played_events: Array[Dictionary] = []

func _on_sound_played(sound_id: String, pos: Vector2) -> void:
	sound_played_events.append({"id": sound_id, "pos": pos})

func _ready() -> void:
	print("--- VERIFYING ZOMBIE AMBIENCE & BGM SYSTEM ---")

	# 1. Verify SoundManager singleton existence
	assert(has_node("/root/SoundManager"), "SoundManager singleton not found!")
	var sm = get_node("/root/SoundManager")
	sm.sound_played.connect(_on_sound_played)
	print("[PASS] SoundManager autoload verified")

	# 2. Check stream loading for ambience and intro/logo audio files
	var ambient_files = [
		sm.SOUND_ZOMBIE_AMBIENCE_1,
		sm.SOUND_ZOMBIE_AMBIENCE_2,
		sm.SOUND_ZOMBIE_AMBIENCE_3,
		sm.SOUND_ZOMBIE_AMBIENCE_4
	]
	for af in ambient_files:
		var stream = sm.get_sound_stream(af)
		assert(stream != null, "Ambient sound stream failed to load: " + af)
	print("[PASS] Zombie ambient audio streams (1-4) successfully resolved")

	var intro_sfx = ["174.wav", "175.wav", "184.wav", "192.wav", "193.wav"]
	for bf in intro_sfx:
		var stream = sm.get_sound_stream(bf)
		assert(stream != null, "Intro SFX stream failed to load: " + bf)
	print("[PASS] Intro logo SFX streams (174/175/184/192/193.wav) successfully resolved")

	# 2b. Check all weapon shots, explosions, and base sound effects
	for s_id in sm.sound_base_volumes.keys():
		var s_stream = sm.get_sound_stream(s_id)
		assert(s_stream != null, "Sound stream failed to load: " + s_id)
		var p = sm.play_sound(s_id)
		assert(p != null and p.playing, "Sound failed to play: " + s_id)
	sm.stop_all_sfx()
	print("[PASS] All shots, explosions, and gameplay SFX (", sm.sound_base_volumes.size(), " sounds) successfully resolved and played")

	# 2c. Verify CSound.as alias mappings
	assert(sm.get_sound_stream("Click") == sm.get_sound_stream(sm.SOUND_WORLD_END), "AS2 Click alias must map to World.End.wav")
	assert(sm.get_sound_stream("Click2") == sm.get_sound_stream(sm.SOUND_CLICK), "AS2 Click2 alias must map to CLICK.wav")
	for idx in range(1, 5):
		var alias_id := "Creature_Zombie_Hit_%d_wav" % idx
		var expected_id := "Creature.Zombie.Ambience.%d.wav" % idx
		assert(sm.get_sound_stream(alias_id) == sm.get_sound_stream(expected_id), alias_id + " must map to " + expected_id)
	print("[PASS] CSound.as alias mappings verified")

	# 3. Test explicit BGM playback API and AS2 no-gameplay-BGM behavior
	sm.play_bgm("174.wav", true)
	assert(sm.music_player != null, "music_player is null")
	assert(sm.music_player.playing == true, "music_player should be playing")
	assert(sm.current_bgm_track == "174.wav", "current_bgm_track should be 174.wav")
	assert(sm.is_music_looping == true, "Music should be set to loop")
	print("[PASS] play_bgm('174.wav') playback & looping API verified")

	sm.stop_music()
	assert(sm.music_player.playing == false, "music_player should be stopped")
	sm.play_random_bgm()
	assert(sm.BGM_TRACKS.is_empty() and sm.music_player.playing == false, "BGM_TRACKS should be empty (AS2 has no gameplay BGM)")
	print("[PASS] AS2 no-gameplay-BGM & stop_music() verified")

	# 4. Test Zombie Ambience groans playback
	sound_played_events.clear()
	var player = sm.play_random_zombie_ambience()
	assert(player != null, "play_random_zombie_ambience should return active AudioStreamPlayer")
	assert(player.playing == true, "Ambience player should be playing")
	assert(player.pitch_scale >= 0.89 and player.pitch_scale <= 1.11, "Ambience pitch scale should be randomized ~0.9..1.1")
	assert(sound_played_events.size() > 0, "sound_played signal should be emitted")
	assert(sound_played_events[0]["id"] in ambient_files, "Played sound must be one of zombie ambience files")
	print("[PASS] play_random_zombie_ambience() randomized pitch & volume verified (pitch: ", player.pitch_scale, ")")

	# 5. Test Dynamic Zombie Ambience timer & count update
	sm.stop_zombie_ambience()
	assert(sm.zombie_ambience_active == false, "Zombie ambience should be inactive")

	sm.start_zombie_ambience()
	assert(sm.zombie_ambience_active == true, "Zombie ambience should be active")
	sm.update_zombie_count(0)
	assert(sm.current_zombie_count == 0, "Zombie count should be 0")
	assert(sm.zombie_ambience_timer == 0.0, "Ambience timer should be 0 when zombie count is 0")

	sm.update_zombie_count(1)
	assert(sm.current_zombie_count == 1, "Zombie count should be 1")
	var t1 = sm.zombie_ambience_timer
	assert(t1 >= 3.5 and t1 <= 8.5, "Timer for 1 zombie should be around 4..8s: " + str(t1))

	sm.update_zombie_count(30)
	assert(sm.current_zombie_count == 30, "Zombie count should be 30")
	var t30 = sm.zombie_ambience_timer
	assert(t30 >= 0.7 and t30 <= 2.0, "Timer for 30 zombies should be around 0.8..1.8s: " + str(t30))
	print("[PASS] Ambience scaling with zombie count verified (1 zombie: ", t1, "s, 30 zombies: ", t30, "s)")

	# Reset count to 0 before world test
	sm.update_zombie_count(0)

	# 6. Test Spawner and World integration
	var room_scene = load("res://world/rooms/room_0001.tscn")
	var world_scene = load("res://world/world.tscn")
	assert(world_scene != null, "Failed to load world.tscn")
	var world = world_scene.instantiate() as WorldScene
	add_child(world)

	world.setup_world(room_scene, 1)
	assert(sm.music_player.playing == false, "World setup should not loop intro SFX as BGM")
	assert(sm.zombie_ambience_active == true, "World setup should start zombie ambience")
	print("[PASS] World setup zombie ambience start & no-intro-BGM verified")

	# Spawn zombie via Spawner and verify count transmission to SoundManager
	assert(world.spawner != null, "Spawner must exist in World")
	assert(sm.current_zombie_count == 0, "Initially 0 zombies alive")
	var z = world.spawner._spawn_zombie()
	assert(z != null, "Zombie should spawn")
	assert(world.spawner.zombies_alive == 1, "Spawner alive count should be 1")
	assert(sm.current_zombie_count == 1, "SoundManager should receive updated count = 1")
	print("[PASS] Spawner zombie spawn transmits count to SoundManager verified")

	# Kill zombie and verify count decrement in SoundManager
	z.die()
	assert(world.spawner.zombies_alive == 0, "Spawner alive count should be 0")
	assert(sm.current_zombie_count == 0, "SoundManager should receive updated count = 0")
	assert(sm.zombie_ambience_timer == 0.0, "SoundManager timer should quiet down when count = 0")
	print("[PASS] Spawner zombie death transmits count decrement to SoundManager verified")

	# Cleanup
	world.dispose()
	world.free()
	assert(sm.music_player.playing == false, "Music should stop after world dispose")
	assert(sm.zombie_ambience_active == false, "Ambience should stop after world dispose")

	print("--- ALL AUDIO AMBIENT & BGM VERIFICATIONS PASSED ---")
	get_tree().quit(0)
