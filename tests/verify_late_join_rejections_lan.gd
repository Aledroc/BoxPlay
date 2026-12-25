extends Node
## Four real connections to a frozen initial landing: three pending slots and
## a refused fourth request. Expire the pending reservations without spending.
const PORT:=17995
var nm:Node
var world:MissionWorld
var host:=true
var overflow:=false
var t0:=0
var state:=0
var failures:=0
var reason:=""
func check(ok:bool,label:String)->void:
 print("LATE_JOIN_REJECTION ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 var args:=OS.get_cmdline_user_args()
 host=not args.has("--client")
 overflow=args.has("--overflow")
 get_tree().current_scene=null
 nm=get_node("/root/NetworkManager")
 nm.join_rejected.connect(func(text):reason=text)
 t0=Time.get_ticks_msec()
 if host:
  assert(nm.host_game(PORT)==OK)
  call_deferred("start_host")
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func start_host()->void:
 nm.start_operation(777,1,{1:["pistol"]})
 world=get_tree().current_scene as MissionWorld
 world.set_process(false)
 print("REJECTION_HOST_READY")
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-t0>90000:push_error("late join rejection test timeout");get_tree().quit(1);return
 if not host:
  if not reason.is_empty():
   check("Отряд полон" in reason if overflow else "Истекло время" in reason,"clear correct rejection: "+reason)
   check(not get_tree().current_scene is MissionWorld and not nm.is_network_active(),"refused before operative creation")
   finish()
  return
 if not is_instance_valid(world):return
 if state==0 and nm._late_join_pending.size()==3:
  var slots:Array=[]
  for record in nm._late_join_pending.values():slots.append(record.slot)
  slots.sort()
  check(slots==[2,3,4] and nm._assign_free_slot()==0,"exactly three unique reserved slots")
  check(world.players.size()==1 and world.reinforcements_left==5,"no cost at pending reservation")
  state=1
  print("REJECTION_THREE_PENDING")
 elif state==1 and nm.get_connected_peer_count()>=4:
  state=2
 elif state==2 and nm.get_connected_peer_count()==3:
  check(nm._late_join_pending.size()==3 and world.players.size()==1 and world.reinforcements_left==5,"overflow refused without slot or cost")
  # Trigger the real deadline path without waiting 45 seconds in CI.
  for record in nm._late_join_pending.values():record.deadline=Time.get_ticks_msec()-1
  state=3
 elif state==3 and nm.get_connected_peer_count()==0:
  check(nm._late_join_pending.is_empty() and nm._assign_free_slot()==2 and world.players.size()==1 and world.reinforcements_left==5,"all expired slots released, no tokens spent")
  finish()
func finish()->void:
 print("LATE_JOIN_REJECTION_RESULT host=",host," overflow=",overflow," failures=",failures)
 get_tree().quit(1 if failures else 0)
