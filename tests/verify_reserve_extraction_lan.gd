extends Node
## Real ENet peers; existing objective completion is a controlled fixture.
## Actual briefing choice B, full insertion, waypost, guest E input, helicopter, boarding and debrief.
const PORT:=18176
const SCREEN:=preload("res://ui/loadout_screen.tscn")
const SEED:=22
const LEVEL:=4
var host:=true
var nm:Node
var sd:Node
var world:MissionWorld
var begin:=0
var launched:=false
var prep_started:=false
var selected_verified:=false
var screen:LoadoutScreen
var alt:=Vector2.ZERO
var original:=Vector2.ZERO
var original_extract:=Vector2.ZERO
var roster:Dictionary={1:{"name":"ХОСТ","ready":false},2:{"name":"ГОСТЬ","ready":false}}
var step:=-1
var ack:=-2
var failures:=0
var last_send:=0
var qa_ready:=false
var busy:=false
var primary:=Vector2.ZERO
var reserve:=Vector2.ZERO
var post
var before_xp:=0
var end_events:=0
var end_at:=0

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	host="--client" not in OS.get_cmdline_user_args()
	nm=get_node("/root/NetworkManager");sd=get_node("/root/SaveData")
	before_xp=sd.get_xp()
	get_tree().current_scene=null;begin=Time.get_ticks_msec()
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	nm.match_ended_received.connect(func(_reason,_a,_b,_c,_d,_e):end_events+=1)
	var plan:=MissionGenerator.generate(SEED,LEVEL)
	if plan.landing_sites.size()!=2 or not "side_waypost" in plan.side_types:get_tree().quit(1);return
	original=plan.landing_pos;alt=plan.landing_sites[1];original_extract=plan.extract_pos
	screen=SCREEN.instantiate() as LoadoutScreen;add_child(screen)
	screen.set_mission_info({"seed":SEED,"difficulty":LEVEL,"name":plan.name})
	nm.loadout_phase_received.connect(func(r):
		screen.open_loadout(r,1 if host else 2);screen._briefing_button.pressed.emit())
	nm.loadout_roster_updated.connect(func(r):screen.set_roster(r))
	screen.landing_site_changed.connect(func(index):
		if host and nm.set_operation_landing_site(index,SEED,LEVEL):nm.update_loadout_roster(roster))
	if host:assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func _check(ok:bool,label:String)->void:
	print("RESERVE_LAN ", "HOST " if host else "CLIENT ",label," ok=",ok)
	if not ok:failures+=1

func _mark()->bool:
	world._update_extraction_terminal(world._get_local_player())
	world._update_minimap(1.)
	return world._hud.tactical_map.objective_data.any(func(item):return bool(item.get("reserve_evac",false)) and Vector2(item.pos)==reserve)

func _publish(n:int)->void:
	world.mission_state["qa_reserve_step"]=n
	world._publish_mission_state(null)
	world._broadcast_world_snapshot()

func _post_complete()->bool:
	var p:=world._get_local_player()
	p.global_position=post.map_pos
	var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
	world._input(e)
	if not is_instance_valid(world._field_terminal) or not world._field_terminal.visible:return false
	var panel:Control=world._field_terminal
	for v in panel.puzzle.target:panel.cursor=int(v);panel.command("confirm")
	p.global_position=post.radio_pos
	post.tick(4.)
	if post.done:return false
	p.global_position=post.zone+Vector2(-160,120)
	post.tick(6.1)
	return post.done and not p.input_locked and post.reserve_report==1

func _shot(name:String)->void:
	if "--capture" not in OS.get_cmdline_user_args():return
	busy=true
	for i in 5:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-reserve-lan/"+name+".png")
	busy=false

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>160000:push_error("RESERVE_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if busy:return
	var scene:=get_tree().current_scene
	if scene is ScreenDebrief:
		if end_at!=0:return
		end_at=now;busy=true
		var summary:Dictionary=scene.mission_summary
		var slots:Array=summary.get("evacuated_slots",[])
		var amount:int=int(summary.get("xp_breakdown",{}).get("total_xp",0))
		var valid:bool=bool(summary.get("success",false)) and slots.has(1) and slots.has(2) and slots.size()==2 and amount>0 and sd.get_xp()-before_xp==amount and (host or end_events==1)
		_check(valid,"shared debrief and one XP grant, slots="+str(slots)+" gain="+str(sd.get_xp()-before_xp))
		print("RESERVE_LAN_RESULT host=",host," failures=",failures)
		await get_tree().create_timer(6. if host else .25).timeout
		get_tree().quit(0 if failures==0 else 1);return
	if host and not prep_started and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		prep_started=true;nm.open_loadout_phase(roster)
	if screen.visible and screen._briefing_overlay.visible and not selected_verified:
		if host:
			screen._briefing_landing.pressed.emit()
			if nm.operation_landing_site!=1:return
		if screen.planned_landing_site!=1:return
		selected_verified=true
		_check(screen._briefing_chart.insertion==alt and screen._briefing_note.text.contains("Путевой пост может открыть резерв"),"briefing B, conditional note")
		screen._briefing_close.pressed.emit()
		nm.report_loadout_ready(1 if host else 2,true,screen.get_weapon_loadout(),screen.current_stratagems)
		screen.hide()
	if host and selected_verified and not launched and nm.all_operation_ready():
		launched=true;nm.start_operation(SEED,LEVEL,{})
	if not is_instance_valid(world):
		var candidate:=scene as MissionWorld
		if not is_instance_valid(candidate) or candidate.phase!="station":return
		world=candidate
		_check(selected_verified and world.landing_pos==alt and world.extract_pos==original_extract and world.landing_pos!=original,"actual arrival at B, primary unchanged")
		world.set_process(false);world.set_physics_process(false)
		for p in world.players:
			p.set_physics_process(false)
			if p.airlift_active:p.finish_airlift()
			p.input_locked=false
		primary=world.extract_pos;reserve=world.landing_pos
		for job in world.side_jobs:
			if job.id=="side_waypost":post=job
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		if post==null:get_tree().quit(1);return
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		print("RESERVE_LAN_READY host=",host," primary=",primary," reserve=",reserve)
	if not host and not qa_ready and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	if host:
		var actor:=world._get_player_by_index(1)
		var guest:=world._get_player_by_index(2)
		if step==-1 and ack>=-1:
			_check(not world.reserve_extraction_available() and not _mark(),"initial reserve hidden")
			step=0;_publish(0)
		elif step==0 and ack>=0:
			var done:=_post_complete()
			world._refresh_reserve_extraction()
			var early:=not world.reserve_extraction_available() and not _mark()
			_check(done and early and post.status()=="РЕЗЕРВ ПОСЛЕ ЦЕЛЕЙ" and post.pack().size()==2,"actual post recorded away, route reported but reserve hidden")
			step=1;_publish(1)
		elif step==1 and ack>=1:
			if world.objectives.any(func(obj):return obj.mode=="rescue"):
				_check(false,"fixture must be non-rescue");get_tree().quit(1);return
			for obj in world.objectives:obj.done=true
			world._complete_station()
			actor.global_position=world._console_at_pad(primary)
			guest.global_position=world._console_at_pad(reserve)
			_check(world.reserve_extraction_available() and _mark() and world.extract_pos==primary,"actual waypost and resolved main objectives open two sites")
			step=2;_publish(2)
		elif step==2 and bool(world.mission_state.get("force_call_extraction",false)):
			var selected:=world._reserve_extract_selected and world.extract_pos==reserve and world.extraction_state=="idle"
			var locked:=not world._request_extraction_at(actor)
			world._tick_extraction(0.)
			_check(selected and locked and world.extraction_state=="holding" and not _mark() and world.extract_pos==reserve,"guest E selects reserve; second primary request rejected in same tick")
			step=3;_publish(3)
		elif step==3 and ack>=3:
			actor.global_position=reserve+Vector2(-20,0);guest.global_position=reserve+Vector2(20,0)
			world.extraction_timer=.01;world._tick_extraction(.02)
			for i in 60:
				if world.extraction_heli_touchdown():break
				world._tick_extraction(.05)
			_check(world.extraction_heli_touchdown() and world._heli.position.distance_to(reserve)<1. and sd.get_xp()==before_xp,"actual landing at reserve, no early rewards")
			step=4;_publish(4)
		elif step==4 and ack>=4:
			world._tick_extraction(.05);step=5
		if step<5 and now-last_send>200:
			last_send=now
			if step<0:world._publish_mission_state(null)
			world._broadcast_world_snapshot()
		return
	var n:=int(world.mission_state.get("qa_reserve_step",-1))
	if n<=step:return
	qa_ready=true;step=n
	var actor:=world._get_local_player()
	if n==0:
		_check(not world.reserve_extraction_available() and not _mark(),"initial reserve hidden on client")
	elif n==1:
		_check(post.done and post.reserve_report==1 and post.status()=="РЕЗЕРВ ПОСЛЕ ЦЕЛЕЙ" and not world.reserve_extraction_available() and not _mark(),"authoritative report before main goals, no early marker")
	elif n==2:
		var choices:=world.reserve_extraction_available() and _mark() and world.extract_pos==primary and Vector2(world._hud.tactical_map.extract_pos)==primary
		_check(choices and post.status()=="РЕЗЕРВ ОТКРЫТ","both terminal choices visible on client")
		actor.global_position=world._console_at_pad(reserve);actor.input_locked=false
		world._update_extraction_terminal(actor)
		world._hud.toggle_tactical_map();await _shot("client-choices");world._hud.toggle_tactical_map()
		var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
		world._input(e)
	elif n==3:
		var ring:PackedFloat32Array=world.mission_state.get("rings",PackedFloat32Array())
		var same_ring:=ring.size()==4 and Vector2(ring[0],ring[1]).distance_to(reserve)<1.
		_check(world._reserve_extract_selected and world.extract_pos==reserve and world.extraction_state=="holding" and not _mark() and same_ring and Vector2(world._hud.tactical_map.extract_pos)==reserve,"confirmed choice and single synced ring")
	elif n==4:
		world._tick_client_extraction_visual(1.)
		_check(world.extraction_heli_touchdown() and is_instance_valid(world._heli) and world._heli.position.distance_to(reserve)<1. and sd.get_xp()==before_xp,"client sees landed transport at selected reserve")
		world.camera.global_position=reserve;world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._hud.toggle_tactical_map();world._update_minimap(1.);await _shot("client-landed");world._hud.toggle_tactical_map()
	nm.send_client_ping(Vector2(-10000.,float(n)))
