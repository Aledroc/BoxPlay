extends Node
## One voluntary table per lobby. Network identity always comes from the RPC sender.
const Rules = preload("res://world/rooms/delta9_rules.gd")
var lobby
var members := []
var invited := []
var watchers := []
var phase := ""
var duel := false
var mode := ""
var party
const TITLES := {"duel":"АРМРЕСТЛИНГ","cards":"ДЕЛЬТА-9","foam":"ПЕННАЯ ДУЭЛЬ","fate":"РУЛЕТКА СУДЬБЫ","toast":"ОБЩИЙ ТОСТ"}
var epoch := 0
var remaining := 0.
var cards
var ready_slots := []
var strength := [0.,0.]
var taps := [0,0]
var last := [-10.,-10.]
var balance := 0.
var elapsed := -3.
var tick := 0.
var local_epoch := 0
var offer := ""
var offer_host := ""
var offer_timeout := 12.0
const ToastRules=preload("res://world/rooms/oyster_toast_rules.gd")
var toast_drink_id:=""
var _offered_drink_id:=""
var _last_toast_grant:=-1
var watching := false
var nearby := false
var hub: OysterBarHub
var jukebox:=preload("res://world/rooms/oyster_jukebox.gd").new()

func _ready() -> void:
	lobby = get_parent()
	jukebox.name="Jukebox"
	jukebox.lobby=lobby
	add_child(jukebox)
	call_deferred("_install_hub")

func _install_hub() -> void:
	if is_instance_valid(hub) or not is_instance_valid(lobby):
		return
	var host: Node = lobby.find_child("BlueOysterInteractions", true, false)
	if host == null:
		return
	# Сохраняем старые кнопки рабочими для тестов, скрывая их только визуально и убирая перехват кликов
	var old_panel = lobby.get("_bar_interact_panel")
	if is_instance_valid(old_panel) and old_panel is CanvasItem:
		old_panel.modulate.a = 0.0
		_ignore_mouse_recursive(old_panel)
	hub = OysterBarHub.new()
	hub.bind_lobby(lobby, old_panel as Control)
	hub.invite_accepted.connect(func(): send("accept"))
	hub.invite_declined.connect(func(): send("decline"))
	hub.waiting_cancelled.connect(func():send("leave"))
	hub.spectate_requested.connect(func():send("watch"))
	hub.music_selected.connect(jukebox.choose)
	hub.music_stopped.connect(func():jukebox.choose(""))
	hub.music_next.connect(jukebox.next_record)
	jukebox.changed.connect(hub.set_music_status)
	hub.action_requested.connect(func(action_id: String):
		if action_id == "sit":
			if lobby.has_method("request_blue_oyster_seat"):
				lobby.request_blue_oyster_seat()
		elif action_id == "exit":
			if lobby.has_method("request_blue_oyster_exit"):
				lobby.request_blue_oyster_exit()
		elif action_id == "arm":
			if lobby.has_method("_open_delta_table"):
				lobby._open_delta_table(true)
			else:
				send("duel")
		elif action_id == "delta":
			if lobby.has_method("_open_delta_table"):
				lobby._open_delta_table(false)
			else:
				send("cards")
		elif action_id.begins_with("toast:"):
			send("toast",-1,action_id.trim_prefix("toast:"))
		elif action_id in ["foam","fate","toast"]:
			send(action_id)
		elif action_id == "bar" and lobby.has_method("request_blue_oyster_seat"):
			lobby.request_blue_oyster_seat()
	)
	host.add_child(hub)
	hub.set_music_status(jukebox.audio.track_id)

func _ignore_mouse_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse_recursive(child)

func seated(slot:int) -> bool:
	var p = lobby.players_by_slot.get(slot)
	return is_instance_valid(p) and lobby.is_in_blue_oyster(p) and int(p.get_meta("lobby_bar_seat",-1))>=0

func close_enough(slot:int) -> bool:
	var p = lobby.players_by_slot.get(slot)
	if not is_instance_valid(p) or not lobby.is_in_blue_oyster(p):return false
	for spot in lobby._bar_room.player_seats:
		if p.global_position.distance_to(lobby._bar_room.global_position+spot.position)<42:return true
	return false

func send(op:String,index:=-1,color:="",revision:=0) -> void:
	if op=="accept" and offer==TITLES["toast"] and not seated(lobby._get_local_player_index()):
		if is_instance_valid(hub):hub.show_toast_notice("Сначала займи любое свободное место.")
		return
	if op=="toast":
		if not color.is_empty() and not OysterLoreData.unlocked_at_rank(color,SaveData.get_rank()):
			if is_instance_valid(hub):hub.show_toast_notice("Откроется на ранге %d"%OysterLoreData.required_rank(color))
			return
		index=SaveData.get_rank()
	if op=="toast" or (op=="accept" and offer==TITLES["toast"]):
		if SaveData.get_oyster_mugs_used()>=OysterLoreData.MAX_MUGS_PER_LOBBY and not OysterLoreData.is_sober_drink(color if op=="toast" else _offered_drink_id):
			if op=="accept":send("decline")
			if is_instance_valid(hub):hub.show_toast_notice("Счётчик предлагает только отрезвляющий лагер.")
			return
	if lobby._is_lan_client():request.rpc_id(1,local_epoch,op,index,color,revision)
	else:_handle(1,local_epoch,op,index,color,revision)

@rpc("any_peer","call_remote","reliable")
func request(id:int,op:String,index:int,color:String,revision:int) -> void:
	if not lobby._is_lan_host():return
	var slot:int = get_node("/root/NetworkManager").get_peer_slot(multiplayer.get_remote_sender_id())
	if slot>1:_handle(slot,id,op,index,color,revision)

func _handle(slot:int,id:int,op:String,index:int,color:String,revision:int) -> void:
	if phase=="":
		if op not in TITLES or not seated(slot):return
		var order_rank:=SaveData.get_rank() if slot==1 else clampi(index,1,25)
		if op=="toast" and not color.is_empty() and not OysterLoreData.unlocked_at_rank(color,order_rank):return
		epoch += 1
		mode = op
		if mode=="toast":
			var selected:=OysterLoreData.get_drink(color)
			toast_drink_id=color if str(selected.id)==color else ""
			if toast_drink_id.is_empty():
				var pool:=OysterLoreData.unlocked_drinks(order_rank,false)
				toast_drink_id=str(pool.pick_random().id) if not pool.is_empty() else "salt_lager"
		duel = op=="duel"
		members = [slot]
		phase = "invite"
		remaining = 25. if mode=="toast" else 12.
		for i in range(1,5):
			var p=lobby.players_by_slot.get(i)
			if i!=slot and (seated(i) or (mode=="toast" and is_instance_valid(p) and lobby.is_in_blue_oyster(p))):invited.append(i)
		for i in invited:_tell(i,"offer",{"game":mode,"host_name":"Боец #%d" % slot,"timeout":remaining,"drink_id":toast_drink_id})
		if invited.is_empty():_start()
		else:_tell(slot,"waiting",{"timeout":maxf(.1,remaining)})
		return
	if id!=epoch:return
	if op=="leave":
		_leave(slot)
		return
	if phase=="invite":
		if slot in invited and op in ["accept","decline"]:
			if op=="accept" and not seated(slot):return
			invited.erase(slot)
			if op=="accept" and seated(slot):
				members.append(slot)
				_tell(slot,"waiting",{"timeout":maxf(.1,remaining)})
			else:_tell(slot,"clear",{})
			if invited.is_empty():_start()
		return
	if phase=="fight" and op=="watch" and close_enough(slot) and not slot in members+watchers and members.size()+watchers.size()<4:
		watchers.append(slot)
		_open(slot)
		return
	if not slot in members:return
	var pos := members.find(slot)
	if phase=="setup" and op=="ready" and not slot in ready_slots:
		ready_slots.append(slot)
		if ready_slots.size()==members.size():
			phase = "toast" if mode=="toast" else ("party" if party else ("fight" if duel else "play"))
			if phase=="toast":elapsed=ToastRules.start_time(members.size());tick=0.
			remaining = 0.
			if duel:
				for i in members+watchers:_tell(i,"start",{})
				for i in range(1,5):
					if not i in members+watchers:_tell(i,"available",{})
			else:
				for i in members:_tell(i,"start",{})
	elif phase=="party" and op=="input":
		party.act(pos,index,revision)
	elif phase=="play" and op=="play":
		if cards.act(pos,index,color,revision):_publish_cards()
		else:
			# A stale or invalid request must release the caller's UI lock.
			var correction:Dictionary=cards.snapshot(pos)
			correction["rejected"]=true
			_tell(slot,"state",correction)
	elif phase=="fight" and pos<2 and op=="tap" and elapsed>=0 and elapsed-last[pos]>=.09:
		last[pos] = elapsed
		strength[pos] = minf(1.,strength[pos]+.30)
		taps[pos]+=1

func _start() -> void:
	for i in invited:_tell(i,"clear",{})
	invited.clear()
	if members.is_empty():
		_reset()
		return
	phase = "setup"
	remaining = 25.
	ready_slots.clear()
	elapsed = -3.
	taps = [0,0]
	strength = [0.,0.]
	last = [-10.,-10.]
	balance = 0.
	if mode=="cards":cards = Rules.new(maxi(2,members.size()))
	if mode in ["foam","fate"]:party = preload("res://world/rooms/oyster_party_rules.gd").new(mode,members.size())
	if mode=="toast" and toast_drink_id.is_empty():toast_drink_id="salt_lager"
	for i in members+watchers:_open(i)

func _open(slot:int) -> void:
	var seats:Array = members.slice(0,2) if duel else members.duplicate()
	var seat := seats.find(slot)
	var skins := []
	var names := []
	for i in seats:
		var actor = lobby.players_by_slot[i]
		skins.append(actor.skin_id)
		names.append(str(actor.skin_id).to_upper().left(10)+" "+str(i))
	if seats.size()==1 and mode!="toast":
		skins.append("oyster_counter")
		names.append("СЧЁТЧИК")
	if seat>0:
		skins = skins.slice(seat)+skins.slice(0,seat)
		names = names.slice(seat)+names.slice(0,seat)
	_tell(slot,"open",{"game":mode,"duel":duel,"skins":skins,"names":names,"seat":seat,"running":phase=="fight",
		"state":cards.snapshot(seat) if cards else {},"drink_id":toast_drink_id if mode=="toast" else ""})

func _publish_cards() -> void:
	remaining = 1.65 if cards.played>=0 else 1.1
	# Let a solo participant finish the placement animation and declare.
	if cards.uno_pending>=0:remaining=maxf(remaining,3.8)
	for slot in members:_tell(slot,"state",cards.snapshot(members.find(slot)))
	if cards.ended:
		phase = "end"
		remaining = 6.

func _finish(winner:int) -> void:
	phase = "end"
	remaining = 3.
	for slot in members+watchers:
		var result := "НИЧЬЯ" if winner<0 else ("ПОБЕДА" if slot==winner else "ПОРАЖЕНИЕ")
		if members.find(slot) not in [0,1] and winner>=0:
			var actor=lobby.players_by_slot.get(winner)
			var winner_name: String = "СЧЁТЧИК" if winner==0 else (str(actor.skin_id).to_upper() if is_instance_valid(actor) else "БОЕЦ #%d"%winner)
			result = "ПОБЕДИТЕЛЬ · "+winner_name
		_tell(slot,"finish",{"text":result})

func _leave(slot:int) -> void:
	if slot in watchers:
		watchers.erase(slot)
		_tell(slot,"clear",{})
		if phase=="fight":_tell(slot,"available",{})
		return
	if slot in invited:
		invited.erase(slot)
		_tell(slot,"clear",{})
		if invited.is_empty():_start()
		return
	if not slot in members:return
	var pos := members.find(slot)
	# Cancelling the invitation as its initiator frees the whole table.
	# An accepted guest can still leave without cancelling everyone else.
	if phase=="invite" and pos==0:
		_reset()
		return
	_tell(slot,"clear",{})
	if phase=="invite":
		members.erase(slot)
		if members.is_empty():_reset()
	elif duel and pos<2 and phase=="fight":
		_finish(members[1-pos] if members.size()>1 else 0)
	elif duel and pos>=2 and phase!="setup":
		members.erase(slot)
		ready_slots.erase(slot)
	elif phase!="end":_reset()

func host_lost() -> void:
	_last_toast_grant=-1
	jukebox.audio.select("")
	jukebox.changed.emit("")
	receive(local_epoch,"clear",{})
	local_epoch = 0

func _reset() -> void:
	for slot in range(1,5):_tell(slot,"clear",{})
	phase = ""
	members.clear()
	invited.clear()
	watchers.clear()
	cards = null
	party = null
	toast_drink_id=""

func _process(dt:float) -> void:
	if lobby._is_lan_client() or phase=="":return
	remaining -= dt
	if phase=="end":
		for i in members.slice(2):
			if not seated(i):members.erase(i)
		if remaining<=0:
			if duel and members.size()==4:
				for slot in members.slice(0,2):_tell(slot,"clear",{})
				members = members.slice(2)
				epoch += 1
				_start()
			else:_reset()
		return
	for slot in members:
		if not seated(slot):
			_leave(slot)
			return
	for slot in invited:
		var guest=lobby.players_by_slot.get(slot)
		if not seated(slot) and not (mode=="toast" and is_instance_valid(guest) and lobby.is_in_blue_oyster(guest)):
			_leave(slot)
			return
	for slot in watchers:
		if not close_enough(slot):_leave(slot);return
	match phase:
		"invite":
			if remaining<=0:_start()
		"setup":
			if remaining<=0:_reset()
		"play":
			if remaining<=0 and members.size()==1 and cards.turn==1:
				cards.bot()
				_publish_cards()
		"toast":
			elapsed+=dt
			tick-=dt
			if tick<=0. or elapsed>=ToastRules.FINISH_TIME:
				tick=.08
				for slot in members:_tell(slot,"pulse",{"time":minf(elapsed,ToastRules.FINISH_TIME)})
			if elapsed>=ToastRules.FINISH_TIME:
				# Switch state before dispatching; the once-per-round grant
				# cannot be repeated by a client or another process frame.
				phase="end"
				remaining=4.
				for slot in members:_tell(slot,"toast_grant",{"drink_id":toast_drink_id})
		"party":
			party.advance(dt)
			tick -= dt
			if tick<=0 or party.finished:
				tick = .08
				for slot in members:_tell(slot,"pulse",party.snapshot())
			if party.finished:
				phase = "end"
				remaining = 5.
		"fight":
			elapsed += dt
			if elapsed>=0:
				for j in 2:strength[j] = move_toward(strength[j],0.,dt*1.14)
				var rival:float = strength[1] if members.size()>1 else .53+.12*sin(elapsed*2.7)
				var limit := minf(1.,.15+elapsed*.085)
				balance = clampf(balance+(strength[0]-rival)*dt*.42,-limit,limit)
			tick -= dt
			if tick<=0:
				tick = .05
				for slot in members+watchers:
					_tell(slot,"pulse",{"time":elapsed,"balance":-balance if members.find(slot)==1 else balance})
			if absf(balance)>=1. or elapsed>=24.:
				var score := balance
				if members.size()>1 and elapsed>=24.:score = float(taps[0]-taps[1])
				_finish(-1 if score==0 else (members[0] if score>0 else (members[1] if members.size()>1 else 0)))

func _tell(slot:int,op:String,data:Dictionary) -> void:
	if slot==1:
		receive(epoch,op,data)
		return
	var net = get_node("/root/NetworkManager")
	for peer in net.players_info:
		if net.get_peer_slot(peer)==slot and peer in multiplayer.get_peers():
			receive.rpc_id(peer,epoch,op,data)
			return

@rpc("authority","call_remote","reliable")
func receive(id:int,op:String,data:Dictionary) -> void:
	if id<local_epoch:return
	local_epoch = id
	var panel = lobby._delta_table
	match op:
		"clear":
			offer = ""
			offer_host = ""
			nearby = false
			watching = false
			if is_instance_valid(hub):
				hub.clear_offer()
				hub.set_watch_available(false)
			if is_instance_valid(panel):
				panel.queue_free()
				lobby._delta_table = null
		"offer":
			_offered_drink_id=str(data.get("drink_id",""))
			offer = TITLES[data.game]
			offer_host = String(data.get("host_name", "Союзник"))
			offer_timeout = float(data.get("timeout", 12.0))
			if is_instance_valid(hub):hub.set_offer(offer, offer_host, offer_timeout)
		"waiting":
			offer = "ОЖИДАНИЕ"
			if is_instance_valid(hub):hub.set_waiting(float(data.get("timeout",12.)))
		"available":nearby = true
		"open":
			offer = ""
			offer_host = ""
			nearby = false
			watching = data.seat<0
			if is_instance_valid(hub):hub.clear_offer()
			lobby._show_oyster_game(data)
		"start":
			if is_instance_valid(panel):panel.start_round()
		"state":
			if is_instance_valid(panel):panel.receive(data)
		"pulse":
			if is_instance_valid(panel):panel.sync(data)
		"toast_grant":
			if id==_last_toast_grant or not is_instance_valid(panel) or panel.get("mode")!="toast":return
			var drink:=OysterLoreData.get_drink(str(data.get("drink_id","")))
			if str(drink.id)!=str(data.get("drink_id","")):return
			_last_toast_grant=id
			var used:=SaveData.consume_oyster_beer(str(drink.id),true,true)
			if used>=0 and is_instance_valid(hub):
				var toast_slots:Array=[]
				for player_name in panel.names:
					var suffix:=str(player_name).get_slice(" ",str(player_name).get_slice_count(" ")-1)
					if suffix.is_valid_int():toast_slots.append(int(suffix))
				hub.queue_world_drink_effect(str(drink.id),toast_slots)
			var buff:=OysterLoreData.get_buff(str(drink.buff_id))
			panel.finish_toast("ГОЛОВА ЯСНАЯ" if OysterLoreData.is_sober_drink(str(drink.id)) and used>=0 else ("ЭФФЕКТ: "+str(buff.get("name","")) if used>=0 else "СЧЁТЧИК НЕ НАЛИВАЕТ"))
		"finish":
			if is_instance_valid(panel):panel.finish(data.text)
