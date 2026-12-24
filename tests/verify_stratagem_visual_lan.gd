extends Node
## Real ENet peers. Spawn actual game support objects and effects on the
## host; the client must show read-only replicas, not simulate damage.
const PORT:=17991
var host:=true
var baseline:=false
var capture:=false
var nm:Node
var mission:MissionWorld
var t0:=0
var step:=0
var ack:=-1
var sample_at:=0
var owned:Array[Node2D]=[]
var failures:=0
var rx:=0
var last_diag:=0
var saw_art:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 for a in OS.get_cmdline_user_args():
  if a=="--client":host=false
  if a=="--baseline":baseline=true
  if a=="--capture":capture=true
 nm=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):
  if id=="qa_strat_visual":ack=maxi(ack,int(value)))
 nm.world_snapshot_received.connect(func(raw):
  if raw is Dictionary and str(raw.get("k",""))=="mission":rx+=1)
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>(90000 if capture else 40000):push_error("stratagem visual test timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false)
  if not host:step=1;nm.send_client_weapon_action("qa_strat_visual",0)
 if now-last_diag>10000:
  last_diag=now;print("DIAG host=",host," step=",step," rx=",rx," wire=",nm.snapshot_wire_bytes," objects=",mission._net_objects.size()," peers=",nm.get_connected_peer_count())
 if not host and get_tree().get_nodes_in_group("game_artillery_impact_visual").size()>0:saw_art=true
 if host:
  if step==1 and ack>=0:
   step=2;spawn_support();mission.mission_state["qa_strat_phase"]=1
  elif step==2 and ack>=1:
   step=3
   for node in owned:
    if is_instance_valid(node):node.queue_free()
   mission.mission_state["qa_strat_phase"]=2
  elif step==3 and ack>=2:
   print("HOST_STRAT_VISUAL_RESULT raw=",nm.snapshot_raw_bytes," wire=",nm.snapshot_wire_bytes)
   get_tree().quit(0)
 else:
  if step==1 and int(mission.mission_state.get("qa_strat_phase",0))==1:
   step=2;sample_at=now
  if step==2 and (now-sample_at>150 or capture):
   step=3
   var turret:=find_kind("strat_turret:turret_m60") as TurretBase
   var wall:=find_kind("strat_turret:barricade_sandbags") as TurretBase
   var flare:=find_kind("strat_strike:flare") as StrikeEffect
   var napalm:=find_kind("strat_strike:napalm_f4") as StrikeEffect
   var artillery:=find_kind("strat_strike:artillery_105") as StrikeEffect
   var count:=0
   for n in [turret,wall,flare,napalm,artillery]:
    if is_instance_valid(n):count+=1
   var art_count:=get_tree().get_nodes_in_group("game_artillery_impact_visual").size()
   var ok:=count==5 and saw_art
   if is_instance_valid(turret):
    ok=ok and is_equal_approx(turret.hp,94.) and turret.ammo==161 and absf(turret.aim_angle-.74)<.01 and bool(turret.get("visual_replica"))
   if is_instance_valid(wall):
    ok=ok and is_equal_approx(wall.hp,220.) and is_instance_valid(wall.get_node_or_null("CollisionShape2D")) and bool(wall.get("visual_replica"))
   if is_instance_valid(flare):ok=ok and bool(flare.get("visual_replica")) and is_instance_valid(flare.get_node_or_null("FlareLight"))
   if is_instance_valid(napalm):ok=ok and bool(napalm.get("visual_replica")) and is_instance_valid(napalm.get_node_or_null("NapalmVisual")) and napalm.hits_enemies==0 and napalm.hits_players==0
   if is_instance_valid(artillery):ok=ok and bool(artillery.get("visual_replica")) and artillery.hits_enemies==0 and artillery.hits_players==0
   if not ok:failures+=1
   print("CLIENT STRAT_VISUAL objects=",count," artillery_art=",art_count," readonly=",ok)
   if capture:
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/stratagem-lan-"+("before" if baseline else "after")+".png")
   nm.send_client_weapon_action("qa_strat_visual",1)
  elif step==3 and int(mission.mission_state.get("qa_strat_phase",0))==2:
   step=4;sample_at=now
  elif step==4 and now-sample_at>300:
   var removed:=true
   for kind in ["strat_turret:turret_m60","strat_turret:barricade_sandbags","strat_strike:flare","strat_strike:napalm_f4","strat_strike:artillery_105"]:
    if is_instance_valid(find_kind(kind)):removed=false
   if not removed:failures+=1
   print("CLIENT_STRAT_VISUAL_RESULT failures=",failures," removed=",removed)
   step=5;nm.send_client_weapon_action("qa_strat_visual",2)
   await get_tree().create_timer(.6).timeout
   get_tree().quit(0 if baseline or failures==0 else 1)
func find_kind(kind:String)->Node2D:
 for id in mission._net_objects:
  if str(mission._net_kinds.get(id,""))==kind:return mission._net_objects[id]
 return null
func spawn_support()->void:
 var origin:=mission.landing_pos
 var turret:=mission.spawn_turret_stratagem("turret_m60",origin+Vector2(70,65))
 turret.set_physics_process(false);turret.hp=94.;turret.ammo=161;turret.aim_angle=.74
 var wall:=mission.spawn_turret_stratagem("barricade_sandbags",origin+Vector2(30,125))
 wall.set_physics_process(false);wall.hp=220.
 var flare:=mission.spawn_strike("flare",origin,origin+Vector2(150,45));flare.set_physics_process(false)
 var napalm:=mission.spawn_strike("napalm_f4",origin+Vector2(30,175),origin+Vector2(155,190));napalm.set_physics_process(false)
 var artillery:=mission.spawn_strike("artillery_105",origin,origin+Vector2(180,-75));artillery.set_physics_process(false)
 artillery.tick_strike(.01)
 # Hold the last cosmetic event in the fixture until its actual receipt.
 owned.assign([turret,wall,flare,napalm,artillery])
 print("HOST created five actual support objects, game impact count=",get_tree().get_nodes_in_group("game_artillery_impact_visual").size())
