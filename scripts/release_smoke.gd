extends Node
## Opt-in export smoke. Only launched from the normal lobby with both
## the headless CI environment and the explicit user argument.

# Every remastered cue must survive the actual PCK export, not just editor import.
const REMASTERED_CUES: Array[String] = [
	"CLICK.wav",
	"Creature.Crawl.wav",
	"Creature.Footstep.Dry.wav",
	"Creature.Footstep.Wet.wav",
	"Creature.HitFloor.wav",
	"Creature.Limb.Lost.wav",
	"Creature.Player.Scream.1.wav",
	"Creature.Player.Scream.2.wav",
	"Effect.Explosion.wav",
	"Field.Echo.Beep.wav",
	"Object.Barrel.Place.wav",
	"Object.Mine.Detonate.wav",
	"Object.Pickup.wav",
	"Shot.Grenade.Bounce.wav",
	"Shot.HitWall.1.wav",
	"Shot.HitWall.2.wav",
	"Shot.HitWall.3.wav",
	"Shot.Rocket.Fire.wav",
	"Stratagem.Arrival.wav",
	"Stratagem.Beacon.wav",
	"Stratagem.Drop.Air.wav",
	"Stratagem.Drop.Heavy.wav",
	"Stratagem.Input.wav",
	"Stratagem.InputError.wav",
	"Stratagem.InputReady.wav",
	"Stratagem.Radio.wav",
	"Weapon.Empty.Click.wav",
	"Weapon.Mine.Place.wav",
	"Weapon.Pistol.Fire.wav",
	"Weapon.Railgun.Fire.wav",
	"Weapon.Reload.Finish.wav",
	"Weapon.Reload.Start.wav",
	"Weapon.Reload.heavy.Finish.wav",
	"Weapon.Reload.heavy.Start.wav",
	"Weapon.Reload.rifle.Finish.wav",
	"Weapon.Reload.rifle.Start.wav",
	"Weapon.Reload.sidearm.Finish.wav",
	"Weapon.Reload.sidearm.Start.wav",
	"Weapon.Reload.throwable.Finish.wav",
	"Weapon.Reload.throwable.Start.wav",
	"Weapon.Rocket.Fire.wav",
	"Weapon.ShotGun.Fire.wav",
	"Weapon.UZI.Fire.wav",
	"Weapon.ak47.Fire.wav",
	"Weapon.blooper_m79.Fire.wav",
	"Weapon.claymore.Fire.wav",
	"Weapon.crossbow.Fire.wav",
	"Weapon.dynamite.Fire.wav",
	"Weapon.flamethrower_m2a1.Fire.wav",
	"Weapon.flare_gun.Fire.wav",
	"Weapon.ithaca_37.Fire.wav",
	"Weapon.m14.Fire.wav",
	"Weapon.m16a1.Fire.wav",
	"Weapon.m18_smoke.Fire.wav",
	"Weapon.m1911.Fire.wav",
	"Weapon.m1_carbine.Fire.wav",
	"Weapon.m21.Fire.wav",
	"Weapon.m26.Fire.wav",
	"Weapon.m34_wp.Fire.wav",
	"Weapon.m3_grease_gun.Fire.wav",
	"Weapon.m60.Fire.wav",
	"Weapon.m67_recoilless.Fire.wav",
	"Weapon.m72_law.Fire.wav",
	"Weapon.m79_thumper.Fire.wav",
	"Weapon.sw_model_10.Fire.wav",
	"Weapon.tunnel_rat.Fire.wav",
	"Weapon.xm177.Fire.wav",
	"World.End.wav",
	"airlift/rope_slide.ogg",
	"bar/card1.ogg",
	"bar/card2.ogg",
	"bar/clink.ogg",
	"bar/crowd.ogg",
	"bar/deal1.ogg",
	"bar/deal2.ogg",
	"bar/impact.ogg",
	"bar/pour.ogg",
	"bar/sip1.ogg",
	"bar/sip2.ogg",
	"bar/strain.ogg",
	"brush/leaves_0.ogg",
	"brush/leaves_1.ogg",
	"brush/leaves_2.ogg",
	"brush/swing.ogg",
	"footsteps/grass_0.ogg",
	"footsteps/grass_1.ogg",
	"footsteps/grass_2.ogg",
	"footsteps/grass_3.ogg",
	"footsteps/grass_4.ogg",
	"footsteps/gravel_0.ogg",
	"footsteps/gravel_1.ogg",
	"footsteps/gravel_2.ogg",
	"footsteps/gravel_3.ogg",
	"footsteps/gravel_4.ogg",
	"footsteps/water_0.ogg",
	"footsteps/water_1.ogg",
	"footsteps/water_2.ogg",
	"footsteps/water_3.ogg",
	"footsteps/water_4.ogg",
	"footsteps/wood_0.ogg",
	"footsteps/wood_1.ogg",
	"footsteps/wood_2.ogg",
	"footsteps/wood_3.ogg",
	"footsteps/wood_4.ogg",
	"mission/departure.wav",
	"mission/task_complete.wav",
	"mission/task_failure.wav",
	"mission/task_open.wav",
	"mission/task_progress.wav",
]

func _check_export_sound()->bool:
	var sm:=get_node_or_null("/root/SoundManager")
	if not is_instance_valid(sm):return false
	for id in REMASTERED_CUES:
		var stream:AudioStream=sm.get_sound_stream(id)
		if not stream is AudioStreamOggVorbis or not stream.resource_path.begins_with("res://assets/sounds/edited/r227/") or stream.get_length()<=.035:
			_fail("missing exported remastered sound: "+id)
			return false
	var infected:AudioStream=sm.get_sound_stream("Creature.Zombie.Attack.wav")
	if not infected or not infected.resource_path.contains("Creature.Infected.walker"):
		_fail("missing exported R226 voice")
		return false
	var transport:=AudioServer.get_bus_index("Transport")
	if transport<0 or AudioServer.get_bus_send(transport)!="SFX" or sm._spatial_pool.size()!=24:
		_fail("exported mixer routing")
		return false
	print("RELEASE_SMOKE_AUDIO_PASS clips=", REMASTERED_CUES.size())
	if "--soviet" in OS.get_cmdline_user_args():
		var soviet_audio:=preload("res://scripts/audio/soviet_audio.gd")
		var count:=0
		for id in soviet_audio.CUES.keys()+soviet_audio.LOCAL_MOTION.keys():
			if not str(id).begins_with("Soviet."):continue
			var clip:AudioStream=sm.get_sound_stream(id)
			if not clip is AudioStreamOggVorbis or not clip.resource_path.begins_with("res://assets/sounds/edited/Soviet.") or clip.get_length()<=.05:
				_fail("missing exported Soviet sound: "+str(id))
				return false
			count+=1
		print("RELEASE_SMOKE_SOVIET_AUDIO_PASS clips=",count)
	if "--delta" in OS.get_cmdline_user_args():
		var delta_audio:=preload("res://scripts/audio/vietnam_audio.gd")
		var count:=0
		for id in delta_audio.CUES:
			var clip:=load("res://assets/factions/vietnam/audio/"+str(id)+".wav") as AudioStream
			if not is_instance_valid(clip) or clip.get_length()<=.05:
				_fail("missing exported Delta cue: "+str(id))
				return false
			count+=1
		print("RELEASE_SMOKE_DELTA_AUDIO_PASS clips=",count)
	return true

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _fail(reason: String) -> void:
	push_error("RELEASE_SMOKE_FAIL " + reason)
	get_tree().quit(1)

func run(lobby: Node) -> void:
	await _frames(8)
	if not is_instance_valid(lobby) or get_tree().current_scene != lobby or lobby.players.is_empty() or not is_instance_valid(lobby._loadout_screen):
		_fail("lobby did not initialize")
		return
	if not _check_export_sound():return
	print("RELEASE_SMOKE_LOBBY_PASS")
	if "--mission" not in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	var front:=VietnamFaction.ID if "--delta" in OS.get_cmdline_user_args() else (SovietFaction.SOVIET if "--soviet" in OS.get_cmdline_user_args() else SovietFaction.INFECTED)
	if lobby._faction_choice!=front:
		lobby._on_operation_faction_picked(front)
	else:
		lobby._open_operation_list()
	await _frames(5)
	if lobby._operation_options.size() != 4:
		_fail("operation offers")
		return
	var biomes:Dictionary={}
	for offer in lobby._operation_options:
		var seed_value:=int(offer.get("seed",0))
		if FactionRegistry.from_seed(seed_value)!=front:
			_fail("mixed front operation offer")
			return
		biomes[MapNoise.dominant_for(seed_value)]=true
	if biomes.size()!=4:
		_fail("four biome offers")
		return
	var option: Dictionary = lobby._operation_options[0]
	print("RELEASE_SMOKE_OPERATION seed=", option.get("seed"), " level=", lobby.selected_difficulty + 1)
	lobby._on_operation_picked(0)
	lobby._on_operation_start_requested(0)
	await _frames(5)
	if not lobby._loadout_phase_started or not lobby._loadout_screen.visible:
		_fail("loadout not opened")
		return
	lobby._loadout_screen._on_ready_pressed()
	await _frames(5)
	var nm: Node = get_node("/root/NetworkManager")
	if not nm.all_operation_ready():
		_fail("loadout not accepted")
		return
	lobby._on_operation_start_requested(0)
	await _frames(5)
	var mission: Node = get_tree().current_scene
	if not is_instance_valid(mission) or not mission is MissionWorld:
		_fail("mission not entered")
		return
	if str(mission.plan.get("faction",""))!=front:
		_fail("mission front does not match selected board")
		return
	var suspended := false
	for i in 3600:
		if mission.phase != "landing":
			break
		var actor: Node = mission._get_local_player()
		if is_instance_valid(actor) and actor.airlift_active and actor.visible:
			suspended = true
		await get_tree().process_frame
	await get_tree().create_timer(1.1).timeout
	var player: Node = mission._get_local_player()
	if not suspended or mission.phase != "station" or not is_instance_valid(player) or player.airlift_active or player.input_locked or mission._intro_hud_alpha < 0.99:
		_fail("landing incomplete: phase=%s suspended=%s HUD=%s" % [mission.phase, suspended, mission._intro_hud_alpha])
		return
	print("RELEASE_SMOKE_MISSION_PASS phase=", mission.phase, " HUD=", mission._intro_hud_alpha)
	print("RELEASE_SMOKE_FRONT_PASS faction=",front)
	if front==SovietFaction.SOVIET:
		print("RELEASE_SMOKE_SOVIET_PASS")
	elif front==VietnamFaction.ID:
		print("RELEASE_SMOKE_DELTA_PASS")
	get_tree().quit()
