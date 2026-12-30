extends Node
## Real host/guest handshake, independent paid M1911 branches on actual actors.
const PORT:=17995
var host:=true
var nm:Node
var sd:Node
var start:=0
var step:=0
var done:=false
var failures:=0
func ck(ok:bool,label:String)->void:
 print("UPGRADE_BRANCH_LAN ","PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");sd=get_node("/root/SaveData");get_tree().current_scene=null
 sd.progress={"version":1,"rank":25,"xp":999999,"samples":{"dogtag":300,"intel":100,"blackbox":50},"unlocked":WeaponData.get_all_ids(),"upgrades":{},"upgrade_branches":{}}
 ck(UpgradeManager.select_branch("m1911","a" if host else "b","weapon",false),"local branch chosen")
 ck(bool(UpgradeManager.purchase_upgrade("m1911",false,"weapon").ok),"local actual purchase")
 nm.client_weapon_action_received.connect(func(_peer,id,_value):if id=="qa_paid_branch_done":done=true)
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func pistol(actor:PlayerEntity)->WeaponBase:
 if is_instance_valid(actor):
  for w in actor.weapons:
   if w.weapon_id in ["pistol","m1911"]:return w
 return null
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-start>65000:push_error("paid branch LAN timeout");get_tree().quit(1);return
 if step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1
  nm.operation_preparing=true
  var allowed:=StratagemData.unlocked_selectable(25,WeaponData.get_all_ids())
  var strats:Array[String]=[]
  for i in 4:strats.append(str(allowed[i]))
  nm.report_loadout_ready(1 if host else 2,true,["shotgun","pistol","grenade"] if host else ["ithaca_37","m1911","m26"],strats)
 if host and step==1 and nm.all_operation_ready():
  var key:=UpgradeManager.storage_key("m1911","weapon")
  ck(str(nm.get_operation_weapon_branches(1).get(key,""))=="a","host A preserved")
  ck(str(nm.get_operation_weapon_branches(2).get(key,""))=="b","guest B reaches host")
  nm.operation_slot_layout=true
  step=2;nm.start_operation(SovietFaction.mark_seed(777,true),1,nm.operation_loadouts)
 var mission:=get_tree().current_scene as MissionWorld
 if not is_instance_valid(mission):return
 if step<3:
  var one:=pistol(mission._get_player_by_index(1));var two:=pistol(mission._get_player_by_index(2))
  if not is_instance_valid(one) or not is_instance_valid(two):return
  mission.set_process(false);mission.phase="station"
  print("UPGRADE_BRANCH_STATE ",str([one.weapon_id,one.branch_id,one.mag_size,two.weapon_id,two.branch_id,two.mag_size]))
  ck(one.weapon_id=="m1911" and one.branch_id=="a" and not one.is_dual_pistol() and one.mag_size==8,"actual actor 1 has paid single item")
  ck(two.weapon_id=="m1911" and two.branch_id=="b" and two.is_dual_pistol() and two.mag_size==14,"actual actor 2 has paid pair")
  step=3
  if not host:
   print("UPGRADE_BRANCH_GUEST_RESULT failures=",failures)
   await get_tree().create_timer(.7).timeout;nm.disconnect_network();get_tree().quit(0 if failures==0 else 1)
  else:
   # Each runner must independently complete and CI checks both exit codes.
   # The live game intentionally rejects arbitrary weapon-action IDs.
   print("UPGRADE_BRANCH_HOST_RESULT failures=",failures)
   await get_tree().create_timer(15.).timeout;get_tree().quit(0 if failures==0 else 1)
