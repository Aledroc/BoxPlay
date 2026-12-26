extends Node
## Two real ENet peers, current spectator presentation and ordinary UI audio.
## The WorldScene fixture only contains stationary actors; no combat simulation.
const PORT:=18329
var nm:Node
var sm:Node
var settings:Node
var host:=true
var t0:=0
var checks:=0
var failures:=0
var tested:=false
var ack:=false
var world:WorldScene
var cues:=0

func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("LOCAL_AUDIO_LAN ","host" if host else "client"," ",label," = ",ok)

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
	host=not OS.get_cmdline_user_args().has("--client")
	nm=get_node("/root/NetworkManager");sm=get_node("/root/SoundManager");settings=get_node("/root/Settings")
	nm.register_player_profile("QA-SOUND-HOST" if host else "QA-SOUND-CLIENT","gijoe")
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-15011.:ack=true)
	sm.sound_played.connect(func(_id,_pos):cues+=1)
	sm.sound_active=true;settings.sfx_volume=.4
	t0=Time.get_ticks_msec()
	if host:assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func _process(_delta:float)->void:
	if Time.get_ticks_msec()-t0>40000:
		push_error("Audio LAN fixture timeout");get_tree().quit(2);return
	if not tested and nm.players_info.size()==2:
		tested=true;run_audio_checks()
	if tested and host and ack:finish()

func _actor(slot:int,point:Vector2)->PlayerEntity:
	var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
	p.player_index=slot;p.skin_id="gijoe";p.position=point
	world.add_child(p);p.set_process(false);p.set_physics_process(false)
	return p

func run_audio_checks()->void:
	var slot:int=nm.get_local_player_index()
	ck(nm.is_network_active() and slot==(1 if host else 2),"actual network viewer slot")
	world=WorldScene.new();world.set_process(false);world.set_physics_process(false)
	get_tree().root.add_child(world);get_tree().current_scene=world
	var camp:=load("res://world/rooms/lobby_vietnam_room.tscn").instantiate() as LobbyVietnamRoom
	world.add_child(camp);camp.set_process(false);world.current_room=camp
	var own:=_actor(slot,Vector2(361,262));var other:=_actor(2 if slot==1 else 1,Vector2(700,500))
	world.players.assign([own,other])
	sm.stop_all_sfx();var v:AudioStreamPlayer=sm.play_footstep(own,own.global_position,"walk",0)
	ck(is_instance_valid(v) and sm._local_step_pool.has(v) and v.stream==sm.get_sound_stream("footsteps/gravel_0.ogg"),"own real camp road contact")
	ck(sm.play_footstep(other,other.global_position,"walk",1)==null,"far other player's contact not heard")
	other.global_position=Vector2(175,280)
	var v2:AudioStreamPlayer=sm.play_footstep(other,other.global_position,"walk",1)
	ck(is_instance_valid(v2) and sm._other_step_pool.has(v2) and v2.stream==sm.get_sound_stream("footsteps/grass_1.ogg") and v2.volume_db<v.volume_db,"near other player uses attenuated grass contact")
	sm.stop_all_sfx();own.is_dead=true;world.spectator_target=other
	var watched:AudioStreamPlayer=sm.play_footstep(other,other.global_position,"walk",2)
	ck(world.is_spectating() and watched!=null and sm._local_step_pool.has(watched),"spectator hears exactly watched actor at local priority")
	var acknowledgment:AudioStreamPlayer=sm.play_sound("pickup")
	ck(acknowledgment!=null and acknowledgment.stream==sm.get_sound_stream("Object.Pickup.wav"),"generic armory UI sample available on this peer")
	var before:=cues;settings.sfx_volume=0.
	ck(acknowledgment!=null and not acknowledgment.playing and watched!=null and not watched.playing and sm.play_sound("pickup")==null and sm.play_footstep(other,other.global_position,"walk",2)==null and cues==before,"local SFX zero stops active and blocks new cues")
	settings.sfx_volume=.4;own.is_dead=false
	ck(not world.is_spectating() and sm.play_footstep(own,own.global_position,"walk",3)!=null,"living viewer restores own listener")
	if not host:
		nm.send_client_ping(Vector2(-15011.,1.));await get_tree().create_timer(.7).timeout;finish()

func finish()->void:
	sm.stop_all_sfx();print("LOCAL_AUDIO_LAN_RESULT ",checks-failures,"/",checks);get_tree().quit(0 if failures==0 else 1)
