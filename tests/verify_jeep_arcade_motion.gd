extends Node2D
## A non-combat driving course. Real vehicle/art and engine physics; no enemies.
const CAR=preload("res://entities/vehicles/jeep_m151.gd")
const FEEL=preload("res://entities/vehicles/arcade_jeep_feel.gd")
var car:JeepM151
var driver:PlayerEntity
var passenger:PlayerEntity
var errors:=PackedStringArray()
var frames:=0
var out:FileAccess
var views:FileAccess
class MotionSky extends Node:
	var darkness:=1.
var test_night:=false
var high:=0.
var low:=0.
var lean:=0.
var spring:=0.
var steer_lag:=0.
var parked:=Vector2.INF
var start:=Vector2.ZERO
var d0:=0.
var dmax:=0.
var go:=false
func check(c:bool,s:String)->void:
	if not c and not errors.has(s):errors.append(s)
func elevation_at(pos:Vector2)->float:return clampf((pos.x-5000.)/130.,-1.,1.)
func footstep_surface_at(pos:Vector2)->String:return "gravel" if pos.x<390. else "grass"
func get_biome_at(_pos:Vector2)->String:return "village"
func _ready()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):out=FileAccess.open(a.trim_prefix("--out="),FileAccess.WRITE)
		if a.begins_with("--views="):views=FileAccess.open(a.trim_prefix("--views="),FileAccess.WRITE)
		if a=="--night":test_night=true
	if test_night:
		var sky:=MotionSky.new();add_child(sky);sky.add_to_group("mission_atmosphere")
	car=CAR.new();car.position=Vector2(70,170);add_child(car);car.rotation=0.;car._view.rotation=-car.rotation;car.set_physics_process(false)
	driver=preload("res://entities/player.tscn").instantiate();driver.player_index=1;driver.skin_id="gordon";add_child(driver);driver.position=car.position+Vector2(10,0)
	passenger=preload("res://entities/player.tscn").instantiate();passenger.player_index=2;passenger.skin_id="boykisser";add_child(passenger);passenger.position=car.position+Vector2(15,0)
	check(car.enter(driver) and car.enter(passenger) and not driver.visible,"driver and passenger seated")
	start=car.position
	if test_night:check(car.toggle_headlights(driver),"driver turns on two headlights")
	for i in 64:
		car.rotation=i*TAU/64.;car._view.rotation=-car.rotation
		car._art.drive(Vector2.from_angle(i*TAU/64.),0.);car._sync_riders()
		check(car._art.turn_cell==i,"authored turning cell")
		if views:
			car._update_headlamp(.25)
			if i==0 or i==32:check(not car._headlamp.lens_visible(0) and not car._headlamp.lens_visible(1),"edge-on profile has no visible nose lenses")
			await get_tree().physics_frame
			views.store_line(JSON.stringify(frame(0.,Vector2.ZERO)))
	if views and test_night:
		# Same actual atlas poses with the manually switched lamps OFF,
		# so the profile/front perspective comparison is not guessed.
		car.toggle_headlights(driver)
		for i in [0,8,16,32]:
			car.rotation=float(i)*TAU/64.;car._view.rotation=-car.rotation
			car._art.drive(Vector2.from_angle(car.rotation),0.);car._sync_riders();car._update_headlamp(.6)
			await get_tree().physics_frame
			var off:=frame(0.,Vector2.ZERO);off["view_off"]=true
			views.store_line(JSON.stringify(off))
		car.toggle_headlights(driver)
	if views:views.close()
	car.rotation=0.;car._view.rotation=0.;car._art.drive(Vector2.RIGHT,0.);car._sync_riders()
	# Same steady speed on two surfaces: construction isolates texture response,
	# not different speeds or elapsed time. Steering at standstill cannot spin.
	var calm:=FEEL.new();var rough:=FEEL.new();calm.set_surface("gravel");rough.set_surface("grass")
	var a:=0.;var b:=0.
	for i in 150:
		for dyn in [calm,rough]:
			dyn.speed=180.;dyn.sample_ground(Vector2(i*3.,170.),0.,car._art.AXLES,1.,null,1./60.)
		a=maxf(a,absf(calm.lift));b=maxf(b,absf(rough.lift))
	check(b>a*1.6,"rough ground must jostle more than the road")
	var front := rough.contacts.z
	rough.sample_ground(Vector2(149*3.+65.,170.),0.,car._art.AXLES,1.,null,1./60.)
	check(is_equal_approx(front,rough.contacts.x),"rear tire follows front track")
	check(not is_equal_approx(rough.contacts.x,rough.contacts.y),"independent wheel heights")
	var slope:=FEEL.new()
	slope.rough=0.
	slope.sample_ground(Vector2(5000,0),0.,car._art.AXLES,1.,self,1./60.)
	for i in 120:slope.settle(1./60.)
	check(slope.contacts.z<slope.contacts.x and slope.pitch<-.4,"parked uphill nose stays raised")
	check(absf(slope.roll)<.001,"straight ramp has no sideways tilt")
	var parked_feel:=FEEL.new()
	for i in 60:
		var v:=parked_feel.drive(Vector2.RIGHT,1./60.,320.,235.,2.6,0.,Vector2.ZERO)
		check(v.length()<.001 and absf(parked_feel.yaw_rate)<.001,"no pivot or slide while parked")

	# Direct comparison on the same road, same initial speed, same 60 Hz clock.
	var coast:=FEEL.new();coast.set_surface("gravel");coast.speed=320.
	var z:=Vector2.RIGHT*320.;var dist:=0.;var steps:=0
	while steps<300 and coast.speed>0.:
		z=coast.drive(Vector2.ZERO,1./60.,320.,235.,2.6,0.,z);dist+=z.length()/60.;steps+=1
	var old_speed:=320.;var old_dist:=0.;var old_steps:=0
	while old_speed>0. and old_steps<300:
		old_speed=move_toward(old_speed,0.,88./60.);old_dist+=old_speed/60.;old_steps+=1
	check(steps>24 and steps<120 and dist<old_dist*.6,"coast is neither instant-stop nor sliding")
	print("JEEP_COAST old_s=%.3f old_px=%.2f new_s=%.3f new_px=%.2f grass_road_bump=%.2f"%[old_steps/60.,old_dist,steps/60.,dist,b/a])
	go=true

func controls(t:float)->Vector2:
	if t<.25:return Vector2.ZERO
	if t<1.53:return Vector2.UP
	if t<2.52:return Vector2(.64,-1).normalized()
	if t<3.12:return Vector2(-.49,-1).normalized()
	if t<3.55:return Vector2.ZERO
	if t<4.64:return Vector2.DOWN
	if t<5.25:return Vector2(.65,1).normalized()
	return Vector2.ZERO
func _physics_process(dt:float)->void:
	if not go:return
	frames+=1;var t:=frames/60.
	var input:=controls(t)
	car._drive(input,dt);car._sync_riders()
	if test_night:
		if frames==187:check(car.toggle_headlights(driver),"turn both lamps off")
		if frames==218:check(not car._headlamp.lamps[0].enabled and not car._headlamp.lamps[1].enabled,"both lamps dark")
		if frames==238:check(car.toggle_headlights(driver),"turn both lamps on")
		var beams=car._headlamp.lamps
		check(beams[0].position.distance_to(beams[1].position)>9.,"distinct nose lamp anchors")
		var expected_f:=Vector2.from_angle(car.rotation)*Vector2(1.,.5)
		var expected_u:=Vector2(-sin(car.rotation),cos(car.rotation))*Vector2(1.,.5)
		check(beams[0].transform.x.distance_to(expected_f)<.001 and beams[0].transform.y.distance_to(expected_u)<.001,"isometric projected ROAD basis")
		for i in 2:
			var nose:=Vector2(53.,-16. if i==0 else 16.).rotated(float(car._art.turn_cell)*TAU/float(car._art.TURN_VIEWS))*Vector2(1.,.5)
			var ground:=nose+expected_f*24.+Vector2(car._art._front.position.x,0.)
			check(beams[i].position.distance_to(ground)<.01 and beams[i].position.distance_to(car._headlamp._corners[i])>7.,"road pools below real bulb points")
	high=maxf(high,car._current_speed);low=minf(low,car._current_speed)
	lean=maxf(lean,absf(car._drive_feel.roll));spring=maxf(spring,absf(car._drive_feel.lift))
	if t>1.55 and t<1.64:steer_lag=maxf(steer_lag,absf(car._drive_feel.yaw_rate))
	if frames==187:d0=car._current_speed
	if frames==210:check(car._current_speed>0. and car._current_speed<d0-50.,"released throttle slows the vehicle, does not coast at speed")
	if t>6.70 and parked==Vector2.INF:parked=car.position
	if parked!=Vector2.INF:dmax=maxf(dmax,parked.distance_to(car.position))
	if out:out.store_line(JSON.stringify(frame(t,input)))
	if t<7.2:return
	go=false
	check(car.position.distance_to(start)>250. and high>220. and low< -30.,"forward, brake, reverse")
	check(lean>.18 and spring>.15,"visible body weight transfer and road response")
	check(absf(car._current_speed)<.001 and car.velocity.length()<.001 and dmax<.01,"parked body and wheels do not glide")
	check(car.leave(driver)==driver and driver.visible and not driver.input_locked and car.driver==passenger,"exit and driver handover")
	check(car.leave(passenger)==passenger and passenger.visible and not passenger.input_locked and car.driver==null,"return both players to on-foot controls")
	if out:out.close()
	print("JEEP_ARCADE course_ticks=%d max=%.1f reverse=%.1f roll_peak=%.3f suspension_px=%.3f parked_drift_px=%.4f errors=%s"%[frames,high,low,lean,spring,dmax,str(errors)])
	get_tree().quit(0 if errors.is_empty() else 1)
func vec(pos:Vector2)->Array:return [pos.x,pos.y]
func affine(tf:Transform2D,ground:Vector2)->Array:return [tf.x.x,tf.x.y,tf.y.x,tf.y.y,tf.origin.x-ground.x,tf.origin.y-ground.y]
func frame(t:float,input:Vector2)->Dictionary:
	var art=car._art;var ground:=car.global_position;var items:=[]
	for node in art.get_children():
		if node is Sprite2D:
			var s:=node as Sprite2D;var r:=s.region_rect
			items.append({"t":"sprite","tex":s.texture.resource_path,"crop":[r.position.x,r.position.y,r.size.x,r.size.y],"x":affine(s.global_transform,ground),"off":vec(s.get_rect().position)})
		elif node==art.cabin:
			var occupants:=[]
			for actor in car.riders:
				var skin:Dictionary={}
				if is_instance_valid(actor) and is_instance_valid(actor.visual_root):
					var rig=actor.visual_root._body_rig
					if is_instance_valid(rig) and rig.is_configured():
						for part in ["head","torso","thigh_left","thigh_right","shin_left","shin_right","upper_arm_left","upper_arm_right","forearm_left","forearm_right","hand_left","hand_right"]:
							var tex:=car._rider_texture(rig,part) as AtlasTexture
							if is_instance_valid(tex):
								var r:=tex.region;skin[part]=[tex.atlas.resource_path,r.position.x,r.position.y,r.size.x,r.size.y]
				occupants.append(skin)
			var seat_i:int=art.turn_cell*4
			var origins:=[]
			for k in range(seat_i,seat_i+4):origins.append(vec(art.SEAT_LAYOUT.ORIGINS[k]))
			var order:=[]
			for l in art._layers:order.append(int(l.y))
			items.append({"t":"cab","x":affine(art.cabin.global_transform,ground),"skins":occupants,"origins":origins,"sz":vec(art.SEAT_LAYOUT.SIZE),"order":order})
	var traces:=[]
	for mark in car._trace.marks:traces.append({"p":vec(mark.p),"a":mark.a,"s":mark.s,"age":mark.age,"life":mark.life})
	var dust:=[]
	for puff in car._trace.puffs:dust.append({"p":vec(puff.p),"v":vec(puff.v),"s":puff.s,"age":puff.age,"life":puff.life,"r":puff.r})
	var lamp:=car._headlamp
	var glow:=[]
	for c in lamp._corners:glow.append(vec(c*.98))
	var beams:=[]
	for source in lamp.lamps:beams.append({"enabled":source.enabled,"energy":source.energy,"pos":vec(source.position*.98),"angle":source.rotation,"scale":source.texture_scale*.98,"basis":[source.transform.x.x,source.transform.x.y,source.transform.y.x,source.transform.y.y]})
	var rays:=[]
	for i in 2:
		rays.append({"source":vec(lamp._corners[i]*.98),"target":vec(lamp._ray_targets[i]*.98),"width":lamp._scatter_width*.98,"alpha":minf(lamp.lamps[i].energy*.28,.24),"lens_visible":lamp.lens_visible(i)})
	var head:Dictionary={"on":car.headlights_on,"enabled":lamp.lamp.enabled,"energy":lamp.lamp.energy,"pos":vec(lamp.lamp.position*.98),"angle":lamp.lamp.rotation,"lenses":glow,"beams":beams,"rays":rays}
	return {"darkness":1. if test_night else 0.,"traces":traces,"dust":dust,"headlamp":head,"effect_surface":car._effect_surface,"t":t,"pos":vec(ground),"rot":car.rotation,"speed":car._current_speed,"steer":car._steering,"input":vec(input),"body":[art.body_pose.x,art.body_pose.y,art.body_pose.z,art.body_pose.w],"heading":art.heading,"turn":art.turn_cell,"wheel":art.wheel_cell,"surface":car._surface_name,"items":items}
