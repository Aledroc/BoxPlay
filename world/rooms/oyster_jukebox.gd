extends Node
## One host-owned record selection. Every peer reads its own local copy.
const Catalog=preload("res://effects/field_music_catalog.gd")
const Radio=preload("res://effects/field_radio_audio.gd")
signal changed(track_id:String)
var lobby
var audio:=Radio.new()
var _sync_timer:=0.
var _last_change_ms:=-1000

func _ready()->void:
	add_child(audio)
	audio.track_ended.connect(func():
		if not lobby._is_lan_client():_select(Catalog.next(audio.track_id)))

func choose(id:String)->void:
	if lobby._is_lan_client():request_record.rpc_id(1,id)
	else:_request(1,id)

func next_record()->void:
	choose(Catalog.next(audio.track_id))

@rpc("any_peer","call_remote","reliable")
func request_record(id:String)->void:
	if not lobby._is_lan_host():return
	var slot:int=get_node("/root/NetworkManager").get_peer_slot(multiplayer.get_remote_sender_id())
	if slot>1:_request(slot,id)

func _request(slot:int,id:String)->void:
	var player=lobby.players_by_slot.get(slot)
	if not is_instance_valid(player) or not lobby.is_in_blue_oyster(player) or not lobby._bar_room.near_jukebox(player):return
	var now:=Time.get_ticks_msec()
	if now-_last_change_ms<300:return
	if not id.is_empty() and not Catalog.ids().has(id):return
	_last_change_ms=now
	_select(id)

func _select(id:String)->void:
	audio.select(id)
	changed.emit(id)
	if lobby._is_lan_host() and not multiplayer.get_peers().is_empty():record_state.rpc(id,0.)

@rpc("authority","call_remote","reliable")
func record_state(id:String,position:float)->void:
	var old:=audio.track_id
	audio.sync(id,position)
	if old!=id:changed.emit(id)

func _process(delta:float)->void:
	if not is_instance_valid(lobby):return
	var player=lobby._get_local_player()
	var gain:=0.
	var cutoff:=900.
	if is_instance_valid(player):
		if lobby.is_in_blue_oyster(player):
			var source:Vector2=lobby._bar_room.global_position+BlueOysterRoom.iso(BlueOysterRoom.JUKEBOX_AXES.x,BlueOysterRoom.JUKEBOX_AXES.y)
			gain=lerpf(.5,.32,clampf(player.global_position.distance_to(source)/230.,0.,1.))
			cutoff=17000.
		else:
			var distance:float=player.global_position.distance_to(BlueOysterRoom.CAMP_ENTRY)
			gain=.13*pow(1.-smoothstep(20.,245.,distance),1.35)
			cutoff=lerpf(600.,1350.,1.-smoothstep(20.,245.,distance))
	audio.set_audibility(gain,cutoff)
	if lobby._is_lan_host() and not audio.track_id.is_empty() and not multiplayer.get_peers().is_empty():
		_sync_timer-=delta
		if _sync_timer<=0.:
			_sync_timer=3.
			record_state.rpc(audio.track_id,audio.age)
