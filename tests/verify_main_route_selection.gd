extends Node
var failures:=0
func ck(ok:bool,caption:String)->void:
 print("MAIN_ROUTE ",caption," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func click(hud:MissionHud,pos:Vector2)->void:
 var e:=InputEventMouseButton.new()
 e.pressed=true;e.button_index=MOUSE_BUTTON_RIGHT
 e.position=pos/hud.tactical_map.map_size*hud.tactical_map.size
 hud._on_map_gui_input(e)
func run()->void:
 var hud:=MissionHud.new();add_child(hud)
 hud.set_insertion_hud_alpha(1.0);hud.toggle_tactical_map()
 for i in 4:await get_tree().process_frame
 var world:=MissionWorld.new();world.phase="station"
 var surface:=preload("res://ui/operation_command_surface.gd").new()
 surface.configure(world,hud)
 var p:=PlayerEntity.new();p.position=Vector2(400.,400.)
 var map_size:=Vector2(4000.,4000.)
 var objectives:Array[Dictionary]=[
  {"main_index":0,"codename":"АРХИВ","pos":Vector2(1200,1200),"done":false},
  {"main_index":1,"codename":"СВЯЗЬ","pos":Vector2(3000,3000),"done":false},
  {"side_index":0,"optional":true,"codename":"ПРИВАЛ","pos":Vector2(450,450),"done":false},
 ]
 hud.update_minimap(map_size,[],objectives,Vector2(3800,3800),false,[])
 click(hud,objectives[1].pos)
 var selected:=hud.tracked_main_index==1 and hud.tracked_side_index==-1 and int(surface._course_record(p).get("main_index",-1))==1
 objectives[1].pos=Vector2(3200,2900);objectives[1].terminal_ready=true;objectives[1].terminal_caption="РАДИОСТОЛ"
 hud.update_minimap(map_size,[],objectives,Vector2(3800,3800),false,[])
 var updated:Dictionary=surface._course_record(p)
 ck(selected and updated.pos==objectives[1].pos and updated.terminal_caption=="РАДИОСТОЛ" and hud.tactical_map.tracked_main_index==1,"main selection overrides nearby side activity and follows moving stage pin")
 click(hud,objectives[2].pos)
 var side_ok:=hud.tracked_main_index==-1 and hud.tracked_side_index==0
 click(hud,objectives[0].pos)
 var main_ok:=hud.tracked_main_index==0 and hud.tracked_side_index==-1
 click(hud,objectives[0].pos)
 ck(side_ok and main_ok and hud.tracked_main_index==-1 and hud.tracked_side_index==-1,"mutually exclusive selection and repeat-click toggle")
 click(hud,objectives[1].pos)
 objectives[1].done=true
 hud.update_minimap(map_size,[],objectives,Vector2(3800,3800),false,[])
 var finished:=hud.tracked_main_index==-1
 click(hud,objectives[0].pos)
 hud.update_minimap(map_size,[],objectives,Vector2(3800,3800),true,[])
 ck(finished and hud.tracked_main_index==-1 and hud.tactical_map.tracked_main_index==-1,"clears completion and evacuation")
 surface.free();p.free();world.free()
 print("MAIN_ROUTE_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
