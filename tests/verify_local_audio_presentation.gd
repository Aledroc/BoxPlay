extends Node2D
## UI acknowledgement and footsteps only. No equipment/action simulation.
var sm:Node
var settings:Node
var failures:=0
var checks:=0
var cues:Array[String]=[]

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1
	print("LOCAL_AUDIO ",what," = ",ok)

func actor_at(parent:Node2D,slot:int,point:Vector2)->PlayerEntity:
	var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
	p.player_index=slot;p.skin_id="gijoe";p.position=point
	parent.add_child(p)
	p.set_process(false);p.set_physics_process(false)
	return p

func cue(actor:PlayerEntity,point:Vector2,variation:int)->AudioStreamPlayer:
	return sm.play_footstep(actor,point,"walk",variation)

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	sm=get_node("/root/SoundManager");settings=get_node("/root/Settings")
	sm.sound_active=true;settings.sfx_volume=.4
	sm.sound_played.connect(func(id,_pos):cues.append(id))
	call_deferred("verify")

func verify()->void:
	var armory:=ArmoryScreen.new();add_child(armory)
	var canonical:AudioStream=sm.get_sound_stream("Object.Pickup.wav")
	check(canonical!=null and canonical.get_length()>0.,"existing project acknowledgement sample")
	var alias:AudioStream=sm.get_sound_stream("pickup")
	check(alias!=null and alias==canonical,"generic armory alias resolves existing sample")
	var before:=cues.size();armory._play_click_sfx()
	check(cues.size()==before+1 and cues.back()=="pickup","actual armory UI-only acknowledgement emitted once")
	armory.queue_free()
	var camp:=load("res://world/rooms/lobby_vietnam_room.tscn").instantiate() as LobbyVietnamRoom
	add_child(camp);camp.set_process(false)
	var road:=camp.to_global(Vector2(361,262));var grass:=camp.to_global(Vector2(175,280))
	var p:=actor_at(self,1,road)
	sm.stop_all_sfx()
	var road_voice:=cue(p,road,0)
	check(is_instance_valid(road_voice) and cues.back()=="footsteps/gravel_0.ogg","actual camp laterite road contact")
	p.global_position=grass
	var grass_voice:=cue(p,grass,1)
	check(is_instance_valid(grass_voice) and cues.back()=="footsteps/grass_1.ogg","actual camp painted grass contact")
	if camp.has_method("footstep_surface_at"):
		var classified:=true
		for point in [Vector2(402,255),Vector2(382,283),Vector2(550,100),Vector2(500,410)]:classified=classified and camp.call("footstep_surface_at",camp.to_global(point))=="gravel"
		for point in [Vector2(120,230),Vector2(240,310),Vector2(270,200),Vector2(533,293)]:classified=classified and camp.call("footstep_surface_at",camp.to_global(point))=="grass"
		check(classified,"eight additional visible painted-surface points")
	else:check(false,"camp has actual painted surface provider")
	var ui_voice:AudioStreamPlayer=sm.play_sound("CLICK.wav")
	check(is_instance_valid(ui_voice),"independent existing UI cue allocated")
	settings.sfx_volume=0.
	check(not ui_voice.playing and (road_voice==null or not road_voice.playing) and (grass_voice==null or not grass_voice.playing),"zero SFX stops active pooled UI and footstep voices")
	before=cues.size()
	check(sm.play_sound("CLICK.wav")==null and sm.play_sound("pickup")==null and cue(p,grass,2)==null and cues.size()==before,"zero SFX no new voices or play events")
	check(is_equal_approx(sm.music_volume,settings.music_volume),"music preference independent of SFX slider")
	settings.sfx_volume=.4
	check(sm.play_sound("pickup")!=null and cues.size()==before+1,"restore accepts a new cue without replay backlog")
	sm.stop_all_sfx();sm.sound_active=false;before=cues.size()
	check(sm.play_sound("pickup")==null and cue(p,grass,3)==null and cues.size()==before,"explicit sound mute also suppresses UI and footstep")
	sm.sound_active=true
	p.queue_free();camp.queue_free();await get_tree().process_frame
	# Minimal real World spectator state, without mission or action simulation.
	var old_scene:=get_tree().current_scene
	var w:=WorldScene.new();w.set_process(false);w.set_physics_process(false);get_tree().root.add_child(w);get_tree().current_scene=w
	var own:=actor_at(w,1,Vector2(800,800));var watched:=actor_at(w,2,Vector2(100,100));var other:=actor_at(w,3,Vector2(800,800))
	w.players.assign([own,watched,other]);own.is_dead=true;w.spectator_target=watched
	check(w.is_spectating(),"existing spectator view active")
	sm.stop_all_sfx()
	var selected:=cue(watched,watched.global_position,0)
	check(is_instance_valid(selected) and sm._local_step_pool.has(selected),"watched actor audible with local step priority")
	check(cue(other,other.global_position,1)==null,"distant non-watched actor not heard in spectator view")
	other.global_position=Vector2(130,100)
	var nearby:=cue(other,other.global_position,2)
	check(is_instance_valid(nearby) and sm._other_step_pool.has(nearby) and selected!=null and nearby.volume_db<selected.volume_db,"nearby other actor uses attenuated pool")
	sm.stop_all_sfx();other.global_position=Vector2(800,800);w.spectator_target=other
	check(cue(watched,watched.global_position,3)==null and cue(other,other.global_position,4)!=null,"switching spectator updates listener immediately")
	sm.stop_all_sfx();own.is_dead=false
	check(not w.is_spectating() and cue(own,own.global_position,0)!=null,"return to living own avatar restores listener")
	sm.stop_all_sfx();get_tree().current_scene=old_scene;w.queue_free()
	print("LOCAL_AUDIO_RESULT ",checks-failures,"/",checks)
	get_tree().quit(0 if failures==0 else 1)
