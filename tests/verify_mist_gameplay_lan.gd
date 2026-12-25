extends Node
## Verify the existing digital throwable has a distinct, host-owned infected
## effect; movement, no damage, overlapping zone rule, and expiration.
const PORT:=18009
const KINDS:=["zombie","runner","devil","screamer","spitter","swamper","bomber","tank","queen"]
const EXPECTED:=[.60,.75,.80,.65,.70,.85,.70,.90,.95]
var nm:Node
var mission:MissionWorld
var host:=true
var actors:Array[CreatureBase]=[]
var initial_hp:Array[float]=[]
var moving:ZombieEntity
var outside:CreatureBase
var center:=Vector2.ZERO
var errors:=0
var ack:=-1
var t0:=0
var step:=0
var phase_at:=0
var base_speed:=0.0
var cloud:SmokeCloudEffect
func check(ok:bool,msg:String)->void:
 print("PASS " if ok else "FAIL ",msg)
 if not ok:errors+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,v):
  if id=="qa_mist":ack=maxi(ack,int(v)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _physics_process(delta:float)->void:
 if is_instance_valid(moving):moving._tick_patrol_and_alarm(delta)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>60000:push_error("mist timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:step=1;nm.send_client_weapon_action("qa_mist",0)
 if host:
  if step==1 and ack>=0:
   center=mission.landing_pos+Vector2(-70.,-90.)
   for i in KINDS.size():
    var pos:=center+Vector2.from_angle(float(i)*TAU/9.)*55.
    var z:=spawn_actor(KINDS[i],pos);actors.append(z);initial_hp.append(z.health)
   moving=actors[0] as ZombieEntity
   moving.setup_patrol(PackedVector2Array([center+Vector2(-80.,0.),center+Vector2(80.,0.)]),0,false,-1,0.)
   outside=spawn_actor("zombie",center+Vector2(420.,0.))
   mission._refresh_net_registry();mission.mission_state["qa_mist_id"]=int(moving.get_meta("net_id"))
   phase_at=now;step=2
  elif step==2 and now-phase_at>350:
   base_speed=moving.velocity.length();check(base_speed>1.,"actual normal infected patrol movement before cloud")
   mission.mission_state["qa_mist_base"]=base_speed
   var grenade:=load("res://weapons/grenade_projectile.tscn").instantiate() as GrenadeProjectile
   grenade.catalog_id="m18_smoke";grenade.damage=0.;grenade.configured_radius=140.
   mission.projectiles.add_child(grenade);grenade.global_position=center;grenade.explode()
   for n in mission.projectiles.get_children():
    if n is SmokeCloudEffect:cloud=n
   assert(is_instance_valid(cloud));phase_at=now;step=3
  elif step==3 and now-phase_at>1900:
   var good:=0;var unchanged:=0
   for i in actors.size():
    if is_equal_approx(actors[i].get_status_speed_mult(),EXPECTED[i]):good+=1
    if is_equal_approx(actors[i].health,initial_hp[i]):unchanged+=1
   var velocity_ratio:=moving.velocity.length()/base_speed
   print("HOST_MIST types=",good,"/9 unchanged_hp=",unchanged,"/9 patrol_ratio=",velocity_ratio)
   check(good==9 and unchanged==9,"nine types distinguish fictional mist without damage")
   check(absf(velocity_ratio-.60)<.03 and outside.get_status_speed_mult()==1.,"actual movement slows only inside cloud")
   var player:=get_tree().get_first_node_in_group("players") as PlayerEntity
   check(is_instance_valid(player) and player.get_status_speed_mult()==1.,"no player mobility effect")
   mission.mission_state["qa_mist_phase"]=1;step=4
  elif step==4 and ack>=1:
   cloud._elapsed=cloud.duration*.96
   phase_at=now;step=5
  elif step==5 and now-phase_at>1100:
   check(actors.all(func(z):return z.get_status_speed_mult()==1.),"all game movement modifiers expire")
   check(absf(moving.velocity.length()/base_speed-1.)<.03,"normal patrol movement restored")
   mission.mission_state["qa_mist_phase"]=2;step=6
  elif step==6 and ack>=2:
   print("HOST_MIST_RESULT failures=",errors);get_tree().quit(0 if errors==0 else 1)
 else:
  var phase:int=mission.mission_state.get("qa_mist_phase",0)
  var id:int=mission.mission_state.get("qa_mist_id",0)
  var replica:CreatureBase=mission._net_enemies.get(id)
  if not is_instance_valid(replica):return
  var normal:float=mission.mission_state.get("qa_mist_base",0.)
  if normal<=0.:return
  if step==1 and phase==1:
   var found:=false
   for obj in mission._net_objects.values():
    if obj is SmokeCloudEffect and obj.visual_replica and not obj.infected_disorientation:found=true
   var ratio:=replica.velocity.length()/normal
   print("CLIENT_MIST velocity_ratio=",ratio," local_modifier=",replica.get_status_speed_mult())
   check(found and absf(ratio-.60)<.10 and replica.get_status_speed_mult()==1.,"client receives true slowed movement and visual mist, no local AI status")
   step=2;nm.send_client_weapon_action("qa_mist",1)
  elif step==2 and phase==2:
   check(absf(replica.velocity.length()/normal-1.)<.10,"client gets restored actual movement")
   print("CLIENT_MIST_RESULT failures=",errors);step=3;nm.send_client_weapon_action("qa_mist",2)
   await get_tree().create_timer(.6).timeout;get_tree().quit(0 if errors==0 else 1)
func spawn_actor(kind:String,pos:Vector2)->CreatureBase:
 var z:=load("res://entities/"+kind+".tscn").instantiate() as CreatureBase
 mission.entities.add_child(z);z.global_position=pos;z.set_physics_process(false)
 # Isolate test movement from procedural static collision; production is unchanged.
 z.collision_mask=0;z.collision_layer=0;z.is_emerging=false
 return z
