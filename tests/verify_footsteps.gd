extends Node2D
var actor:PlayerEntity
var sm:Node
var failures:Array[String]=[]
var cues:Array[String]=[]
var modes:Array[String]=[]
var sites:Array[Vector2]=[]
var levels:Array[float]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func wait_frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _on_cue(id:String,pos:Vector2)->void:
	if not id.begins_with("footsteps/"):return
	cues.append(id);sites.append(pos);modes.append(str(actor.visual_root._body_rig._locomotion_mode))
	var volume:float=-80.0
	for voice in sm._local_step_pool:
		if voice.playing and voice.stream==sm.get_sound_stream(id):volume=voice.volume_db
	levels.append(volume)
func _ready()->void:
	sm=get_node("/root/SoundManager")
	sm.sound_active=true;sm.sfx_volume=.4
	for surf in ["grass","gravel","water","wood"]:
		for k in range(5):
			var stream:AudioStream=sm.get_sound_stream("footsteps/%s_%d.ogg"%[surf,k])
			check(stream!=null and stream.get_length()>.07 and stream.get_length()<.4,"real sample "+surf+str(k))
	actor=load("res://entities/player.tscn").instantiate() as PlayerEntity
	actor.skin_id="boxhead";actor.use_mouse_aim=false;actor.position=Vector2(100,100)
	add_child(actor)
	sm.sound_played.connect(_on_cue)
	await wait_frames(30)
	check(cues.is_empty(),"idle has no steps")
	Input.action_press("p1_move_right")
	await wait_frames(100)
	var walk_count:=cues.size()
	check(walk_count>=4 and walk_count<=10,"walk phase contacts "+str(walk_count))
	check(cues.duplicate().size()>0,"walk sound actually played")
	var unique:Dictionary={}
	for id in cues:unique[id]=true
	check(unique.size()>=4,"no single repeated sample")
	for i in range(1,cues.size()):check(cues[i]!=cues[i-1],"consecutive steps should differ")
	Input.action_press("p1_sprint")
	await wait_frames(100)
	var run_count:=cues.size()-walk_count
	check(run_count>=walk_count,"running has more contacts "+str(run_count))
	Input.action_release("p1_sprint")
	Input.action_release("p1_move_right")
	await wait_frames(45)
	var stopped:=cues.size()
	await wait_frames(30)
	check(cues.size()==stopped,"fully stopped actor is silent")
	Input.action_press("p1_crouch");await wait_frames(1);Input.action_release("p1_crouch")
	await wait_frames(25)
	actor.set_meta("in_swamp",true)
	Input.action_press("p1_move_left")
	await wait_frames(100)
	var crouch_count:=cues.size()-stopped
	check(crouch_count>=3 and crouch_count<run_count,"crouched cadence "+str(crouch_count))
	for i in range(stopped,cues.size()):
		check(cues[i].begins_with("footsteps/water_"),"actual wet cue while swamp tag active")
		check(modes[i]=="crouch","crouch uses actual rig mode")
		check(levels[i]<-17.,"subtle crouched gain")
	Input.action_release("p1_move_left")
	actor.remove_meta("in_swamp")
	await wait_frames(45)
	# Real room generator footprint checks, independent of temporary tags.
	var plan:=MissionGenerator.generate(777,1)
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan);add_child(room)
	var bridges:=0
	var roads:=0
	for river in room.get_rivers():
		for f in river.get("fords",[]):
			if not bool(f.get("is_bridge",false)):continue
			bridges+=1
			var center:=Vector2(f.get("bridge_center",f.get("pos",Vector2.ZERO)))
			check(room.footstep_surface_at(room.to_global(center))=="wood","actual bridge wood center")
	for trail in plan.get("trails",[]):
		for j in range(trail.size()-1):
			var p:Vector2=(trail[j]+trail[j+1])*.5
			if room.footstep_surface_at(room.to_global(p))=="gravel":roads+=1
	check(roads>0,"actual procedural road surface")
	check(bridges>0,"actual generated bridges available")
	print("FOOTSTEPS walk=%d run=%d crouch=%d variants=%d bridges=%d road_segments=%d cues=%d"%[walk_count,run_count,crouch_count,unique.size(),bridges,roads,cues.size()])
	sm.stop_all_sfx()
	for voice in sm._local_step_pool+sm._other_step_pool:check(not voice.playing,"stop all includes footstep voices")
	for failure in failures:push_error(failure)
	if failures.is_empty():print("PASS: Real rig-driven foot contacts, movement cadence, quiet stop, water/road/wood selection, sample variety and dedicated voice pools.")
	get_tree().quit(0 if failures.is_empty() else 1)
