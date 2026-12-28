extends Node
## Actual two player ENet scene: same debris and original independent
## proximity readings at two authored record positions.
const SEED:=23
const LEVEL:=2
const PORT:=18365
var host:=true
var nm:Node
var world:MissionWorld
var task:MissionObjective
var begin:=0
var launched:=false
var step:=-1
var ack:=-2
var sent:=0
var failures:=0
var finish_at:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 host="--client" not in OS.get_cmdline_user_args()
 get_tree().current_scene=null;begin=Time.get_ticks_msec()
 nm=get_node("/root/NetworkManager")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,label:String)->void:
 print("WRECK_LAN ","HOST" if host else "CLIENT"," ",label," ok=",ok)
 if not ok:failures+=1
func signature()->Array:
 var site:Dictionary=world.plan.get("mission_sites",{}).get(task.index,{})
 if site.is_empty():return []
 var result:Array=[site.anchor,site.access_path,site.stage_points,site.plane_record_points,world.current_room.elevation_at(site.anchor)]
 var roles:Array=["apron","ground"]
 for part in site.parts:roles.append(str(part.role))
 for role in roles:
  var found:=false
  for node in world.current_room._props_root.get_children():
   if node is Sprite2D and int(node.get_meta("mission_site_index",-1))==task.index and str(node.get_meta("mission_site_role",""))==role:
    result.append([role,node.global_position,node.texture.resource_path]);found=true;break
  if not found:return []
 return result
func publish(n:int)->void:
 world.mission_state["qa_wreck_site_step"]=n
 world.mission_state["qa_wreck_site_sig"]=hash(signature())
 world._publish_mission_state(task);world._refresh_net_registry();world._broadcast_world_snapshot()
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>120000:push_error("WRECK_SITE_LAN timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if finish_at>0:
  if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
  return
 if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  launched=true;nm.start_operation(SEED,LEVEL,{})
 if not is_instance_valid(world):
  var candidate:=get_tree().current_scene as MissionWorld
  if not is_instance_valid(candidate) or candidate.phase!="station":return
  world=candidate;world.set_process(false);world.set_physics_process(false)
  for p in world.players:p.set_physics_process(false);p.input_locked=false
  for obj in world.objectives:
   if obj.mode=="blackbox_hack":task=obj;break
  if not is_instance_valid(task):get_tree().quit(1);return
  if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
 var p:=world._get_local_player()
 if host:
  var guest:=world._get_player_by_index(2)
  if step==-1 and ack>=-1:
   p.global_position=task.zone;world._tick_station(0.)
   var sig:=signature()
   if sig.size()<10:get_tree().quit(1);return
   check(Vector2(sig[2][0]).distance_to(task.cargo[0].box.global_position)<.1 and sig[3]==task.state.plane_record_points,"actual host module and both records use authored positions")
   p.global_position=task.state.plane_record_points[1];guest.global_position=task.state.plane_record_points[0]
   step=0;publish(0)
  elif step==0 and ack>=0:
   p.global_position=task.state.plane_record_points[1];guest.global_position=task.state.plane_record_points[0]
   task.tick(float(task.route[1][3])/2.+.1)
   check(int(task.state.plane_record_count)==2,"both actual players independently verify the two notes")
   p.global_position=task.cargo[0].box.global_position;task.tick(.1)
   p.global_position=task.zone;task.tick(.1)
   check(task.stage==2 and bool(task.state.plane_module_ready),"original independent roles enable original recovery")
   step=1;publish(1)
  elif step==1 and ack>=1:
   print("WRECK_LAN_RESULT host failures=",failures);finish_at=now+4000
  if now-sent>=200:
   sent=now
   if step<0:world._publish_mission_state(task)
   world._broadcast_world_snapshot()
  return
 if step<0 and now-sent>=500:
  sent=now;nm.send_client_ping(Vector2(-10000.,-1.))
 var seen:=int(world.mission_state.get("qa_wreck_site_step",-1))
 if seen<=step:return
 if seen==0:
  var sig:=signature()
  check(sig.size()>=10 and hash(sig)==int(world.mission_state.get("qa_wreck_site_sig",0)),"guest sees identical native wreck debris, approach and records")
  var actual:=0
  for node in world._get_network_props():
   if node is Sprite2D and node.texture and node.texture.resource_path.ends_with("depot_receipt_idle.svg") and sig[3].any(func(point):return node.global_position.distance_to(Vector2(point))<.5):actual+=1
  if actual<2:return
  check(actual==2,"guest sees both actual record markers at their authored positions")
  step=0;nm.send_client_ping(Vector2(-10000.,0.))
 elif seen==1:
  var offer:=world._available_field_terminal_offer(task)
  if str(offer.get("kind",""))!="restore":return
  check(Vector2(offer.pos).distance_to(task.zone)<.1,"guest sees original recovery terminal at wreck")
  step=1;nm.send_client_ping(Vector2(-10000.,1.))
  print("WRECK_LAN_RESULT client failures=",failures);finish_at=now+400
