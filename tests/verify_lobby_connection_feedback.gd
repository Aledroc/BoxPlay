extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("LOBBY_FEEDBACK ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var generic:=LobbyWorld._host_error_message(ERR_CANT_CREATE,NetworkManager.DEFAULT_PORT)
 var occupied:=LobbyWorld._host_error_message(ERR_ALREADY_IN_USE,NetworkManager.DEFAULT_PORT)
 check(generic.contains(str(ERR_CANT_CREATE)) and not generic.contains("занят") and occupied.contains("занят"),"only a confirmed occupied-port error names occupancy")
 var lobby:=load("res://world/lobby_world.tscn").instantiate() as LobbyWorld
 add_child(lobby);await get_tree().process_frame
 var nm:=get_node("/root/NetworkManager")
 var before:bool=nm.is_network_active()
 lobby._join_ip_input.text="127.0.0.1";lobby._join_port_input.text="65536";lobby._on_connect_ip_pressed()
 var invalid:bool=lobby._join_status_label.text.contains("1024") and nm.is_network_active()==before
 lobby._join_port_input.text="abc";lobby._on_connect_ip_pressed()
 check(invalid and lobby._join_status_label.text.contains("65535") and nm.is_network_active()==before,"bad port stays in lobby instead of initiating/clamping connection")
 lobby._join_port_input.text=str(NetworkManager.DEFAULT_PORT);lobby._join_ip_input.text="";lobby._on_connect_ip_pressed()
 var props:=lobby._range_barrels
 check(lobby._join_status_label.text.contains("IP хоста") and nm.is_network_active()==before and props.size()==2 and props.all(func(n):return is_instance_valid(n)), "missing address is explained; actual lobby practice props still load")
 print("LOBBY_FEEDBACK_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
