extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("SIDE_CACHE ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		var data:=MissionGenerator.generate(seed,2)
		for entry in data.side_objectives:
			if entry.id=="side_cache":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"actual procedural optional goal")
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2;world.field_terminals_enabled=false
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var job:RefCounted
	var index:=-1
	for i in world.side_jobs.size():
		if world.side_jobs[i].id=="side_cache":job=world.side_jobs[i];index=i;break
	check(job!=null and world._hud.optional_rows.has(index),"optional HUD row created")
	var primary_total:int=world._hud._total
	check(primary_total==world.objectives.size(),"primary objective count unchanged")
	check(job.chest.texture.resource_path.ends_with("side_cache_closed.svg") and not job.parcels[0].visible and not job.parcels[1].visible,"closed chest and hidden parcels")
	await get_tree().create_timer(.25).timeout
	await get_tree().physics_frame
	await get_tree().physics_frame
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var nav_ok:=true
	for point in [job.zone]+job.points:
		var nearest:=NavigationServer2D.map_get_closest_point(nav,point)
		var dist:=nearest.distance_to(point)
		print("SIDE_CACHE_NAV ",point," nearest=",dist)
		var route:=NavigationServer2D.map_get_path(nav, world.landing_pos, point, true)
		nav_ok=nav_ok and dist<20.0 and route.size()>1 and route[-1].distance_to(point)<20.0
	check(nav_ok,"actual objective points accessible on navmesh")
	var player:=world._get_local_player()
	player.global_position=job.zone;world._tick_side_objectives(2.0)
	check(absf(job.elapsed-2.)<.01 and job.chest.texture.resource_path.ends_with("side_cache_half.svg"),"half-open artistic state")
	player.global_position=job.zone+Vector2(200,150);world._tick_side_objectives(5.0)
	check(absf(job.elapsed-2.)<.01 and not job.done,"progress retained away from chest")
	player.global_position=job.zone;world._tick_side_objectives(2.0)
	check(bool(job.flags&1) and job.parcels[0].visible and job.parcels[1].visible,"opened chest reveals both parcels")
	check(job.rings().size()==2 and job.pin()==job.points[0],"actual optional marker moves to remaining parcel")
	player.global_position=job.points[1];world._tick_side_objectives(.1)
	check(job.count()==1 and not job.parcels[1].visible and job.parcels[0].visible,"second parcel first")
	world._tick_side_objectives(10.0)
	check(job.count()==1 and world._side_bonus()==0,"no duplicated pickup or incomplete award")
	player.global_position=job.points[0];world._tick_side_objectives(.1);world._apply_side_rows()
	check(job.done and job.count()==2 and job.rings().is_empty(),"complete and clear objective indicators")
	check(world._hud.optional_rows[index].done and world._hud._total==primary_total,"optional status independent of primary HUD")
	check(world._side_bonus()==120 and world._completed_side_ids()==["side_cache"],"confirmed bonus once")
	world._evacuated_slots.clear()
	var no_evac:=world.build_mission_summary(true,false)
	check(int(no_evac.xp_breakdown.side_bonus)==0,"no bonus for a player not evacuated")
	world._evacuated_slots.append(player.player_index)
	var fail:=world.build_mission_summary(false,false)
	check(int(fail.xp_breakdown.side_bonus)==0,"no bonus on failed operation")
	var success=world.build_mission_summary(true,false)
	check(int(success.xp_breakdown.side_bonus)==120 and int(success.side_bonus_total)==120,"120 XP only with successful evacuation")
	check(world.phase=="station" and not world._finished,"optional job doesn't finish primary mission")
	for i in range(4):
		var path:String=["side_cache_closed","side_cache_half","side_cache_open","side_cache_parcel"][i]
		var texture:=load("res://assets/missions/"+path+".svg") as Texture2D
		var img:=texture.get_image()
		check(img.get_used_rect().position.x>0 and img.get_used_rect().position.y>0 and img.get_used_rect().end.x<img.get_width() and img.get_used_rect().end.y<img.get_height(),"native alpha margins "+path)
		img.save_png("../side01/"+path+"-native.png")
	print("SIDE_CACHE_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
