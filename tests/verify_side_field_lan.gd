extends Node
## Real two-process ENet, physical notebook with owner-checked delivery.
const PORT:=18364
var host:=true
var nm:Node
var w:MissionWorld
var diary:RefCounted
var index:=-1
var launched:=false
var begin:=0
var step:=-1
var ack:=-2
var last_send:=0
var failures:=0
var finish_at:=0
func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	host="--client" not in OS.get_cmdline_user_args()
	get_tree().current_scene=null;begin=Time.get_ticks_msec()
	nm=get_node("/root/NetworkManager")
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	var result:int=nm.host_game(PORT) if host else nm.join_game("127.0.0.1",PORT)
	print("DIARY_LAN connect host=",host," result=",result)
	if result!=OK:get_tree().quit(1)
func check(ok:bool,msg:String)->void:
	print("DIARY_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:failures+=1
func publish(n:int)->void:
	w.mission_state["qa_physical_diary"]=n
	w._refresh_side_intel();w._publish_mission_state(null)
	w._refresh_net_registry();w._broadcast_world_snapshot()
func press_e()->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_E;event.pressed=true
	w._input(event)
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>130000:push_error("DIARY_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		launched=true
		var seed_value:=-1
		for seed in range(1,81):
			if not "side_sam" in MissionGenerator.generate_summary(seed,2).side_types:continue
			var plan:=MissionGenerator.generate(seed,2)
			if plan.side_objectives.any(func(entry):return entry.id=="side_sam" and not plan.mission_side_sites.get(entry.index,{}).is_empty()):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		print("DIARY_LAN launching ",seed_value)
		nm.start_operation(seed_value,2,{})
	if not is_instance_valid(w):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate):return
		w=candidate;w.set_process(false);w.set_physics_process(false)
		w._end_intro();w.phase="station"
		for p in w.players:
			p.set_physics_process(false)
			if p.airlift_active:p.finish_airlift()
			p.input_locked=false
		for i in w.side_jobs.size():
			if w.side_jobs[i].id=="side_sam":diary=w.side_jobs[i];index=i;break
		if not is_instance_valid(diary):get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(w._on_client_ping_requested):nm.client_ping_requested.disconnect(w._on_client_ping_requested)
		w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
		var entry:Dictionary={}
		for candidate_entry in w.plan.side_objectives:
			if candidate_entry.id=="side_sam" and Vector2(candidate_entry.pos).distance_to(diary.zone)<100.:entry=candidate_entry;break
		var site:Dictionary=w.plan.mission_side_sites.get(entry.get("index",-1),{})
		check(not site.is_empty() and site.parcel_points.size()==2,"actual weather and receiving landmarks")
		print("FIELD_SITE_HASH ",hash([site.get("parts",[]),site.get("parcel_points",[])]))
		print("DIARY_LAN world ready host=",host)
	var p:=w._get_local_player()
	if host:
		var guest:=w._get_player_by_index(2)
		if not diary.ready:
			diary.tick(.5)
			if not diary.ready:return
		if step==-1 and ack>=-1:
			p.global_position=diary.zone
			guest.global_position=diary.zone+Vector2(190,190)
			check(w._perform_archive_action(p,index*4),"host searches physical post")
			diary.tick(4.1)
			guest.global_position=diary.book_pos
			step=0;publish(0)
		elif step==0 and ack>=0 and diary.carrier_slot==2:
			p.global_position=diary.receiver_pos;guest.global_position=diary.receiver_pos
			check(not w._perform_archive_action(p,index*4+2),"non-owner cannot submit guest's actual diary")
			step=1;publish(1)
		elif step==1 and ack>=1 and diary.stage==2:
			check(diary.carrier_slot==0 and not guest.carrying_cargo and diary.book.visible and not diary.done,"guest hands actual object to archive")
			guest.global_position=diary.receiver_pos+Vector2(170,170)
			diary.tick(2.1)
			check(diary.done and w._side_bonus()==diary.bonus_xp and not w._perform_archive_action(guest,index*4+2),"one completion while away")
			step=2;publish(2)
		elif step==2 and ack>=2:
			print("DIARY_LAN_RESULT host failures=",failures);finish_at=now+4000
		if now-last_send>=200:
			last_send=now;w._publish_mission_state(null);w._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(w.mission_state.get("qa_physical_diary",-1))
	if seen<=step:return
	if seen==0:
		if diary.stage!=1 or not diary.book.visible:return
		p.global_position=diary.book_pos
		check(not p.carrying_cargo and diary.field_terminal_offer().is_empty(),"client sees physical object, no panel")
		press_e()
	elif seen==1:
		if diary.carrier_slot!=2 or not p.carrying_cargo or p.cargo_texture!=diary.DIARY:return
		p.global_position=diary.receiver_pos
		w._update_dispatch_prompt(p)
		check(w._dispatch_prompt.visible and w._dispatch_prompt.text.contains("[E] ПЕРЕДАТЬ ЖУРНАЛ"),"guest actual held art and owner-only handoff prompt")
		press_e();nm.send_client_context_action("archive_record",index*4+2)
	elif seen==2:
		if not diary.done or p.carrying_cargo:return
		check(diary.stage==3 and diary.desk.texture==diary.RECEIVED and diary.book.visible and w._side_bonus()==diary.bonus_xp,"guest sees accepted archive and one bonus")
	step=seen;nm.send_client_ping(Vector2(-10000.,float(seen)))
	if seen==2:
		print("DIARY_LAN_RESULT client failures=",failures);finish_at=now+400
