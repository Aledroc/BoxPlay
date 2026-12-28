extends Node
## Three scenarios for original optional district discovery on a real map.
func _ready()->void:_run.call_deferred()
func rec(w:MissionWorld,i:int)->Dictionary:
	for item in w._hud.tactical_map.objective_data:
		if int(item.get("side_index",-1))==i:return item
	return {}
func refresh(w:MissionWorld)->void:
	w._update_minimap(1.)
func shot(w:MissionWorld,name:String)->void:
	if not OS.get_cmdline_user_args().has("--capture"):return
	for i in 6:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-intel/"+name+".png")
func _run()->void:
	var seed_value:=-1
	var level:=4
	for seed in [22,23,19,777,42,1,2,3]:
		var data:=MissionGenerator.generate_summary(seed,level)
		if "side_waypost" in data.side_types and data.side_objective_count>=4:seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=level;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var p:=w._get_local_player();p.set_physics_process(false)
	var hud:=w._hud
	hud.set_insertion_hud_alpha(1.);hud.command_surface.set_reveal(1.)
	w._tick_side_objectives(.5)
	refresh(w)
	var post_index:=-1
	var unknown:Array[int]=[]
	var known:=0
	var honest:=true
	for i in w.side_jobs.size():
		var job=w.side_jobs[i]
		var item:=rec(w,i)
		if job.id=="side_waypost":post_index=i
		if bool(item.get("optional_area",false)):
			unknown.append(i)
			honest=honest and int(item.reward)==-1 and str(item.title)!=job.title and Vector2(item.pos).distance_to(job.pin())>1. and Vector2(item.pos).distance_to(job.zone)<float(item.area_radius)
			honest=honest and hud.optional_rows[i].title.text.contains("РАЙОН") and not str(hud.optional_rows[i].desc).contains(" XP")
		else:known+=1
	if post_index<0 or unknown.size()<2:
		print("OPTIONAL_INTEL fixture seed=",seed_value," known=",known," unknown=",unknown)
		get_tree().quit(1);return
	hud.toggle_tactical_map()
	for i in 4:await get_tree().process_frame
	var map:Control=hud.tactical_map
	var pick:int=unknown[0]
	var farthest:=-1.
	var post=w.side_jobs[post_index]
	for i in unknown:
		var d:=Vector2(w.side_jobs[i].zone).distance_squared_to(post.zone)
		if d>farthest:farthest=d;pick=i
	var initial:=rec(w,pick)
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_RIGHT;click.pressed=true
	click.position=Vector2(initial.pos)/map.map_size*map.size
	hud._on_map_gui_input(click)
	var selected:bool=hud.tracked_side_index==pick and hud.tracked_side().get("optional_area",false)
	var chart:bool=map.relief!=null and map.relief.get_size()==Vector2(144,144) and map.map_rivers.size()==w.plan.rivers.size() and map.water_bodies.size()==w.plan.water_bodies.size() and map.map_trails.size()==w.plan.trails.size() and hud._map_overview.render_target_update_mode==SubViewport.UPDATE_DISABLED
	var chart_bytes:PackedByteArray=map.relief.get_image().get_data() if chart else PackedByteArray()
	var a:bool=known>=1 and w._side_intel_is_known(post_index) and honest and selected and chart
	print("FIELD_CHART valid=",chart," rivers=",map.map_rivers.size()," ponds=",map.water_bodies.size()," routes=",map.map_trails.size())
	print("INTEL initial known=",known," unknown=",unknown.size()," honest=",honest," track=",selected)
	await shot(w,"unknown")
	hud.toggle_tactical_map()
	# Visit the approximate centre; the district is truly discovered, then
	# leaving again must not hide it or lose the selected route.
	var origin:=p.global_position
	var target=w.side_jobs[pick]
	p.global_position=Vector2(initial.pos)
	refresh(w)
	var revealed:=rec(w,pick)
	var exact:bool=w._side_intel_is_known(pick) and not revealed.get("optional_area",false) and int(revealed.reward)==target.bonus_xp and str(revealed.title)==target.title and Vector2(revealed.pos).distance_to(target.pin())<.1
	p.global_position=origin;refresh(w)
	var stable:bool=chart and map.relief.get_image().get_data()==chart_bytes and hud._map_overview.render_target_update_mode==SubViewport.UPDATE_DISABLED
	var b:bool=exact and w._side_intel_is_known(pick) and hud.tracked_side_index==pick and not hud.tracked_side().get("optional_area",false) and stable
	print("FIELD_CHART static relief=",stable)
	print("INTEL approach disclosed=",exact," persisted=",b)
	# Enter the real optional waypost paper mini-game and record the map.
	# Capture undiscovered count after reaching the post but before solving,
	# so proximity alone cannot be mistaken for the survey benefit.
	p.global_position=post.map_pos;refresh(w)
	var before:Array[int]=[]
	for i in w.side_jobs.size():
		if not w._side_intel_is_known(i):before.append(i)
	if before.is_empty() or not w._open_field_terminal(p):
		print("INTEL no remaining district for post")
		get_tree().quit(1);return
	var panel:Control=w._field_terminal
	for v in panel.puzzle.target:panel.cursor=int(v);panel.command("confirm")
	p.global_position=post.radio_pos;refresh(w)
	before.clear()
	for i in w.side_jobs.size():
		if not w._side_intel_is_known(i):before.append(i)
	var waiting:bool=post.stage==1 and not post.done
	post.tick(4.0)
	var running:bool=not post.done and is_equal_approx(post.elapsed,4.)
	post.tick(6.1);refresh(w)
	var newly:=0
	var correct:=true
	for i in before:
		if w._side_intel_is_known(i):
			newly+=1
			var item:=rec(w,i)
			correct=correct and item.title==w.side_jobs[i].title and not item.get("optional_area",false) and int(item.reward)==w.side_jobs[i].bonus_xp
	var c:bool=waiting and running and post.done and newly>0 and correct and w._side_bonus()==post.bonus_xp
	print("INTEL survey before=",before.size()," newly=",newly," post=",post.done," reward=",w._side_bonus())
	hud.toggle_tactical_map()
	await shot(w,"surveyed")
	print("OPTIONAL_INTEL_RESULT seed=",seed_value," initial=",a," discover=",b," survey=",c)
	get_tree().quit(0 if a and b and c else 1)
