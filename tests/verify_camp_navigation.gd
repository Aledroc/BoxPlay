extends Node
## Civilian rest-site navigation uses existing abstract progress states.
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func refresh(w:MissionWorld)->void:
	w._update_minimap(1.)
	w._hud.command_surface.queue_redraw()
	for i in 4:await get_tree().process_frame
func check_route(w:MissionWorld,idx:int,point:Vector2)->bool:
	await refresh(w)
	var tracked:Dictionary=w._hud.tracked_side()
	var actor:=w._get_local_player()
	var distance:=roundi(actor.global_position.distance_to(point))
	var layout:Dictionary=w._hud.command_surface._last_layout
	var ok:bool=w._hud.tracked_side_index==idx and Vector2(tracked.get("pos",Vector2.INF)).distance_to(point)<.01
	if DisplayServer.get_name()!="headless":
		ok=ok and int(layout.get("navigation_distance",-10))==distance and bool(layout.get("navigation_at_target",true))==(distance==0)
	print("CAMP_NAV target=",tracked.get("pos")," expected=",point," distance=",layout.get("navigation_distance")," expected_distance=",distance," ok=",ok)
	return ok
func capture(w:MissionWorld,p:PlayerEntity,filename:String)->void:
	if not OS.get_cmdline_user_args().has("--capture"):return
	w.camera.global_position=p.global_position;w.camera.reset_smoothing();w.camera.force_update_scroll()
	for i in 5:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-camp-route/"+filename+".png")
func nearest(camp:RefCounted,p:Vector2)->int:
	var best:=-1
	var dist:=INF
	for i in camp.points.size():
		if camp.remaining[i]<=0:continue
		var candidate:float=p.distance_to(camp.points[i])
		if candidate<dist:dist=candidate;best=i
	return best
func _run()->void:
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=13;w.difficulty_index=4;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var camp:RefCounted
	for job in w.side_jobs:
		if job.id=="side_infected_camp":camp=job;break
	if camp==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	var idx:int=w.side_jobs.find(camp)
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	p.global_position=camp.zone+Vector2(350.,0.);await refresh(w)
	# Select the actual camp pin through the gameplay map GUI.
	w._hud.toggle_tactical_map();await get_tree().process_frame
	var map:Control=w._hud.tactical_map
	var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_RIGHT;event.pressed=true
	event.position=camp.zone/map.map_size*map.size
	w._hud._on_map_gui_input(event);w._hud.toggle_tactical_map()
	var far:bool=await check_route(w,idx,camp.zone)
	p.global_position=camp.zone
	var first:=nearest(camp,p.global_position)
	var center:bool=await check_route(w,idx,camp.points[first])
	var a:bool=far and center and camp.rings().size()==3 and w._side_bonus()==0
	await capture(w,p,"first")
	# Fixture: existing abstract progress state, no physical interactions.
	var record:PackedByteArray=camp.pack()
	record[first]=0;camp.unpack(record)
	p.global_position=camp.points[first]
	var next:=nearest(camp,p.global_position)
	var moved:bool=await check_route(w,idx,camp.points[next])
	var rings:Array=camp.rings()
	var b:bool=moved and next!=first and rings.size()==2 and rings.all(func(r):return Vector2(r.x,r.y)!=Vector2(camp.points[first])) and not camp.done and w._side_bonus()==0
	await capture(w,p,"next")
	record.fill(0);camp.unpack(record);await refresh(w)
	var c:bool=camp.done and camp.progress()==1. and w._hud.tracked_side_index==-1 and w._hud.tracked_side().is_empty() and w._side_bonus()==camp.bonus_xp and camp.rings().is_empty()
	for obj in w.objectives:obj.done=true
	w._complete_station();c=c and w.phase=="extraction"
	print("CAMP_NAV_RESULT approach=",a," remaining=",b," completion=",c)
	get_tree().quit(0 if a and b and c else 1)
