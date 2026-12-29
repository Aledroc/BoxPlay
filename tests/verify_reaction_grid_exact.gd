extends Node
const ROOM:=preload("res://world/missions/mission_strip_room.tscn")
func _ready()->void:run.call_deferred()
func build_room()->MissionStripRoom:
	var room:=ROOM.instantiate() as MissionStripRoom
	add_child(room);room.set_process(false)
	for y in 48:
		for x in 48:
			room._register_reactive(Vector2(500+x*7,500+y*7),{})
	for y in 12:
		for x in 12:
			room._register_reactive(Vector2(1200+x*13,1200+y*13),{})
	return room
func live_grid_count(room:MissionStripRoom)->int:
	var count:=0
	for bucket in room._reaction_grid.values():count+=bucket.size()
	return count
func run()->void:
	seed(168)
	var host:=build_room()
	var guest:=build_room()
	seed(246)
	host.react_vegetation(Vector2(665,665),145.,"fire",true)
	host.react_vegetation(Vector2(520,510),52.,"poison",false)
	var initial_packet:=host.get_reaction_packet()
	var start:=Time.get_ticks_usec()
	for round_id in 16:
		for i in 200:
			var p:=Vector2(520+(i*31+round_id*3)%290,520+(i*17+round_id*5)%290)
			host.react_vegetation(p,36.,"fire",false)
		if round_id<8:host._step_fire_spread(.15)
	var elapsed:=Time.get_ticks_usec()-start
	host.react_vegetation(Vector2(1210,1210),22.,"fire",true)
	for _i in 12:host._step_fire_spread(.1)
	var packet:=host.get_reaction_packet()
	guest.apply_reaction_packet(initial_packet)
	guest.apply_reaction_packet(packet)
	guest.apply_reaction_packet(packet)
	var failures:=0
	var damaged:=0
	for i in host._reaction_entries.size():
		var h:Dictionary=host._reaction_entries[i]
		var g:Dictionary=guest._reaction_entries[i]
		if bool(h.get("damaged",false)):damaged+=1
		if bool(h.get("damaged",false))!=bool(g.get("damaged",false)):failures+=1
	if guest.get_reaction_packet()!=packet or damaged<2000 or damaged>=host._reaction_entries.size():failures+=1
	var host_grid:=live_grid_count(host)
	var guest_grid:=live_grid_count(guest)
	if OS.get_cmdline_user_args().has("--candidate"):
		if host_grid!=host._reaction_entries.size()-damaged or guest_grid!=host_grid:failures+=1
	var digest:=""+initial_packet.hex_encode()+"|"+packet.hex_encode()
	print("REACTION_GRID_EXACT digest=",digest.sha256_text()," failures=",failures," cpu_us=",elapsed," damaged=",damaged," entries=",host._reaction_entries.size()," host_grid=",host_grid," guest_grid=",guest_grid)
	get_tree().quit(0 if failures==0 else 1)
