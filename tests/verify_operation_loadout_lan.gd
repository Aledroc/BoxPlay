extends Node
## Runs the actual reliable loadout and operation-launch RPCs with two peers.
const PORT:=17945
const HOST_LOADOUT:=["m16a1","pistol","barrel","m26"]
const CLIENT_LOADOUT:=["m14","uzi","mine","m18_smoke"]
var role:="host"
var baseline:=false
var nm:Node
var started:=0
var phase:=0
var launched_at:=0
var initial_ok:=false
var owned_slot_only:=false
var switched_at:=0
func _ready()->void:
 for a in OS.get_cmdline_user_args():
  if a=="--client":role="client"
  if a=="--baseline":baseline=true
 nm=get_node("/root/NetworkManager");nm.auto_launch_world_on_start=false
 nm.operation_started.connect(func(_seed,_diff,loadouts):print(role," operation RPC local_slot=",nm.get_local_player_index()," peers=",nm.get_connected_peer_count()," roster=",nm.get_sorted_roster().size()," loadout=",nm.get_local_loadout(loadouts)))
 get_tree().current_scene=null
 started=Time.get_ticks_msec()
 if role=="host":assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func ids(p:PlayerEntity)->Array[String]:
 var out:Array[String]=[]
 for w in p.weapons:out.append(w.weapon_id)
 return out
func includes(p:PlayerEntity,wanted:Array)->bool:
 var actual:=ids(p)
 for id in wanted:
  if not actual.has(str(id)):return false
 return true
func held_art(p:PlayerEntity)->String:
 var sprite:Sprite2D=p.visual_root.get("_weapon_sprite") if p.visual_root else null
 return sprite.texture.resource_path if is_instance_valid(sprite) and sprite.texture else ""
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-started>65000:
  push_error("Operation loadout test timed out");get_tree().quit(1);return
 if role=="client" and phase==0 and nm.is_client() and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  phase=1
  # Deliberately submit another slot, then the actual client's selection.
  nm.report_loadout_ready(1,true,["mine"])
  nm.report_loadout_ready(2,true,CLIENT_LOADOUT)
 if role=="host" and phase==0 and nm.get_connected_peer_count()==1 and nm.operation_loadouts.has(2):
  phase=1;owned_slot_only=not nm.operation_loadouts.has(1)
  nm.start_operation(777,1,{1:HOST_LOADOUT,2:nm.operation_loadouts[2]})
 var mission:=get_tree().current_scene as MissionWorld
 if not is_instance_valid(mission):return
 if launched_at==0:
  launched_at=now
  print(role," mission ready slot=",nm.get_local_player_index()," peers=",nm.get_connected_peer_count()," players=",mission.players.size()," local_loadout=",mission.local_loadout)
 if now-launched_at<1500:return
 if role=="host":
  var p1:=mission._get_player_by_index(1);var p2:=mission._get_player_by_index(2)
  if phase==1:
   phase=2;initial_ok=includes(p1,HOST_LOADOUT) and includes(p2,CLIENT_LOADOUT) and p1.active_weapon.weapon_id=="m16a1" and p2.active_weapon.weapon_id=="m14"
   print("HOST equipped p1=",ids(p1)," p2=",ids(p2)," initial=",initial_ok," slot_ownership=",owned_slot_only)
  if switched_at==0 and p2.active_weapon.weapon_id=="uzi":switched_at=now
  if (switched_at>0 and now-switched_at>3000) or now-launched_at>30000:
   var switched:=switched_at>0
   print("HOST switched client visual slot=",p2.active_weapon.weapon_id," PASS=",initial_ok and switched and owned_slot_only)
   get_tree().quit(0 if baseline or (initial_ok and switched and owned_slot_only) else 1)
 else:
  var local:=mission._get_local_player()
  if phase==1:
   phase=2;initial_ok=includes(local,CLIENT_LOADOUT) and local.active_weapon.weapon_id=="m14"
   print("CLIENT slot=",local.player_index," net_slot=",nm.get_local_player_index()," players=",mission.players.size()," peers=",nm.get_connected_peer_count()," equipped ",ids(local)," primary=",local.active_weapon.weapon_id," art=",held_art(local)," success=",initial_ok)
  if phase==2 and now-launched_at>2700:
   phase=3;nm.send_client_weapon_action("slot",3)
  if phase==3 and now-launched_at>4400:
   var switched:=local.active_weapon.weapon_id=="uzi"
   print("CLIENT switched=",local.active_weapon.weapon_id," art=",held_art(local)," PASS=",initial_ok and switched)
   get_tree().quit(0 if baseline or (initial_ok and switched) else 1)
