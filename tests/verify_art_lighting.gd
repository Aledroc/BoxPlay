extends Node2D
var errors:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok: errors.append(msg)
func _ready()->void:
	var p=load("res://entities/player.tscn").instantiate()
	add_child(p)
	p.position=Vector2(70,80)
	p.set_physics_process(false)
	await get_tree().process_frame
	p.stratagem_input_active=true
	p.visual_root._sync_visuals(.2)
	var rig=p.visual_root._body_rig
	check(rig._radio_pose>.9 and rig._crouch>.9,"CTRL must animate radio/crouch")
	var ctrl:=StratagemController.new()
	add_child(ctrl)
	ctrl.configure([])
	ctrl.armed_stratagem_id="resupply"
	check(ctrl.throw_beacon(Vector2(190,100),p,self),"Actual resupply beacon throw must succeed")
	if not ctrl.active_beacons.is_empty():
		var visual=ctrl.active_beacons[0].visual
		check(visual.icon!=null and visual.origin==p.position and visual.destination==Vector2(190,100),"Beacon should render icon and traverse throw path")
		check(p.stratagem_throw_timer>0.0,"Throw must animate character")
		ctrl.tick(.1,self)
		check(visual.remaining<visual.countdown,"Beacon countdown should progress")
	var atm:=AtmosphereLayer.new()
	add_child(atm)
	atm.configure([{"pos":Vector2(250,300),"radius":120.0}],"jungle",500,500,11,false)
	atm.add_to_group("mission_atmosphere")
	atm.set_day_night(300.0)
	var lamp=p.get_node("ChestFlashlight") as ChestFlashlight
	lamp._process(.2)
	check(atm.darkness==1 and lamp.lamp.enabled and absf(lamp.lamp.energy)>.2,"Night should enable real chest lamp")
	check(not atm._firefly_lights.is_empty(),"Nighttime fireflies must use local lights")
	atm.set_day_night(600.0)
	lamp._process(.2)
	check(not lamp.lamp.enabled,"Chest flashlight should switch off at daytime")
	var fire:=EnvironmentFire.new()
	fire.campfire=true
	add_child(fire)
	check(fire.firelight!=null and fire._frames.size()==5 and fire._sound!=null,"Campfire should have frames, real light and licensed audio")
	for id in WeaponData.get_all_ids():
		var path="res://assets/weapons/held_hd/%s.png"%id
		check(ResourceLoader.exists(path),"Independent high-res weapon art missing: "+id)
	for e in errors: push_error(e)
	if errors.is_empty(): print("PASS: CTRL crouch/radio, thrown beacon, countdown, chest light, fireflies, campfire audio and all independent held weapon art")
	get_tree().quit(0 if errors.is_empty() else 1)
