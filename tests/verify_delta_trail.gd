extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:failures+=1;push_error("DELTA_TRAIL_FAIL "+label)
 else:print("DELTA_TRAIL_PASS "+label)
func _ready()->void:run.call_deferred()
func get_seed()->int:
 for i in range(1,80):
  var value:=FactionRegistry.mark_seed(i,VietnamFaction.ID)
  for row in MissionGenerator.generate_summary(value,8).stations:
   if row.objective.mode=="vn_trail":return value
 return -1
func solve_path(panel:Control)->void:
 var start:int=panel.puzzle.values[0];var goal:int=panel.puzzle.target[0]
 var queue:Array[int]=[start];var previous:Dictionary={start:-1}
 while not queue.is_empty():
  var at:int=queue.pop_front()
  if at==goal:break
  for next in [at-1,at+1,at-5,at+5]:
   if next<0 or next>=25 or absi(next%5-at%5)+absi(floori(next/5.)-floori(at/5.))!=1 or next in panel.puzzle.blocked or previous.has(next):continue
   previous[next]=at;queue.append(next)
 ck(previous.has(goal),"reachable marker paper puzzle")
 if not previous.has(goal):return
 var route:Array[int]=[];var at:=goal
 while at!=start:route.push_front(at);at=previous[at]
 for cell in route:panel._path_step(cell)
 panel.command("confirm")
func run()->void:
 var seed_value:=get_seed()
 ck(seed_value>=0 and VietnamFaction.operation_pool().size()==10,"exclusive Delta objective in actual catalogue")
 if seed_value<0:get_tree().quit(1);return
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=seed_value;w.difficulty_index=8;add_child(w)
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var obj:DeltaTrailObjective
 for task in w.objectives:
  if task is DeltaTrailObjective:obj=task
  else:task.done=true
 ck(is_instance_valid(obj),"actual unique game objective subclass")
 if not is_instance_valid(obj):get_tree().quit(1);return
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 p.global_position=obj.zone;w._tick_station(0.)
 ck(obj.points.size()==3 and obj.points[0].distance_to(obj.points[1])>=65. and obj.points[1].distance_to(obj.points[2])>=65.,"three separate real terrain markers")
 var kinds:=["path","timing","digits"]
 for i in 3:
  p.global_position=obj.points[i];p.input_locked=false
  ck(w._open_field_terminal(p),"open actual marker "+str(i+1))
  var panel:Control=w._field_terminal
  if not is_instance_valid(panel) or not panel.visible:get_tree().quit(1);return
  ck(panel.puzzle.kind==kinds[i],"distinct native paper puzzle")
  match i:
   0:solve_path(panel)
   1:
    for j in 2:panel._timing_position=(float(panel.puzzle.target[j])+1.)/5.;panel.command("confirm")
   2:
    for j in 4:
     panel.cursor=j
     for k in 10:
      if panel.puzzle.values[j]==panel.puzzle.target[j]:break
      panel.command("up")
    panel.command("confirm")
  ck(obj.started[i] and not panel.visible,"actual check begins and menu closes")
 p.global_position=obj.zone
 obj.tick(8.)
 ck(obj.ready==[true,true,true] and obj.received==[false,false,false] and obj.field_terminal_offer().is_empty(),"parallel processing away; no unearned final")
 for i in 3:
  p.global_position=obj.points[i];obj.tick(.1)
 ck(obj.received==[true,true,true],"three physical records")
 p.global_position=obj.zone;p.input_locked=false
 ck(w._open_field_terminal(p),"actual final field table")
 var panel:Control=w._field_terminal
 if not is_instance_valid(panel) or not panel.visible:get_tree().quit(1);return
 ck(panel.puzzle.kind=="stamps","final paper register")
 var scramble:Array=panel.puzzle.scramble.duplicate()
 for index in scramble:panel._stamp_press(int(index))
 ck(obj.done and not panel.visible,"real objective completion")
 print("DELTA_TRAIL_RESULT checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
