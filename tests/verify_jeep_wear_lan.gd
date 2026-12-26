extends Node
## Cosmetic wear two-peer course, using only directly supplied visual samples; the guest drives, both see the same drive, wheels,
## and seat release. No encounters, impacts or equipment inputs are exercised.
const PORT:=18372
var nm:Node
var world:MissionWorld
var car:JeepM151
var host:=true
var began:=0
var step:=0
var ack:=0
var started:=0
var park_time:=0
var exited:=Vector2.ZERO
var start_pos:=Vector2.ZERO
var start_yaw:=0.
var max_motion:=0.
var peak_lean:=0.
var min_speed:=0.
var last_wheel:=-1
var wheel_changes:=0
var errors:=PackedStringArray()
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 began=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,label:String)->void:
 if not ok and not errors.has(label):errors.append(label)
func code(i:int)->void:nm.send_client_ping(Vector2(-10000.,float(i)))
func _physics_process(dt:float)->void:
 if host and is_instance_valid(car) and is_instance_valid(car.driver):
  car._drive(car.driver.remote_move_vec,dt);car._sync_riders()
 if is_instance_valid(car) and is_instance_valid(car.driver):
  max_motion=maxf(max_motion,car.position.distance_to(start_pos))
  peak_lean=maxf(peak_lean,absf(car._art.body_pose.z))
  min_speed=minf(min_speed,car.velocity.dot(Vector2.from_angle(car.rotation)))
  if last_wheel>=0 and last_wheel!=car._art.wheel_cell:wheel_changes+=1
  last_wheel=car._art.wheel_cell
func _process(_dt:float)->void:
 if not host and step==6:return
 var now:=Time.get_ticks_msec()
 if now-began>90000:check(false,"timeout step=%s ack=%s"%[step,ack]);finish();return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.start_operation(777,1,{1:[],2:[]})
 if not is_instance_valid(world):
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  world.set_process(false);world._end_intro();world.phase="station"
  if host:
   for actor in world.entities.get_children():
    if actor is CreatureBase and not actor is PlayerEntity:actor.set_physics_process(false);actor.set_process(false)
   var rider:=world._get_player_by_index(2)
   rider.global_position=world.landing_pos
   car=JeepM151.new();world.entities.add_child(car)
   car.global_position=rider.global_position
   car.set_physics_process(false);car.collision_mask=0;car.collision_layer=0
   start_pos=car.position;start_yaw=car.rotation
  else:step=1;code(1)
 if host:
  var rider:=world._get_player_by_index(2)
  if not is_instance_valid(rider):return
  if step==1 and ack>=1:
   check(car.enter(rider),"driver seat claimed");step=2
  elif step==2 and ack>=2:
   check(car.driver==rider and not rider.visible and rider.input_locked,"guest drives host vehicle");step=3
  elif step==3 and ack>=3 and car.velocity.length()<.05:
   if not park_time:park_time=now
   if now-park_time>550:
    check(car.headlights_on,"remote driver toggled headlights on")
    check(max_motion>100. and peak_lean>.09 and absf(angle_difference(start_yaw,car.rotation))>.15 and min_speed< -8.,"guest throttle, steer, brake and reverse reach host")
    car._wear.cosmetic_contact(Vector2(51.,-17.),true)
    car._wear.cosmetic_contact(Vector2(51.,17.),true)
    car._wear.cosmetic_contact(Vector2(51.,17.),true)
    check(car._wear.dirt>.08 and car._wear.lens==[1,2],"actual travel plus independent visual samples")
    world.mission_state["qa_wear"]=Array(car._wear.snapshot())
    world.mission_state["qa_park"]=[car.position,car.rotation,car._art.wheel_cell,car._art.body_pose,car._art.signed_odometer]
    step=4
  elif step==4 and ack>=4 and not car.headlights_on:
   check(car.leave(rider,true)==rider and not rider.input_locked and rider.visible,"guest leaves seat")
   exited=rider.position;world.mission_state["qa_car_left"]=true;step=5
  elif step==5 and ack>=5 and rider.position.distance_to(exited)>6.:
   check(rider.remote_move_vec.x>.5 or rider.velocity.x>.5,"ordinary walking after driving")
   world.mission_state["qa_walk"]=true;step=6
  elif step==6 and ack>=6:finish()
 else:
  var local:=world._get_local_player()
  if not is_instance_valid(local):return
  if not is_instance_valid(car):
   for sample in world._replica_jeeps.values():
    if is_instance_valid(sample):car=sample;start_pos=car.position;start_yaw=car.rotation;break
  if step==1 and is_instance_valid(car) and car.driver==local:
   check(local.input_locked and not local.visible,"guest sees occupied seat")
   step=2;started=now;code(2);nm.send_client_weapon_action("jeep_lights")
  if step==2:
   var sec:=(now-started)*.001
   if sec<1.6:Input.action_press("p1_move_up")
   else:Input.action_release("p1_move_up")
   if sec>.55 and sec<1.48:Input.action_press("p1_move_right")
   else:Input.action_release("p1_move_right")
   if sec>1.75 and sec<2.8:Input.action_press("p1_move_down")
   else:Input.action_release("p1_move_down")
   if sec>2.9:step=3;code(3)
  elif step==3 and world.mission_state.has("qa_park") and car.velocity.length()<.05:
   if not park_time:park_time=now
   if now-park_time>450:
    var s:Array=world.mission_state["qa_park"]
    var offset:=car.position.distance_to(s[0]);var yaw:=absf(angle_difference(car.rotation,float(s[1])))
    print("JEEP_LAN_PARK error_px=",offset," yaw_error=",yaw," host_wheel=",s[2]," client_wheel=",car._art.wheel_cell," odo_error=",absf(car._remote_odo-float(s[4])))
    check(car._has_motion_sample and max_motion>100. and peak_lean>.09 and min_speed< -8. and wheel_changes>6,"real replicated wheel, lean and reverse samples")
    check(offset<2. and yaw<.025 and car._art.wheel_cell==s[2] and absf(car._remote_odo-float(s[4]))<.1,"stationary chassis/tires converge")
    check(car.headlights_on and car._headlamp.lamps[0].enabled and not car._headlamp.lamps[1].enabled,"guest sees independent stained and dark visual lamp")
    var expected:Array=world.mission_state.get("qa_wear",[])
    check(expected.size()==12 and absf(car._wear.dirt-float(expected[0]))<.001 and car._wear.lens==[1,2] and car._wear.front_stains[0]>.2,"replica has exact dirt and two different lens states")
    check(car.health==car.max_health,"direct cosmetic samples cause no gameplay damage")
    nm.send_client_weapon_action("jeep_lights");step=7
  elif step==7 and not car.headlights_on and not car._headlamp.lamps[0].enabled and not car._headlamp.lamps[1].enabled:
   code(4);step=4
  elif step==4 and not is_instance_valid(car.driver) and world.mission_state.has("qa_car_left"):
   check(not local.input_locked and local.visible,"guest resumes on-foot pose")
   Input.action_press("p1_move_right");code(5);step=5
  elif step==5 and world.mission_state.has("qa_walk"):
   Input.action_release("p1_move_right");code(6);step=6
   await get_tree().create_timer(.6).timeout
   finish()
func finish()->void:
 print("JEEP_WEAR_LAN_RESULT host=",host," distance=",max_motion," lean=",peak_lean," reverse=",min_speed," wheel_steps=",wheel_changes," errors=",errors)
 get_tree().quit(0 if errors.is_empty() else 1)
