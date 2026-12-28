extends Node
## A targeted actual ENet pair: identical fictional radio compound, separate
## player actions at the authored cargo and control-note positions.
const SEED:=10
const LEVEL:=2
const PORT:=18364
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
 print("RADIO_LAN ","HOST" if host else "CLIENT"," ",label," ok=",ok)
 if not ok:failures+=1
func signature()->Array:
 var site:Dictionary=world.plan.get("mission_sites",{}).get(task.index,{})
 if site.is_empty():return []
 var result:Array=[site.anchor,site.access_path,site.stage_points,world.current_room.elevation_at(site.anchor)]
 var roles:Array=["apron","ground"]
 for part in site.parts:roles.append(str(part.role))
 for role in roles:
  var found:=false
  for node in world.current_room._props_root.get_children():
   if node is Sprite2D and int(node.get_meta("mission_site_index",-1))==task.index and str(node.get_meta("mission_site_role",""))==role:
    result.append([role,node.global_position,node.texture.resource_path,node.scale]);found=true;break
  if not found:return []
 return result
func publish(n:int)->void:
 world.mission_state["qa_radio_site_step"]=n
 world.mission_state["qa_radio_site_sig"]=hash(signature())
 world._publish_mission_state(task);world._refresh_net_registry();world._broadcast_world_snapshot()
func press_e()->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
 world._input(e)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>120000:push_error("RADIO_SITE_LAN timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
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
   if obj.mode=="upload":task=obj;break
  if not is_instance_valid(task):get_tree().quit(1);return
  if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
 var p:=world._get_local_player()
 if host:
  var guest:=world._get_player_by_index(2)
  if step==-1 and ack>=-1:
   p.global_position=task.zone;world._tick_station(0.)
   var sig:=signature()
   if sig.size()<10:get_tree().quit(1);return
   check(Vector2(sig[2][0]).distance_to(task.cargo[0].box.global_position)<.1 and Vector2(sig[2][1]).distance_to(task.state.upload_record_pos)<.1,"actual host cargo and control note match authored positions")
   p.global_position=task.cargo[0].box.global_position;task.tick(.1)
   check(p.carrying_cargo,"host picks up actual cargo while guest studies note")
   guest.global_position=task.state.upload_record_pos;step=0;publish(0)
  elif step==0 and bool(task.state.get("upload_terminal_started",false)):
   check(p.carrying_cargo and not task.state.upload_cargo_ready,"independent guest confirmation while cargo still carried")
   p.global_position=task.zone;task.tick(.1)
   guest.global_position=task.zone+Vector2(120,120);task.tick(18.1)
   check(task.stage==2 and bool(task.state.upload_record_ready) and bool(task.state.upload_cargo_ready),"original independent roles enable original next phase")
   step=1;publish(1)
  elif step==1 and ack>=1:
   print("RADIO_LAN_RESULT host failures=",failures);finish_at=now+4000
  if now-sent>=200:
   sent=now
   if step<0:world._publish_mission_state(task)
   world._broadcast_world_snapshot()
  return
 if step<0 and now-sent>=500:
  sent=now;nm.send_client_ping(Vector2(-10000.,-1.))
 var seen:=int(world.mission_state.get("qa_radio_site_step",-1))
 if seen<=step:return
 if seen==0:
  var offer:=world._available_field_terminal_offer(task)
  if str(offer.get("key",""))!="upload_note":return
  var sig:=signature()
  check(sig.size()>=10 and hash(sig)==int(world.mission_state.get("qa_radio_site_sig",0)) and Vector2(sig[2][1]).distance_to(Vector2(offer.pos))<.2,"guest sees identical native site and actual note")
  p.global_position=Vector2(offer.pos);p.input_locked=false;press_e()
  var panel:Control=world._field_terminal
  if not is_instance_valid(panel) or not panel.visible:get_tree().quit(1);return
  for i in panel.puzzle.target.size():
   panel.cursor=i
   while int(panel.puzzle.values[i])!=int(panel.puzzle.target[i]):panel.command("up")
  panel.command("confirm");step=0
 elif seen==1:
  check(not world._field_terminal.visible and not p.input_locked,"guest unblocked after accepted note")
  step=1;nm.send_client_ping(Vector2(-10000.,1.))
  print("RADIO_LAN_RESULT client failures=",failures);finish_at=now+400
