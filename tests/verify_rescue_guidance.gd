extends Node
## Three real mission stages. Ordinary civilian follow and presentation;
## no enemy damage or combat actions are simulated.
var failures:=0
func check(ok:bool,msg:String)->void:
 print("RESCUE_GUIDANCE ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func shot(name:String)->void:
 if not "--capture" in OS.get_cmdline_user_args():return
 for i in 12:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/rescue-"+name+".png")
func run()->void:
 var seed:=-1
 for n in range(1,81):
  if MissionGenerator.generate_summary(n,2).stations.any(func(s):return str(s.objective.mode)=="rescue"):seed=n;break
 if seed<0:get_tree().quit(1);return
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=seed;w.difficulty_index=2;add_child(w);await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.set_physics_process(false)
 var task:MissionObjective
 for obj in w.objectives:
  if obj.mode=="rescue":task=obj;break
 if not task:get_tree().quit(1);return
 p.global_position=task.zone;w._tick_station(0.)
 var event:=InputEventKey.new();event.keycode=KEY_E;event.physical_keycode=KEY_E;event.pressed=true
 for i in 2:
  var option:=task.rescue_prep_offer(i)
  if option.is_empty():check(false,"real rescue prep offer");get_tree().quit(1);return
  p.global_position=Vector2(option.pos);w._input(event)
 var opened:bool=task.state.rescue_terminal_started
 for enemy in w.enemies():enemy.queue_free()
 await get_tree().process_frame
 p.global_position+=Vector2(120,120);task.tick(28.1)
 p.global_position=task.checkpoint;task.tick(.1)
 p.global_position=task.zone;task.tick(.5);w._update_rescue_prompt(p)
 var gate_hint:bool=w._rescue_prompt!=null and w._rescue_prompt.visible and w._rescue_prompt.text.contains("ОТКРЫТИЕ")
 task.tick(2.1)
 check(opened and gate_hint and task.state.cage_opened and task.state.prisoners.size()==int(task.params.count),"terminal, keys and cage have actual contextual stages")
 var a:Dictionary=task.state.prisoners[0];var b:Dictionary=task.state.prisoners[1]
 p.global_position=a.node.global_position;w._update_rescue_prompt(p);w._update_minimap(1.)
 w._update_station_markers()
 var surf:Control=w._hud.command_surface;surf.set_reveal(1.)
 w.camera.global_position=p.global_position+Vector2(0,-12);w.camera.reset_smoothing();w.camera.force_update_scroll();p.reset_physics_interpolation()
 print("RESCUE_FIXTURE seed=",seed," zone=",task.zone," actor=",p.global_position," total=",task.state.prisoners.size()," walkable=",w.rescue_point_walkable(p.global_position))
 var first:=w.rescue_guidance(task,p)
 var before:bool=w._rescue_prompt.visible and w._rescue_prompt.text.contains("[E]") and Vector2(first.target).distance_to(a.node.global_position)<1. and is_equal_approx(task.progress_ratio(),.4)
 await shot("waiting")
 var key:=InputEventKey.new();key.keycode=KEY_E;key.pressed=true;w._input(key)
 var next:=w.rescue_guidance(task,p)
 var switched:bool=int(a.owner)==p.player_index and not next.waiting.is_empty() and Vector2(next.target).distance_to(next.waiting[0].global_position)<1.
 for index in range(1,task.state.prisoners.size()):
  var record:Dictionary=task.state.prisoners[index]
  p.global_position=record.node.global_position;w._input(key)
 var escort:=w.rescue_guidance(task,p);w._update_minimap(1.);w._update_station_markers();w._update_rescue_prompt(p)
 w.camera.global_position=p.global_position+Vector2(0,-15);w.camera.reset_smoothing();w.camera.force_update_scroll();p.reset_physics_interpolation()
 await shot("escorting")
 print("RESCUE_STATE before=",before," switched=",switched," owned=",escort.owned.size()," count=",task.params.count," target=",escort.target)
 check(before and switched and int(b.owner)==p.player_index and escort.owned.size()==int(task.params.count) and Vector2(escort.target).is_equal_approx(w.extract_pos) and task.instruction().contains("спасено"),"E claims one at a time; direction advances from waiting survivor to reception")
 # Controlled arrival checks the original objective and receipt, not a
 # fake gameplay path. No claims are awarded before physical arrival.
 for item in task.state.prisoners:item.node.global_position=w.extract_pos
 p.global_position=w.extract_pos;task.tick(.1)
 var receipt:=w.rescue_guidance(task,p)
 var pending:bool=task.state.rescue_receipt_pending and int(task.state.rescued)==int(task.params.count) and not task.done and bool(receipt.receipt)
 var entered:=w._open_field_terminal(p)
 var panel:Control=w._field_terminal
 if entered:
  for i in panel.puzzle.target.size():panel._manifest_select(i,1)
  panel.command("confirm")
 task.tick(.1);w._update_rescue_prompt(p)
 check(pending and entered and task.done and not task.failed and not panel.visible and not w._rescue_prompt.visible,"arrival and receipt finish task, no stale survivor prompt")
 print("RESCUE_GUIDANCE_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
