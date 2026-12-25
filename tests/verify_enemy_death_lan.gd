extends Node
## Real eight game infected on two ENet peers. Death presentation must not
## rerun host-only rewards, damage logic or spawn side effects.
const PORT:=18007
const KINDS:=["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]
var host:=true
var capture:=false
var baseline:=false
var nm:Node
var mission:MissionWorld
var t0:=0
var ack:=-1
var step:=0
var actors:Array[CreatureBase]=[]
var ids:Array[int]=[]
var old_bestiary:Dictionary
var errors:=0
func check(ok:bool,msg:String)->void:
 print("PASS " if ok else "FAIL ",msg)
 if not ok:errors+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client");baseline=OS.get_cmdline_user_args().has("--baseline");capture=OS.get_cmdline_user_args().has("--capture")
 nm=get_node("/root/NetworkManager");old_bestiary=get_node("/root/SaveData").bestiary_kills.duplicate(true);get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,v):
  if id=="qa_enemy_death":ack=maxi(ack,int(v)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>75000:push_error("enemy death timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:step=1;nm.send_client_weapon_action("qa_enemy_death",0)
 if host:
  if step==1 and ack>=0:
   var center:=mission.landing_pos+Vector2(-130.,-90.)
   for i in KINDS.size():
    var z:=load("res://entities/"+KINDS[i]+".tscn").instantiate() as CreatureBase;mission.entities.add_child(z)
    z.global_position=center+Vector2(float(i%4)*72.,float(i/4)*75.);z.facing_direction=Vector2.RIGHT;z.is_emerging=false;z.set_physics_process(false);actors.append(z)
   mission._refresh_net_registry()
   for z in actors:ids.append(int(z.get_meta("net_id")))
   mission.mission_state["qa_death_ids"]=ids;mission.mission_state["qa_death_center"]=center+Vector2(108.,42.);mission.mission_state["qa_death_phase"]=1;step=2
  elif step==2 and ack>=1:
   for z in actors:z.die()
   check(actors.all(func(z):return z.is_dead and z.health==0.),"all actual host actors die")
   mission.mission_state["qa_death_phase"]=2;step=3
  elif step==3 and ack>=2:
   if actors.any(func(z):return is_instance_valid(z)):return
   mission.mission_state["qa_death_phase"]=3;step=4
  elif step==4 and ack>=3:
   print("HOST_DEATH_LAN failures=",errors);get_tree().quit(0 if errors==0 else 1)
 else:
  var phase:int=mission.mission_state.get("qa_death_phase",0);var target_ids:Array=mission.mission_state.get("qa_death_ids",[])
  if phase==1 and step==1 and target_ids.size()==KINDS.size():
   for id in target_ids:
    if not is_instance_valid(mission._net_enemies.get(id)):return
   check(target_ids.all(func(id):return not mission._net_enemies[id].is_dead),"all eight living replicas visible")
   step=2
   if capture and DisplayServer.get_name()!="headless":
    mission.set_physics_process(false);var camera:=get_viewport().get_camera_2d()
    if camera:camera.global_position=mission.mission_state.qa_death_center;camera.zoom=Vector2.ONE*1.65;camera.reset_smoothing();camera.force_update_scroll()
    for i in 3:await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/enemy-death-before.png")
   nm.send_client_weapon_action("qa_enemy_death",1)
  elif step==2 and phase==2:
   step=3
   # Let the regular visual controller process the confirmed death bit.
   for i in 6:await get_tree().process_frame
   var observed:=0;var posed:=0;var collisions_disabled:=0
   for id in target_ids:
    var z:CreatureBase=mission._net_enemies.get(id)
    if not is_instance_valid(z):continue
    if z.is_dead and z.health==0.:observed+=1
    if z.visual_root._death_started:posed+=1
    if z.collision_shape.disabled:collisions_disabled+=1
   print("CLIENT_DEATH_LAN states=",observed," poses=",posed," no_collision=",collisions_disabled)
   check(observed==8 and posed==8 and collisions_disabled==8,"eight authoritative death visuals and removed ghost collision")
   if capture and DisplayServer.get_name()!="headless":
    for i in 4:await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/enemy-death-after.png")
   nm.send_client_weapon_action("qa_enemy_death",2)
  elif step==3 and phase==3:
   for id in target_ids:
    if mission._net_enemies.has(id):return
   check(get_node("/root/SaveData").bestiary_kills==old_bestiary,"no duplicated private kill rewards on the client")
   print("CLIENT_DEATH_RESULT failures=",errors);step=4;nm.send_client_weapon_action("qa_enemy_death",3)
   await get_tree().create_timer(.6).timeout;get_tree().quit(0 if baseline or errors==0 else 1)
