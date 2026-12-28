extends Node
## Real ENet peers independently open and claim actual optional cache parcels.
const PORT:=18356
var host:=true
var nm:Node
var world:MissionWorld
var cache:RefCounted
var cache_index:=-1
var launched:=false
var begin:=0
var step:=-1
var ack:=-2
var last_send:=0
var failures:=0
var finish_at:=0
var last_status:=0
var ground_trophy:TrophyPickup
var ground_pos:=Vector2.ZERO
var trophy_before:=0
func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	host="--client" not in OS.get_cmdline_user_args()
	get_tree().current_scene=null;begin=Time.get_ticks_msec()
	nm=get_node("/root/NetworkManager")
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	var result:int=nm.host_game(PORT) if host else nm.join_game("127.0.0.1",PORT)
	print("CACHE_LAN connect host=",host," result=",result)
	if result!=OK:get_tree().quit(1)
func check(ok:bool,msg:String)->void:
	print("CACHE_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:failures+=1
func publish(n:int)->void:
	world.mission_state["qa_cache_physical"]=n
	world._refresh_side_intel();world._update_minimap(1.);world._publish_mission_state(null)
	world._refresh_net_registry(true);world._broadcast_world_snapshot()
func press_e()->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_E;event.pressed=true
	world._input(event)
func fill(actor:PlayerEntity)->void:
	for item in actor.weapons+actor.operation_slots.values()+[actor.operation_grenade]:
		if is_instance_valid(item):item.refill_operation_supply()
	actor.medkits=PlayerEntity.MAX_MEDKITS
func supplies()->Array:
	return world._field_stashes.filter(func(crate):return is_instance_valid(crate) and not crate.is_queued_for_deletion() and crate.is_available and cache.points.any(func(point):return Vector2(point).distance_to(crate.global_position)<3.))
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>130000:push_error("CACHE_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
		return
	if now-last_status>15000 and not is_instance_valid(world):
		last_status=now
		print("CACHE_LAN settling host=",host," peers=",nm.get_connected_peer_count()," roster=",nm.players_info.size()," active=",launched)
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		launched=true
		var seed_value:=-1
		for seed in range(1,81):
			if not "side_cache" in MissionGenerator.generate_summary(seed,2).side_types:continue
			var plan:=MissionGenerator.generate(seed,2)
			if plan.side_objectives.any(func(entry):return entry.id=="side_cache" and not plan.mission_side_sites.get(entry.index,{}).is_empty()):seed_value=seed;break
		if seed_value<0:push_error("No cache seed found");get_tree().quit(1);return
		print("CACHE_LAN launching seed=",seed_value)
		nm.start_operation(seed_value,2,{})
	if not is_instance_valid(world):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate):return
		world=candidate;world.set_process(false);world.set_physics_process(false)
		world._end_intro();world.phase="station"
		for p in world.players:
			p.set_physics_process(false)
			if p.airlift_active:p.finish_airlift()
			p.input_locked=false
		for i in world.side_jobs.size():
			if world.side_jobs[i].id=="side_cache":cache=world.side_jobs[i];cache_index=i;break
		if not is_instance_valid(cache):push_error("Missing cache for seed="+str(world.mission_seed));get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		var entry:Dictionary={}
		for candidate_entry in world.plan.side_objectives:
			if candidate_entry.id=="side_cache" and Vector2(candidate_entry.pos)==cache.zone:entry=candidate_entry;break
		var site:Dictionary=world.plan.mission_side_sites.get(entry.get("index",-1),{})
		check(not site.is_empty() and cache.points==site.parcel_points,"real parcel locations beside physical shelter")
		print("CACHE_SITE_HASH ",hash([site.get("parts",[]),site.get("parcel_points",[])]))
		print("CACHE_LAN ready host=",host)
	var p:=world._get_local_player()
	if host:
		var guest:=world._get_player_by_index(2)
		if step==-1 and ack>=-1:
			fill(p);fill(guest)
			p.global_position=cache.zone+Vector2(0,125);guest.global_position=cache.zone+Vector2(190,190)
			step=0;publish(0)
		elif step==0 and ack>=0:
			check(not bool(cache.state.get("cache_terminal_started",false)),"far guest rejected")
			guest.global_position=cache.zone;step=1;publish(1)
		elif step==1 and ack>=1 and bool(cache.state.get("cache_terminal_started",false)):
			guest.global_position=cache.points[1];p.global_position=cache.points[0]
			cache.tick(4.1)
			check(cache.flags==1 and cache.parcels[0].visible and cache.parcels[1].visible,"actual opening completed while independent players away")
			step=2;publish(2)
		elif step==2 and ack>=2 and cache.count()==1:
			check(cache.flags==5 and not cache.done,"guest claimed only right parcel")
			check(world._perform_archive_action(p,cache_index*4+1) and cache.done and world._side_bonus()==cache.bonus_xp,"host independently claims left, shared reward once")
			step=3;publish(3)
		elif step==3 and ack>=3:
			var packs:=supplies()
			world._update_minimap(1.);world._hud.set_tracked_side(cache_index)
			var guide:Dictionary=world._hud.tracked_side()
			check(guide.get("resource_available",false) and int(guide.get("resource_count",0))==2 and int(guide.get("resource_capacity",0))==2,"host sees selectable completed reserve 2/2")
			check(packs.size()==2 and not guest.field_supply_available() and not p.field_supply_available(),"both recovered packs retained for fully stocked squad")
			if packs.size()!=2:get_tree().quit(1);return
			var right:SupplyPickup
			for c in packs:
				if c.global_position.distance_to(cache.points[1])<3.:right=c;break
			if not is_instance_valid(right):get_tree().quit(1);return
			guest.medkits=PlayerEntity.MAX_MEDKITS-1
			right._collect_by(guest);right._collect_by(guest)
			check(guest.medkits==PlayerEntity.MAX_MEDKITS and supplies().size()==1 and world._side_bonus()==cache.bonus_xp,"authoritative guest inventory consumes one package, no duplicates")
			step=4;publish(4)
		elif step==4 and ack>=4:
			var entries:Array=world.plan.trophies.filter(func(e):return e.id=="trophy_5")
			if entries.size()!=1:get_tree().quit(1);return
			ground_pos=Vector2(entries[0].pos)
			for t in world._trophies:
				if is_instance_valid(t) and t.trophy_id=="trophy_5":ground_trophy=t;break
			check(is_instance_valid(ground_trophy) and world.is_spawn_pos_walkable(ground_pos,0.) and not world.plan.trophy_prop_exclusions.any(func(r):return r.has_point(ground_pos)),"actual repaired dogtag on dry exposed ground")
			if not is_instance_valid(ground_trophy):get_tree().quit(1);return
			trophy_before=int(guest.carried_trophies.dogtag)
			guest.global_position=ground_pos;guest.input_locked=false
			world.mission_state["qa_ground_pos"]=ground_pos
			world.mission_state["qa_ground_before"]=trophy_before
			world.mission_state["qa_ground_hash"]=hash(world.plan.trophies)
			step=5;publish(5)
		elif step==5 and ack>=5:
			check(ground_trophy.map_discovered,"host registered the squad's actual discovery")
			var away:=world.landing_pos
			if away.distance_to(ground_pos)<800.:away=Vector2(MissionGenerator.MAP_WIDTH,MissionGenerator.MAP_HEIGHT)*.5
			if away.distance_to(ground_pos)<800.:away=Vector2(350.,350.)
			p.global_position=away;guest.global_position=away
			step=6;publish(6)
			check(ground_trophy.map_discovered and away.distance_to(ground_pos)>420.,"host retains find after both leave")
		elif step==6 and ack>=6:
			check(world._hud.tracked_find_id.is_empty() and world._hud.tracked_side_index==cache_index,"guest route does not overwrite host route")
			guest.global_position=ground_pos;guest.input_locked=false
			step=7;publish(7)
		elif step==7 and ack>=7 and not is_instance_valid(ground_trophy):
			check(int(guest.carried_trophies.dogtag)==trophy_before+1,"host confirms guest real relocated trophy pickup")
			step=8;publish(8)
		elif step==8 and ack>=8:
			print("CACHE_LAN_RESULT host failures=",failures);finish_at=now+2000
		if now-last_send>=200:
			last_send=now;world._publish_mission_state(null);world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(world.mission_state.get("qa_cache_physical",-1))
	if now-last_status>8000:
		last_status=now
		print("CACHE_LAN client phase=",seen," ack=",step," flags=",cache.flags," p=",p.global_position," zone=",cache.zone," parcels=",cache.points)
	if seen<=step:return
	if seen==0:
		if p.global_position.distance_to(cache.zone)<150.:return
		nm.send_client_context_action("archive_record",cache_index*4)
		check(cache.flags==0 and cache.field_terminal_offer().is_empty(),"guest sees closed physical cache")
	elif seen==1:
		if p.global_position.distance_to(cache.zone)>5.:return
		press_e()
		check(not p.input_locked and not is_instance_valid(world._field_terminal),"E opens without generic panel")
	elif seen==2:
		if cache.flags!=1:return
		# Controlled test positions match the host; local interpolation is not being tested.
		p.global_position=cache.points[1]
		check(cache.parcels[0].visible and cache.parcels[1].visible and cache.map_guidance(p.global_position).pos==cache.points[1],"guest sees both and correct personal pin")
		press_e();nm.send_client_context_action("archive_record",cache_index*4+2)
	elif seen==3:
		if not cache.done or supplies().size()!=2:return
		world._update_minimap(1.);world._hud.set_tracked_side(cache_index)
		var guide:Dictionary=world._hud.tracked_side()
		check(guide.get("resource_available",false) and int(guide.get("resource_count",0))==2 and int(guide.get("resource_capacity",0))==2,"guest sees selectable completed reserve 2/2")
		check(cache.flags==7 and not cache.parcels[0].visible and not cache.parcels[1].visible and world._side_bonus()==cache.bonus_xp,"both parcels and reward synchronized")
		check(supplies().all(func(crate):return crate.is_network_puppet and crate.get_node("VisualRoot/Sprite2D").texture.resource_path.ends_with("field_supply_satchel.svg")),"two visible finite host-owned stock replicas")
	elif seen==4:
		if supplies().size()!=1 or p.medkits!=PlayerEntity.MAX_MEDKITS:return
		world._update_minimap(1.)
		var guide:Dictionary=world._hud.tracked_side()
		check(int(guide.get("resource_count",0))==1 and Vector2(guide.get("pos",Vector2.ZERO)).distance_to(cache.points[0])<3.,"guest selected route moves to last portion")
		check(world._side_bonus()==cache.bonus_xp and supplies()[0].global_position.distance_to(cache.points[0])<3.,"depleted package removed remotely while other remains")
	elif seen==5:
		ground_pos=Vector2(world.mission_state.qa_ground_pos)
		if p.global_position.distance_to(ground_pos)>18.:return
		var candidate:TrophyPickup
		for t in world._trophies:
			if is_instance_valid(t) and t.global_position.distance_to(ground_pos)<1. and t.trophy_type=="dogtag":candidate=t;break
		if not is_instance_valid(candidate):return
		if not candidate.map_discovered:return
		check(hash(world.plan.trophies)==int(world.mission_state.qa_ground_hash) and candidate.visual_replica,"same repaired plan and actual world trophy on guest")
	elif seen==6:
		if world.get_alive_players().any(func(actor):return actor.global_position.distance_to(ground_pos)<420.):return
		world._update_minimap(1.)
		check(world._hud.tactical_map.trophies.any(func(t):return Vector2(t.pos).distance_to(ground_pos)<1. and bool(t.get("discovered",false))),"guest chart remembers find after both leave")
		var hud:=world._hud
		hud.toggle_tactical_map()
		hud._layout_operation_chrome()
		var map:=hud.tactical_map
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_RIGHT;event.pressed=true
		event.position=ground_pos/map.map_size*map.size
		hud._on_map_gui_input(event)
		var route:Dictionary=hud.command_surface._tracked_optional()
		check(bool(route.get("finding",false)) and Vector2(route.get("pos",Vector2.INF)).distance_to(ground_pos)<1.,"client selects actual confirmed trophy route")
		hud.toggle_tactical_map()
	elif seen==7:
		if p.global_position.distance_to(ground_pos)>18.:return
		p.global_position=ground_pos;p.input_locked=false
		press_e()
	elif seen==8:
		if int(p.carried_trophies.dogtag)!=int(world.mission_state.qa_ground_before)+1:return
		if world._trophies.any(func(t):return is_instance_valid(t) and t.global_position.distance_to(ground_pos)<1.):return
		world._update_minimap(1.)
		check(not world._hud.tactical_map.trophies.any(func(t):return Vector2(t.pos).distance_to(ground_pos)<1.) and world._hud.tracked_find_id.is_empty(),"guest inventory, map disappearance and local route clear confirmed")
	step=seen;nm.send_client_ping(Vector2(-10000.,float(seen)))
	if seen==8:
		print("CACHE_LAN_RESULT client failures=",failures);finish_at=now+400
