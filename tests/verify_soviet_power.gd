extends Node
## C-7 dual independent ABSTRACT checks: actual solo panel flow and GL site.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
var dst:=""
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;push_error("POWER "+label)
 else:print("POWER PASS "+label)
func _ready()->void:run.call_deferred()
func get_seed()->int:
 for i in range(1,80):
  var value:=SovietFaction.mark_seed(i,true)
  var summary:=MissionGenerator.generate_summary(value,8)
  for row in summary.stations:
   if row.objective.mode=="sov_power":return value
 return -1
func capture(name:String)->void:
 if DisplayServer.get_name()=="headless":return
 for i in 6:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png(dst+"/"+name+".png")
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://soviet-power")
 DirAccess.make_dir_recursive_absolute(dst)
 var seed_value:=get_seed()
 ck(seed_value>=0 and SovietFaction.operation_pool().size()==10 and MissionTypes.OBJECTIVES.all(func(task):return task.mode!="sov_power"),"one exclusive real C-7 catalog mode")
 if seed_value<0:get_tree().quit(1);return
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=seed_value;w.difficulty_index=8;add_child(w)
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var obj:SovietPowerObjective
 for task in w.objectives:
  if task is SovietPowerObjective:obj=task
  else:task.done=true
 ck(is_instance_valid(obj),"actual subclass created from operation")
 if not is_instance_valid(obj):get_tree().quit(1);return
 var site:Dictionary=w.plan.get("mission_sites",{}).get(obj.index,{})
 ck(not site.is_empty() and site.has("access_path") and site.stage_points.size()==2 and site.parts.any(func(part):return part.role=="power_control_hall"),"actual site with two bays and hall")
 ck(obj.points.size()==2 and obj.points[0].distance_to(obj.points[1])>=65.,"separate physical desks")
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 p.global_position=obj.zone;w._tick_station(0.)
 p.global_position=obj.points[0]
 ck(w._open_field_terminal(p),"open module A in real UI")
 var panel:Control=w._field_terminal
 if not is_instance_valid(panel) or not panel.visible:get_tree().quit(1);return
 ck(panel.puzzle.kind=="restore","module A distinct restore task")
 for i in 12:
  for n in 3:panel._restore_brush(i)
 panel.command("confirm")
 ck(obj.started[0] and obj.timers[0]>0. and not panel.visible,"A starts independently and menu closes")
 p.global_position=obj.points[1];p.input_locked=false
 ck(w._open_field_terminal(p) and panel.puzzle.kind=="timing","module B opens while A processes")
 for i in 2:
  panel._timing_position=(float(panel.puzzle.target[i])+1.)/5.;panel.command("confirm")
 ck(obj.started[0] and obj.started[1] and obj.timers[0]>0. and obj.timers[1]>0.,"two parallel timers")
 p.global_position=obj.zone
 obj.tick(12.)
 ck(obj.ready==[true,true] and obj.received==[false,false] and obj.field_terminal_offer().is_empty(),"processing away works, cannot sign without real receipts")
 var cam:=Camera2D.new();cam.position=Vector2(site.get("anchor",obj.zone))+Vector2(0,-45);cam.zoom=Vector2.ONE*1.02;add_child(cam);cam.make_current();cam.force_update_scroll()
 await capture("power_site")
 p.global_position=obj.points[0];obj.tick(.1)
 ck(obj.received[0] and not obj.received[1] and obj.field_terminal_offer().is_empty(),"first physical report only")
 p.global_position=obj.points[1];obj.tick(.1);p.global_position=obj.zone
 ck(obj.received==[true,true] and obj.field_terminal_offer().target==[0,1],"actual collected reports form final evidence")
 ck(w._open_field_terminal(p) and panel.puzzle.kind=="sov_power_receipt","actual native final panel")
 await capture("power_receipt")
 panel.command("confirm")
 ck(obj.done and not panel.visible,"completion only after both reports and final signature")
 print("SOV_POWER_RESULT checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
