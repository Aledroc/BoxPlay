extends Node
# Real lobby/ENet clients; no mission or weapon actions. User data is isolated by runner.
const PORT:=18254
var nm:Node
var lobby:LobbyWorld
var failures:=0
var role:="solo"
var expected_peers:=4
var peer_ack:Dictionary={}
var time_start:int
var self_slot:int=1
var local_instance:int
var local_skin:String
var held_card:String
var portal_samples:Array[Dictionary]=[]
func check(ok:bool,label:String)->void:
	print("BLUE_OYSTER ",role," [",self_slot,"] ",label," ok=",ok)
	if not ok:failures+=1

func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	if "--pair" in args:expected_peers=2
	if "--host" in args:role="host"
	elif "--client" in args:role="client"
	nm=get_node("/root/NetworkManager")
	if "--isolated-home" in args:
		var actual:=PlayerProfileStorage.get_profile_path();assert(actual.begins_with(OS.get_environment("HOME")+"/"))
		print("BLUE_OYSTER_ISOLATED_PROFILE ",actual.get_file())
	for a in args:
		if a.begins_with("--skin="):
			var skin:=a.trim_prefix("--skin=");nm.save_local_profile("Oyster QA "+skin,skin)
	time_start=Time.get_ticks_msec()
	if role=="host":assert(nm.host_game(PORT)==OK)
	elif role=="client":assert(nm.join_game("127.0.0.1",PORT)==OK)
	elif role=="solo":assert(nm.host_game(PORT+1)==OK)
	nm.client_weapon_action_received.connect(func(pid,kind,value):
		if role=="host" and kind.begins_with("lobby_bar_") and is_instance_valid(lobby):
			var q:PlayerEntity=lobby.players_by_slot.get(nm.get_peer_slot(pid),null)
			if is_instance_valid(q):print("BAR REQUEST ",kind," ",value," inside=",lobby.is_in_blue_oyster(q)," door distance=",q.global_position.distance_to(lobby._bar_room.global_position+BlueOysterRoom.DOOR)," seat=",q.get_meta("lobby_bar_seat",-1)))
	nm.client_ping_requested.connect(func(pid,pos):
		if pos.x<-9000.:peer_ack[nm.get_peer_slot(pid)]=int(pos.y))
	call_deferred("_run")

func frames(n:int=1)->void:
	for i in range(n):await get_tree().physics_frame

func wait_for(pred:Callable,seconds:float=12.)->bool:
	var deadline:=Time.get_ticks_msec()+int(seconds*1000.)
	while Time.get_ticks_msec()<deadline:
		if pred.call():return true
		await get_tree().physics_frame
	return false

func exit_test()->void:
	print("BLUE_OYSTER_RESULT role=",role," failures=",failures)
	get_tree().quit(1 if failures else 0)

func alive()->bool:return is_instance_valid(lobby) and is_instance_valid(lobby._get_local_player())
func actor()->PlayerEntity:return lobby._get_local_player()
func card(p:PlayerEntity)->String:return p.active_weapon.weapon_id if is_instance_valid(p.active_weapon) else ""
func track()->void:
	self_slot=actor().player_index
	local_instance=actor().get_instance_id()
	local_skin=actor().skin_id;held_card=card(actor())
func same_avatar()->bool:
	var p:=actor()
	return p.get_instance_id()==local_instance and p.skin_id==local_skin and card(p)==held_card and not bool(p.get_meta("operation_member",false))
func inside(slot:int)->bool:
	return lobby.players_by_slot.has(slot) and lobby.is_in_blue_oyster(lobby.players_by_slot[slot])
func count_inside()->int:
	var n:=0
	for p in lobby.players:
		if lobby.is_in_blue_oyster(p):n+=1
	return n
func camera_inside()->bool:
	return lobby._local_bar_inside and lobby.camera.global_position.distance_to(lobby._bar_room.world_bounds().get_center())<1.
func camera_outside()->bool:
	return not lobby._local_bar_inside and lobby.camera.global_position.distance_to(Vector2(352,272))<450.
func depth_sorted()->bool:
	var room:=lobby._bar_room
	var complete:=true
	for p in lobby.players:
		if not lobby.is_in_blue_oyster(p):continue
		var py:=p.global_position.y-room.global_position.y
		for item in room.draw_anchors:
			var dy:=py-float(item.depth)
			if absf(dy)<.01:continue
			var z_gap:=p.z_index-int(item.node.z_index)
			# Character and furniture are whole depth groups, their local
			# canvas layers cannot reach another actor's render band.
			if signf(float(z_gap))!=signf(dy) or absi(z_gap)<24:complete=false
		for other in lobby.players:
			if other==p or not lobby.is_in_blue_oyster(other):continue
			var dy:=p.global_position.y-other.global_position.y
			if absf(dy)>.01 and (signf(float(p.z_index-other.z_index))!=signf(dy) or absi(p.z_index-other.z_index)<24):complete=false
	return complete
func press_e()->void:
	lobby._update_active_zone()
	var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true
	lobby._unhandled_input(e)

func graph_reaches(start:Vector2,goal:Vector2)->bool:
	var queue:Array[Vector2i]=[]
	var seen:Dictionary={}
	const CELL:=6.
	var a:=Vector2i(round(start.x/CELL),round(start.y/CELL))
	var b:=Vector2i(round(goal.x/CELL),round(goal.y/CELL))
	queue.append(a);seen[a]=true
	while not queue.is_empty():
		var q:Vector2i=queue.pop_front()
		if Vector2(q).distance_to(Vector2(b))<=2.5:return true
		for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var n:=q+Vector2i(delta)
			if seen.has(n):continue
			if not lobby._bar_room.is_clear_local(Vector2(n)*CELL):continue
			seen[n]=true;queue.append(n)
	return false

func vec(v:Vector2)->Array:return [v.x,v.y]
func color(c:Color)->Array:return [c.r,c.g,c.b,c.a]
func gather_art(node:Node,art:Array)->void:
	if node is Sprite2D and node.is_visible_in_tree() and node.texture:
		var texture:Texture2D=node.texture
		var r:=Rect2(Vector2.ZERO,texture.get_size())
		if texture is AtlasTexture:
			r=texture.region;texture=texture.atlas
		elif node.region_enabled:r=node.region_rect
		if texture and texture.resource_path.begins_with("res://"):
			var tr:Transform2D=node.global_transform
			var offset:Vector2=node.offset-(r.size*.5 if node.centered else Vector2.ZERO)
			var m:Color=node.modulate*node.self_modulate
			var z:int=node.z_index
			var ancestor:Node=node.get_parent()
			var relative:bool=node.z_as_relative
			while ancestor is CanvasItem:
				m*=ancestor.modulate
				if relative:
					z+=ancestor.z_index;relative=ancestor.z_as_relative
				ancestor=ancestor.get_parent()
			art.append({"path":texture.resource_path,"region":[r.position.x,r.position.y,r.size.x,r.size.y],"texture_size":vec(texture.get_size()),"name":node.name,
				"transform":[vec(tr.x),vec(tr.y),vec(tr.origin)],"offset":vec(offset),"z":z,"modulate":color(m),"flip_h":node.flip_h,"flip_v":node.flip_v})
	for child in node.get_children():gather_art(child,art)

func _proof_path()->String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="):return arg.trim_prefix("--proof=")
	return ""

func capture_portal(stage:String)->void:
	var path:=_proof_path()
	if path.is_empty():return
	for k in range(25):
		portal_samples.append({"phase":stage,"frame":k,"camera":vec(lobby.camera.global_position),"zoom":vec(lobby.camera.zoom),
			"inside":lobby._local_bar_inside,"fade_alpha":lobby._bar_fade_rect.color.a})
		await frames(1)
	var out:=FileAccess.open(path.get_base_dir()+"/portal-timeline.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(portal_samples))

func capture_exterior()->void:
	var path:=_proof_path()
	if path.is_empty():return
	var art:Array=[];gather_art(lobby.current_room,art)
	var proof:Dictionary={"art":art,"occupants":[],"camera":vec(lobby.camera.global_position),"zoom":vec(lobby.camera.zoom),
		"viewport":vec(lobby.get_viewport_rect().size),"lamps":[],"backdrop":color(lobby._bar_backdrop_color),"mode":"Godot real exterior sprite transforms (headless), not rendered frame"}
	var out:=FileAccess.open(path.get_base_dir()+"/exterior-scene.json",FileAccess.WRITE);out.store_string(JSON.stringify(proof))

func proof_dump()->void:
	var path:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="):path=arg.trim_prefix("--proof=")
	if path.is_empty():return
	var art:Array=[];gather_art(lobby._bar_room,art)
	var occupants:Array=[]
	for p in lobby.players:
		if lobby.is_in_blue_oyster(p):
			gather_art(p,art)
			occupants.append({"slot":p.player_index,"pos":vec(p.global_position),"skin":p.skin_id,"seat":int(p.get_meta("lobby_bar_seat",-1))})
	var lamps:Array=[]
	for child in lobby._bar_room.get_children():
		if child is PointLight2D:lamps.append({"pos":vec(child.global_position),"radius":child.texture_scale*64.,"color":color(child.color),"energy":child.energy})
	var seats:Array=[]
	for seat in lobby._bar_room.seat_measurements:
		seats.append({"npc":str(seat.npc),"direction":int(seat.direction),"seat":vec(seat.seat),"pelvis_contact":vec(seat.pelvis_contact),"pelvis_error":float(seat.pelvis_error),"sole_errors":seat.sole_errors,"sole_contacts":seat.sole_contacts.map(func(v:Vector2):return vec(v)),"facing":vec(seat.facing),"hips":seat.hips.map(func(v:Vector2):return vec(v)),"knees":seat.knees.map(func(v:Vector2):return vec(v)),"palms":seat.palms.map(func(v:Vector2):return vec(v))})
	var close:Array=[]
	for node in lobby._bar_room.get_children():
		if str(node.name) in ["LoungePreview","ArchiveVisitorPreview","MechanicPreview"]:
			var posed:Array=[]
			for branch in lobby._bar_room.get_children():
				if str(branch.name)==str(node.name) or str(branch.name).begins_with(str(node.name)+"Chair"):gather_art(branch,posed)
			close.append({"name":str(node.name),"position":vec(node.global_position),"art":posed})
	var proof:Dictionary={"art":art,"occupants":occupants,"seats":seats,"seat_closeups":close,"camera":vec(lobby.camera.global_position),"zoom":vec(lobby.camera.zoom),
		"viewport":vec(lobby.get_viewport_rect().size),"lamps":lamps,"backdrop":color(BlueOysterRoom.INDOOR_COLOR),"mode":"Godot real room transforms (headless), not rendered frame"}
	var out:=FileAccess.open(path,FileAccess.WRITE);out.store_string(JSON.stringify(proof))
	print("BLUE_OYSTER_RUNTIME_PROOF actors=",occupants.size()," sprites=",art.size())

func _run()->void:
	lobby=load("res://world/lobby_world.tscn").instantiate()
	get_tree().root.add_child(lobby);get_tree().current_scene=lobby
	if not await wait_for(alive):
		check(false,"actual local actor appears");exit_test();return
	await frames(24)
	print("BLUE_OYSTER_LOADED role=",role," slot=",actor().player_index)
	if role=="solo":
		await solo()
	else:
		if not await wait_for(func()->bool:return lobby.players.size()==expected_peers,70.):
			check(false,"four peers ready");exit_test();return
		if expected_peers==2:
			if role=="host":await host_pair()
			else:await client_pair()
		elif role=="host":await host_four()
		else:await client_four()

func seat_count()->int:
	var n:=0
	for p in lobby.players:
		if is_instance_valid(p) and int(p.get_meta("lobby_bar_seat",-1))>=0:n+=1
	return n
func seat_valid(p:PlayerEntity,index:int)->bool:
	if int(p.get_meta("lobby_bar_seat",-1))!=index or p.global_position.distance_to(lobby._bar_room.seat_world(index))>.4:return false
	var rig:Node2D=p.visual_root.get("_body_rig")
	if not is_instance_valid(rig) or not rig.is_configured():return false
	var pelvis:Bone2D=rig._bones["pelvis"]
	var base:Vector2=p.global_position-Vector2(0.,lobby._bar_room.seat_height(index))
	return pelvis.global_position.distance_to(base)<4. and rig.get_part("thigh_left").z_index<rig.get_part("torso").z_index and rig.get_part("thigh_right").z_index<rig.get_part("torso").z_index

func solo()->void:
	check(lobby._bar_room.room_ready,"approved actual room and loaded assets")
	check(lobby._bar_room.npc_rigs.size()==4 and lobby._bar_room.npc_rigs.all(func(r):return r.part_count()==15),"four independent native social NPC rigs")
	check(lobby._bar_room.npc_rigs[0]._skin=="oyster_counter","approved bartender's isolated modular art")
	var counter:=lobby._bar_room.get_node("BoatCounter") as Node2D
	var stools_in_front:=0
	for entry in lobby._bar_room.draw_anchors:
		var node:Node2D=entry.node
		if node.get_child_count()!=1:continue
		var art:=node.get_child(0) as Sprite2D
		if is_instance_valid(art) and is_instance_valid(art.texture) and art.texture.resource_path.ends_with("/stool.svg"):
			if node.z_index>counter.z_index:stools_in_front+=1
	check(stools_in_front==4 and lobby._bar_room.get_node("BartenderPreview").z_index<counter.z_index,"all four stools in front; bartender stays behind counter")
	check(lobby._bar_room.player_seats.size()==8,"four table chairs and four bar stools")
	var tent:=lobby.current_room.pieces.get_node("Prop_tent_supply") as Sprite2D
	check(tent.has_node("BlueOysterEntranceBadge") and tent.region_rect==Rect2(1107,128,298,231) and tent.position==Vector2(493,125) and not lobby.current_room.walls.has_node("BlueOysterTent"),"same preexisting inactive tent and collider, no extra building")
	check(lobby._bar_room.collider.get_child_count()>=13,"actual static interior border and furniture shape nodes")
	var clear_count:=0;var reachable_count:=0
	for axes in BlueOysterRoom.SPAWN_AXES:
		var local:=BlueOysterRoom.iso(axes.x,axes.y)
		if lobby._bar_room.is_clear_local(local):
			clear_count+=1
			if graph_reaches(local,BlueOysterRoom.DOOR):reachable_count+=1
	check(clear_count>=4 and reachable_count==clear_count,"at least four clear entry positions, path to exit mat (%d/%d)"%[reachable_count,clear_count])
	var assigned:Array[Vector2]=[]
	for i in range(4):assigned.append(BlueOysterRoom.iso(BlueOysterRoom.SPAWN_AXES[i].x,BlueOysterRoom.SPAWN_AXES[i].y))
	var min_arrival:=INF
	for a in assigned:
		for b in assigned:
			if a!=b:min_arrival=minf(min_arrival,a.distance_to(b))
	check(min_arrival>=27.5 and assigned.all(func(v):return lobby._bar_room.is_clear_local(v)),"one-to-one reserved arrival points independent of order: %.2f"%min_arrival)
	track()
	check(not lobby.request_blue_oyster_entry(),"reject ordinary entry away from door")
	actor().accept_lobby_portal_position(BlueOysterRoom.CAMP_ENTRY)
	await frames(2)
	check(lobby.current_room.is_point_clear_of_walls(actor().global_position,12.5),"approach collision clearance")
	capture_exterior()
	press_e();await capture_portal("enter");await frames(3)
	check(inside(1) and camera_inside(),"real E enters and camera immediately frames only tent")
	check(same_avatar(),"same avatar instance, skin and selected card after entry")
	proof_dump()
	var backdrop:=lobby._bg_backdrop.get_child(0) as ColorRect
	check(backdrop.color.is_equal_approx(BlueOysterRoom.INDOOR_COLOR),"dark local outside backdrop")
	var p:=actor()
	var before:=p.global_position
	Input.action_press("p1_move_right");await frames(8);Input.action_release("p1_move_right");await frames(3)
	check(p.global_position.distance_to(before)>1. and lobby.is_in_blue_oyster(p),"actual player input moves inside room")
	var local:=p.global_position-lobby._bar_room.global_position
	check(lobby._bar_room.is_clear_local(local,10.) or lobby.is_in_blue_oyster(p),"local movement remains room")
	# Each authored seat is reachable from its validated exit approach.
	var original_layer:=p.collision_layer;var original_mask:=p.collision_mask
	for i in range(8):
		var approach:=lobby._bar_room.seat_release_point(p,lobby.players,i)
		check(approach.is_finite(),"seat %d has a clear stand location"%i)
		if approach.is_finite():check(graph_reaches(approach-lobby._bar_room.global_position,BlueOysterRoom.DOOR),"seat %d has a walking route to exit"%i)
		if not approach.is_finite():continue
		p.accept_lobby_portal_position(approach);await frames(3)
		if i==0 and lobby._bar_room.nearest_open_seat(p,lobby.players)==i:
			check(lobby._bar_interact_panel.visible and not lobby._bar_seat_button.disabled,"actual left interaction panel is visible and enabled")
			press_e();check(int(p.get_meta("lobby_bar_seat",-1))==i,"real E accepts seat 0")
		else:check(lobby._handle_blue_oyster_seat(p,i),"seat %d accepted by host"%i)
		await frames(5)
		if lobby._oyster.hub.is_seat_picker_open():lobby._oyster.hub._seat_picker.hide()
		check(seat_valid(p,i) and same_avatar(),"seat %d uses real rig, exact place and preserved selected gear"%i)
		var at:=p.global_position;Input.action_press("p1_move_right");await frames(6);Input.action_release("p1_move_right")
		check(p.global_position.distance_to(at)<.1,"seated movement is blocked for %d"%i)
		if i==0:
			lobby._delta_button.pressed.emit()
			await frames(2)
			var table = lobby._delta_table
			check(is_instance_valid(table),"seated player opens Delta-9")
			if is_instance_valid(table):
				check(table.deck.size()==93 and table.hands[0].size()==7 and table.hands[1].size()==7,"Delta-9 opening deal")
				table.queue_free()
				await frames(3)
				check(lobby._bar_interact_panel.visible and seat_valid(p,i),"return to same seat")
				for kind in ["foam","fate"]:
					lobby._oyster.send(kind)
					await frames(3)
					var game = lobby._delta_table
					check(is_instance_valid(game) and game.started and game.mode==kind,"solo "+kind)
					if is_instance_valid(game):
						lobby._oyster.party.time = .2
						lobby._oyster.send("input",1)
						await frames(10)
						check(not game.state.is_empty(),"authoritative "+kind)
						game.queue_free()
						await frames(3)
		if i==3:proof_dump()
		check(lobby.request_blue_oyster_seat(),"stand %d"%i);await frames(3)
		check(int(p.get_meta("lobby_bar_seat",-1))==-1 and p.collision_layer==original_layer and p.collision_mask==original_mask,"stand restores collision/seat %d"%i)
	# The cabinet is in the actual far right corner, not merely a relocated trigger.
	var jukebox:=lobby._bar_room.get_node("Jukebox") as Node2D
	check(jukebox.position.x>180. and jukebox.position.distance_to(BlueOysterRoom.iso(216.,24.))<.1,"jukebox at far right corner")
	var radio:=lobby._bar_room.global_position+BlueOysterRoom.JUKEBOX_APPROACH
	check(lobby._bar_room.is_clear_local(BlueOysterRoom.JUKEBOX_APPROACH) and graph_reaches(BlueOysterRoom.JUKEBOX_APPROACH,BlueOysterRoom.DOOR),"unblocked door-to-jukebox walk path")
	p.accept_lobby_portal_position(radio);await frames(3)
	lobby._update_active_zone();check(lobby._bar_room.near_jukebox(p) and lobby._active_zone_id=="bar_radio","near the relocated cabinet, E selects radio")
	# One first introduction, then selecting a beer for the group from a counter stool.
	SaveData.progress.erase("oyster_bar")
	var stool_approach:=lobby._bar_room.seat_release_point(p,lobby.players,4)
	p.accept_lobby_portal_position(stool_approach);await frames(3)
	var hub:OysterBarHub=lobby._oyster.hub
	hub.open_npc_talk("counter")
	while hub._tavern.visible:hub._tavern._advance()
	check(SaveData.get_oyster_available_chapter("counter")!=0,"counter introduction is read once")
	check(lobby._handle_blue_oyster_seat(p,4),"bar stool after intro")
	await frames(4)
	check(hub.is_seat_picker_open(),"newly seated player receives centered game picker")
	hub._on_picker_selected("group_beer")
	check(hub._tavern.visible and hub._tavern.mode=="drinks" and hub._tavern._group_order,"group drink choice directly from seat")
	hub._tavern._select_drink(OysterLoreData.get_drink("salt_lager"))
	await frames(4)
	check(lobby._oyster.toast_drink_id=="salt_lager" and is_instance_valid(lobby._delta_table) and lobby._delta_table.mode=="toast","selected beer reaches session, not a random replacement")
	check(SaveData.get_oyster_mugs_used()==0,"no individual consumption before collective grant")
	if is_instance_valid(lobby._delta_table):
		lobby._oyster.elapsed=lobby._oyster.ToastRules.FINISH_TIME-.03
		await frames(5)
		check(SaveData.get_oyster_mugs_used()==1 and SaveData.get_oyster_intoxication()==1,"one collective drink grant")
		lobby._delta_table.queue_free();await frames(3)
	lobby._oyster._reset();await frames(2)
	check(lobby.request_blue_oyster_seat(),"stand after group drink");await frames(3)
	check(SaveData.consume_oyster_beer("sober_lager",false)==0 and SaveData.get_oyster_intoxication()==0 and SaveData.get_oyster_mugs_used()==1,"sober lager clears effects without resetting the hidden allowance")
	# Place at clear point facing a long boundary and use actual CharacterBody
	# collision to verify the static border cannot be crossed.
	p.accept_lobby_portal_position(lobby._bar_room.global_position+BlueOysterRoom.iso(135.,156.))
	await frames(2)
	var motion:=p.move_and_collide(Vector2(0,250))
	check(motion!=null and lobby.is_in_blue_oyster(p),"actual collision prevents escaping into void")
	p.accept_lobby_portal_position(lobby._bar_room.global_position+BlueOysterRoom.DOOR)
	await frames(20);press_e();await capture_portal("exit");await frames(3)
	check(not inside(1) and camera_outside() and same_avatar(),"E exit preserves avatar and restores exterior camera")
	# Station shortcut remains personal, uses a real skin menu, not a stand-in scene.
	await frames(20);lobby._open_skin_modal()
	check(lobby.request_blue_oyster_entry(true),"ordinary local station UI shortcut accepted")
	await frames(2)
	check(inside(1) and not lobby.is_any_menu_open(),"station menu closes only on confirmed portal arrival")
	check(not lobby.request_blue_oyster_entry(true),"duplicate entry is rejected")
	exit_test()

func host_four()->void:
	track()
	check(count_inside()==0,"all four start in camp")
	lobby._open_skin_modal()
	check(lobby.request_blue_oyster_entry(true),"host station button enters")
	check(inside(1) and count_inside()==1 and camera_inside(),"only host moved; three clients remain in camp")
	if not await wait_for(func()->bool:return count_inside()==4,18.):
		check(false,"all four independent entries");exit_test();return
	check(same_avatar(),"same host avatar and selected card")
	check(depth_sorted(),"all arriving players depth-sorted immediately; furniture in front/behind correctly")
	proof_dump()
	var minimum:=INF
	for a in lobby.players:
		for b in lobby.players:
			if a!=b:minimum=minf(minimum,a.global_position.distance_to(b.global_position))
	check(minimum>23.,"four actor positions nonoverlapping min %.2f"%minimum)
	if not await wait_for(func()->bool:return peer_ack.size()==3 and peer_ack.values().all(func(v):return int(v)>=1),14.):
		check(false,"clients confirm own view and inventory");exit_test();return
	for slot in range(1,5):
		var pl:PlayerEntity=lobby.players_by_slot[slot];var approach:=lobby._bar_room.seat_release_point(pl,lobby.players,slot-1)
		if not approach.is_finite():check(false,"approach to seat %d"%slot);exit_test();return
		pl.accept_lobby_portal_position(approach)
		# host's local seat action and client request validation use same authority.
		if slot==1:check(lobby._handle_blue_oyster_seat(pl,0),"host takes chair 0")
	lobby._broadcast_lobby_snapshot()
	if not await wait_for(func()->bool:return seat_count()==4,18.):check(false,"four independent actual chairs");exit_test();return
	await frames(5);check(lobby.players.all(func(q):return seat_valid(q,q.player_index-1)),"all four actual rigs seated at unique spots")
	proof_dump()
	check(not lobby._handle_blue_oyster_seat(actor(),1),"cannot steal occupied chair")
	if not await wait_for(func()->bool:return peer_ack.values().all(func(v):return int(v)>=3),10.):check(false,"all clients confirm occupied chairs");exit_test();return
	if "--games" in OS.get_cmdline_user_args():await shared_games()
	check(lobby.request_blue_oyster_seat(),"host stands")
	if not await wait_for(func()->bool:return seat_count()==0,16.):check(false,"all independently stand");exit_test();return
	# Place only slot 2 at the doorway as a test-only setup; the subsequent
	# E must travel through its actual reliable LAN action, not host teleport.
	lobby.players_by_slot[2].accept_lobby_portal_position(lobby._bar_room.global_position+BlueOysterRoom.DOOR)
	if not await wait_for(func()->bool:return not inside(2) and count_inside()==3,16.):
		check(false,"client E exits");exit_test();return
	check(inside(1) and inside(3) and inside(4) and camera_inside(),"client exit does not move host or other two guests")
	if not await wait_for(func()->bool:return peer_ack.size()==3 and peer_ack.values().all(func(v):return int(v)>=4),12.):
		check(false,"all clients verify independent exit views");exit_test();return
	# Exit host only, leave the two guests in the bar; then close connection.
	actor().accept_lobby_portal_position(lobby._bar_room.global_position+BlueOysterRoom.DOOR)
	await frames(18);press_e();await frames(3)
	check(not inside(1) and not inside(2) and inside(3) and inside(4) and same_avatar(),"host E exits alone; two guests remain")
	await frames(24)
	exit_test()

func client_four()->void:
	track()
	if not await wait_for(func()->bool:return inside(1),15.):
		check(false,"host entrance replicates");exit_test();return
	check(not inside(self_slot) and camera_outside(),"other player's inside state does not warp this camera")
	lobby._open_skin_modal()
	check(lobby.request_blue_oyster_entry(true),"own real menu shortcut requests server confirmation")
	if not await wait_for(func()->bool:return inside(self_slot) and count_inside()==4,16.):
		check(false,"own confirmation and all guests replicate");exit_test();return
	check(depth_sorted(),"all replicated players depth-sorted in arrival snapshot")
	await frames(3)
	check(camera_inside() and same_avatar() and not lobby.is_any_menu_open(),"client own confirmed camera, same avatar/skin/card, menu closed")
	nm.send_client_ping(Vector2(-10000.,1.))
	# Wait for host's test-only positioning near each assigned unique chair.
	if not await wait_for(func()->bool:return actor().global_position.distance_to(lobby._bar_room.seat_world(self_slot-1))<=32. and seat_count()>=1,18.):check(false,"near personal chair");exit_test();return
	nm.send_client_weapon_action("lobby_bar_seat",self_slot-1)
	if not await wait_for(func()->bool:return seat_count()==4 and seat_valid(actor(),self_slot-1),18.):check(false,"own authoritative seat & four peers");exit_test();return
	check(same_avatar() and camera_inside(),"local seated gear/camera unchanged")
	nm.send_client_ping(Vector2(-10000.,3.))
	if "--games" in OS.get_cmdline_user_args():await shared_games()
	if not await wait_for(func()->bool:return int(lobby.players_by_slot[1].get_meta("lobby_bar_seat",-1))<0,15.):check(false,"host stands first");exit_test();return
	check(lobby.request_blue_oyster_seat(),"own reliable stand request")
	if not await wait_for(func()->bool:return int(actor().get_meta("lobby_bar_seat",-1))<0,10.):check(false,"stand confirmed");exit_test();return
	if self_slot==2:
		if not await wait_for(func()->bool:return actor().global_position.distance_to(lobby._bar_room.global_position+BlueOysterRoom.DOOR)<BlueOysterRoom.DOOR_RADIUS,12.):
			check(false,"host test setup at exit");exit_test();return
		press_e()
		if not await wait_for(func()->bool:return not inside(self_slot),10.):
			check(false,"local exit confirmation");exit_test();return
		check(camera_outside() and same_avatar() and inside(1) and inside(3) and inside(4),"only exiting client restored outside")
	else:
		if not await wait_for(func()->bool:return not inside(2),18.):
			check(false,"other client exit replicated");exit_test();return
		check(camera_inside() and inside(self_slot) and same_avatar(),"staying guest camera/actor unchanged by other client's exit")
	nm.send_client_ping(Vector2(-10000.,4.))
	if not await wait_for(func()->bool:return not nm.is_client(),18.):
		check(false,"host loss returns to local lobby");exit_test();return
	await frames(25)
	check(camera_outside() and not lobby.is_in_blue_oyster(actor()),"host leave clears local interior presentation")
	exit_test()

func shared_games()->void:
	for duel in [false,true]:
		if self_slot==1:lobby._open_delta_table(duel)
		else:
			if not await wait_for(func():return lobby._oyster.offer!=""):
				check(false,"invite");return
			lobby._oyster.send("decline" if duel and self_slot==4 else "accept")
			if duel and self_slot==4:
				if not await wait_for(func():return lobby._oyster.nearby):
					check(false,"watch available");return
				press_e()
		if not await wait_for(func():return is_instance_valid(lobby._delta_table) and lobby._delta_table.started):
			check(false,"ready");return
		var panel = lobby._delta_table
		if duel:
			if not await wait_for(func():return panel.elapsed>=0):
				check(false,"countdown");return
			check(panel.stage.actors.size()==2 and (self_slot!=4 or panel.seat<0),"duel pair and spectators")
			if self_slot==4:panel.queue_free()
			await get_tree().create_timer(.6).timeout
			if self_slot==1:
				check(lobby._oyster.phase=="fight","spectator exit leaves match running")
				panel.queue_free()
		else:
			panel.stage.begin()
			check(panel.hands.size()==4 and panel.deck.size()==79 and panel.hands[1][0]==null,"four private hands")
			if self_slot==1:
				var index:=-1
				for i in 7:
					if panel._legal(panel.hands[0][i]):index=i;break
				panel._play(index,"leaf")
			check(await wait_for(func():return panel.version==1),"authoritative first move")
			if self_slot==1:
				await get_tree().create_timer(.6).timeout
				panel.queue_free()
		if not await wait_for(func():return not is_instance_valid(lobby._delta_table)):
			check(false,"exit");return
		await frames(5)

func host_pair()->void:
	track();lobby._open_skin_modal();check(lobby.request_blue_oyster_entry(true),"host personal station entry")
	if not await wait_for(func()->bool:return count_inside()==2,20.):check(false,"pair independent entries");exit_test();return
	check(camera_inside() and same_avatar(),"pair host local view")
	var p:=actor();var guest:PlayerEntity=lobby.players_by_slot[2]
	var a:=lobby._bar_room.seat_release_point(p,lobby.players,0);p.accept_lobby_portal_position(a)
	check(lobby._handle_blue_oyster_seat(p,0),"host own chair")
	var b:=lobby._bar_room.seat_release_point(guest,lobby.players,1);guest.accept_lobby_portal_position(b);lobby._broadcast_lobby_snapshot()
	if not await wait_for(func()->bool:return seat_count()==2 and peer_ack.get(2,0)>=3,18.):check(false,"pair actual guest seat confirmed");exit_test();return
	check(seat_valid(p,0) and seat_valid(guest,1),"both actual native rigs seated, no duplicates")
	proof_dump()
	check(not lobby._handle_blue_oyster_seat(guest,0),"duplicate or occupied seat rejected")
	check(lobby.request_blue_oyster_seat(),"host stands independently")
	if not await wait_for(func()->bool:return int(guest.get_meta("lobby_bar_seat",-1))<0,15.):check(false,"guest stand independently confirmed");exit_test();return
	if not await wait_for(func()->bool:return not inside(2) and peer_ack.get(2,0)>=4,32.):check(false,"guest E exits");exit_test();return
	check(inside(1) and camera_inside() and same_avatar(),"guest exit leaves host inside")
	exit_test()
func walk_client_to_door()->bool:
	var room:=lobby._bar_room
	var start:=Vector2i(round((actor().global_position.x-room.global_position.x)/6.),round((actor().global_position.y-room.global_position.y)/6.))
	var target:=Vector2i(round(BlueOysterRoom.DOOR.x/6.),round(BlueOysterRoom.DOOR.y/6.))
	var queue:Array[Vector2i]=[start];var prev:Dictionary={start:start};var cursor:=0;var found:=false
	while cursor<queue.size():
		var q:=queue[cursor];cursor+=1
		if Vector2(q).distance_to(Vector2(target))<=2.:target=q;found=true;break
		for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var n:Vector2i=q+delta
			if prev.has(n) or not room.is_clear_local(Vector2(n)*6.):continue
			prev[n]=q;queue.append(n)
	if not found:return false
	var path:Array[Vector2i]=[];var step:=target
	while step!=start:path.push_front(step);step=prev[step]
	var deadline:=Time.get_ticks_msec()+20000
	for cell in path:
		var dest:=room.global_position+Vector2(cell)*6.
		while actor().global_position.distance_to(dest)>4.4:
			if Time.get_ticks_msec()>deadline:
				for name in ["p1_move_left","p1_move_right","p1_move_up","p1_move_down"]:Input.action_release(name)
				return false
			var delta:=dest-actor().global_position
			for spec in [["p1_move_left",delta.x< -2.5],["p1_move_right",delta.x>2.5],["p1_move_up",delta.y< -2.5],["p1_move_down",delta.y>2.5]]:
				if bool(spec[1]):Input.action_press(str(spec[0]))
				else:Input.action_release(str(spec[0]))
			await frames(1)
	for name in ["p1_move_left","p1_move_right","p1_move_up","p1_move_down"]:Input.action_release(name)
	await frames(6)
	return actor().global_position.distance_to(room.global_position+BlueOysterRoom.DOOR)<=BlueOysterRoom.DOOR_RADIUS

func client_pair()->void:
	track()
	if not await wait_for(func()->bool:return inside(1),15.):check(false,"host personal entry replicated");exit_test();return
	check(camera_outside(),"before own entry host does not warp guest")
	lobby._open_skin_modal();check(lobby.request_blue_oyster_entry(true),"guest own station request")
	if not await wait_for(func()->bool:return count_inside()==2,15.):check(false,"pair entries replicated");exit_test();return
	if not await wait_for(func()->bool:return seat_count()>=1 and actor().global_position.distance_to(lobby._bar_room.seat_world(1))<=32.,18.):check(false,"near seat 1");exit_test();return
	nm.send_client_weapon_action("lobby_bar_seat",1)
	if not await wait_for(func()->bool:return seat_count()==2 and seat_valid(actor(),1),18.):check(false,"guest personal seat confirmed");exit_test();return
	check(camera_inside() and same_avatar(),"guest retains skin and selected gear");nm.send_client_ping(Vector2(-10000.,3.))
	if not await wait_for(func()->bool:return int(lobby.players_by_slot[1].get_meta("lobby_bar_seat",-1))<0,15.):check(false,"host stood");exit_test();return
	check(lobby.request_blue_oyster_seat(),"guest stands individually")
	if not await wait_for(func()->bool:return int(actor().get_meta("lobby_bar_seat",-1))<0,10.):check(false,"guest stand confirmed");exit_test();return
	check(await walk_client_to_door(),"guest walks normally to door without test teleport")
	lobby._update_active_zone();print("CLIENT E zone=",lobby._active_zone_id," pending=",lobby._bar_pending_until-Time.get_ticks_msec()," menu=",lobby.is_any_menu_open())
	press_e()
	if not await wait_for(func()->bool:return not inside(2),10.):check(false,"guest exit confirmed");exit_test();return
	check(camera_outside() and same_avatar() and inside(1),"guest exit preserves local profile and host stays");nm.send_client_ping(Vector2(-10000.,4.))
	await frames(12);exit_test()
