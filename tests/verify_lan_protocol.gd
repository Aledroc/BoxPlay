extends Node
## Run with --client, --port=N, --expect=compatible|reject|legacy and
## optional --version=... to exercise SceneMultiplayer's pre-RPC gate.
var port:=17946
var role:="host"
var expected:="compatible"
var nm:Node
var started:=0
var sent:=0
var linked:=false
var sample:=0
var valid:=0
var arrays:=0
var reason:=""
var first_rejection:=0
func _ready()->void:
 for a in OS.get_cmdline_user_args():
  if a=="--client":role="client"
  elif a.begins_with("--port="):port=int(a.trim_prefix("--port="))
  elif a.begins_with("--expect="):expected=a.trim_prefix("--expect=")
  elif a.begins_with("--version="):ProjectSettings.set_setting("application/config/version",a.trim_prefix("--version="))
 nm=get_node("/root/NetworkManager");nm.auto_launch_world_on_start=false
 nm.lobby_roster_updated.connect(func(r):
  if r.size()>=2:linked=true)
 nm.join_rejected.connect(func(msg:String):reason=msg;print(role," REJECTED ",msg))
 if nm.has_signal("protocol_incompatible"):
  nm.connect("protocol_incompatible",func(msg:String):reason=msg;first_rejection=Time.get_ticks_msec();print(role," PROTOCOL ",msg))
 nm.world_snapshot_received.connect(func(s):
  sample+=1
  if s is Dictionary and s.get("k","")=="mission" and s.get("en",[]).size()==32:valid+=1
  elif s is Array:arrays+=1)
 started=Time.get_ticks_msec()
 if role=="host":assert(nm.host_game(port)==OK)
 else:assert(nm.join_game("127.0.0.1",port)==OK)
 print(role," version=",ProjectSettings.get_setting("application/config/version")," expect=",expected)
func _process(_dt:float)->void:
 var t:=Time.get_ticks_msec()-started
 if role=="host" and linked and nm.get_connected_peer_count()>0 and t>1000 and sent<5:
  var en:Array=[]
  for i in 32:en.append([i+1,"zombie",float(100+i*3),float(200+i*2),100.0,0,1.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0])
  var snapshot:Dictionary={"k":"mission","en":en,"ob":[],"pj":[],"pl":[],"ms":{"test":true}}
  nm.send_world_snapshot(snapshot);sent+=1
 var done:=false
 var success:=false
 if expected=="reject":
  done=(first_rejection>0 and Time.get_ticks_msec()-first_rejection>600) or t>12000
  success=not linked and valid==0 and sent==0 and not reason.is_empty() and nm.get_connected_peer_count()==0
 elif expected=="compatible":
  done=t>9000 if role=="client" else t>12000
  success=linked and (valid>0 if role=="client" else sent==5)
 else:
  done=t>10000;success=valid==0
 if done:
  print("PROBE_RESULT role=",role," linked=",linked," samples=",sample," valid_dicts=",valid," incompatible_arrays=",arrays," sent=",sent," peers=",nm.get_connected_peer_count()," reason=",reason," PASS=",success)
  get_tree().quit(0 if success else 1)
