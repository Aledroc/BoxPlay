extends Node
## Real visual identity through ENet, no combat or weapon simulation.
const RIG:=preload("res://assets/characters/enemy_reference_rig.gd")
const PORT:=18283
var host:=true
var nm:Node
var w:MissionWorld
var begin:=0
var step:=0
var ack:=0
var sent:=0
var ready_at:=0
var failures:=0
var runner:CreatureBase
var actor_id:=-1
var expected:Dictionary={}
var spawn_biome:=0
var destination:=Vector2.ZERO
var atlas_path:=""
func ck(ok:bool,msg:String)->void:
 print("RUNNER_BIOME_LAN host=",host," ",msg," ok=",ok)
 if not ok:failures+=1
func finish()->void:
 print("RUNNER_BIOME_LAN_RESULT host=",host," failures=",failures)
 get_tree().quit(1 if failures else 0)
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not "--client" in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_ping_requested.connect(func(_peer,pos):if pos.x==-11000.:ack=maxi(ack,roundi(pos.y)))
 nm.world_event_received.connect(func(id,payload):if id=="qa_runner_biome":expected=payload.duplicate(true))
 begin=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>110000:ck(false,"timeout step "+str(step));finish();return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.operation_loadouts={1:["shotgun","pistol","signal_decoy"],2:["shotgun","pistol","signal_decoy"]};nm.operation_ready={1:true,2:true};nm.operation_preparing=true
  nm.start_operation(777,4,nm.operation_loadouts)
 if not is_instance_valid(w):
  w=get_tree().current_scene as MissionWorld
  if not is_instance_valid(w):return
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";ready_at=now
  for a in w.players:a.set_physics_process(false);a.input_locked=false
  if not host:step=1;nm.send_client_ping(Vector2(-11000.,1.))
 if host:
  if step==1 and ack>=1 and now-ready_at>1500:
   for z in w.enemies():z.set_physics_process(false)
   var points:Dictionary={}
   for y in range(300,int(MissionGenerator.MAP_HEIGHT)-300,180):
    for x in range(300,int(MissionGenerator.MAP_WIDTH)-300,180):
     var p:=Vector2(x,y)
     var code:=RIG.biome_code(w.current_room.get_biome_at(p))
     if code>0 and not points.has(code) and w.is_spawn_pos_walkable(p,20.):points[code]=p
     if points.size()>=2:break
    if points.size()>=2:break
   if points.size()<2:ck(false,"two actual habitat positions");finish();return
   spawn_biome=int(points.keys()[0]);var origin:Vector2=points[spawn_biome];destination=points[points.keys()[1]]
   # At least one of the first three stable IDs selects new art.
   for i in 3:
    var r:CreatureBase=w.spawn_runner(origin,false)
    r.set_physics_process(false);w._refresh_net_registry(true)
    var id:=int(r.get_meta("net_id",-1))
    if id>=0 and id%3!=0:
     runner=r;actor_id=id;break
    r.queue_free()
   if not is_instance_valid(runner):ck(false,"selected actual runner");finish();return
   var rig:Node=runner.visual_root.get("_body_rig")
   runner.visual_root._sync_visuals(.035)
   atlas_path=(rig.get_part("head").texture as AtlasTexture).atlas.resource_path
   ck(int(runner.get_meta("appearance_biome",0))==spawn_biome and rig.appearance_biome==spawn_biome and atlas_path.ends_with("runner_%s.webp"%RIG.BIOME_APPEARANCES[spawn_biome]),"host owns real spawn habitat")
   for player in w.players:player.global_position=origin
   step=2
  elif step==2 and ack>=2:
   runner.global_position=destination
   for player in w.players:player.global_position=destination
   runner.visual_root._sync_visuals(.035)
   var rig:Node=runner.visual_root.get("_body_rig")
   ck(RIG.biome_code(w.current_room.get_biome_at(destination))!=spawn_biome and rig.appearance_biome==spawn_biome and (rig.get_part("head").texture as AtlasTexture).atlas.resource_path==atlas_path,"host crossing biome preserves old art")
   step=3
  elif step==3 and ack>=3:finish();return
  if step>=2 and now-sent>180:
   sent=now;nm.send_world_event("qa_runner_biome",{"step":step,"id":actor_id,"biome":spawn_biome,"path":atlas_path,"pos":runner.global_position});w._broadcast_world_snapshot()
 else:
  if expected.is_empty() or int(expected.step)<=step:return
  var r:CreatureBase=w._net_enemies.get(int(expected.id))
  if not is_instance_valid(r) or r.global_position.distance_to(Vector2(expected.pos))>10.:return
  var rig:Node=r.visual_root.get("_body_rig")
  if not rig.is_configured():return
  r.visual_root._sync_visuals(.035)
  var actual: String=(rig.get_part("head").texture as AtlasTexture).atlas.resource_path
  if rig.appearance_biome!=int(expected.biome) or actual!=str(expected.path):return
  step=int(expected.step)
  ck(int(r.get_meta("appearance_biome",0))==int(expected.biome) and actual==str(expected.path),"replica receives exact immutable host biome and atlas, step "+str(step))
  nm.send_client_ping(Vector2(-11000.,float(step)))
  if step>=3:
   set_process(false)
   await get_tree().create_timer(.7).timeout
   finish()
