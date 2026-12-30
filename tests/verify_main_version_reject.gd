extends Node
const PORT:=18772
var host:=true
var nm:Node
var start:=0
var rejected:=false
var rejected_at:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host="--client" not in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 if not host:ProjectSettings.set_setting("application/config/version","1.4.16")
 nm.protocol_incompatible.connect(func(_reason:String):rejected=true;rejected_at=Time.get_ticks_msec())
 start=Time.get_ticks_msec()
 var status:int=nm.host_game(PORT) if host else nm.join_game("127.0.0.1",PORT)
 if status!=OK:get_tree().quit(1)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-start>22000:push_error("MAIN_VERSION_REJECT timeout");get_tree().quit(1);return
 if not rejected or now-rejected_at<800:return
 if nm.get_connected_peer_count()!=0:push_error("MAIN_VERSION_REJECT mixed peer connected");get_tree().quit(1);return
 print("MAIN_VERSION_REJECT_PASS ", "host" if host else "guest")
 nm.disconnect_network();get_tree().quit()
