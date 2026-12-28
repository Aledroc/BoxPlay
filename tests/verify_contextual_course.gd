extends Node
## Three real HUD route scenarios: local arrival/departure, deliberate
## selection and carrying, then main task/evacuation priorities.
var failures:=0
var world:MissionWorld
var actor:PlayerEntity
func check(ok:bool,label:String)->void:
 print("CONTEXT_COURSE ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func refresh()->Dictionary:
 world._refresh_side_intel();world._update_minimap(1.);world._update_dispatch_prompt(actor);world._markers.queue_redraw()
 world.camera.global_position=actor.global_position;world.camera.reset_smoothing();world.camera.force_update_scroll()
 actor.reset_physics_interpolation()
 for i in 12:await get_tree().process_frame
 return world._hud.command_surface._last_layout.duplicate()
func run()->void:
 world=load("res://world/missions/mission_world.tscn").instantiate()
 world.mission_seed=431;world.difficulty_index=10;add_child(world)
 await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
 world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station";world.station_index=0
 actor=world._get_local_player();actor.set_physics_process(false)
 var hud=world._hud
 hud.set_insertion_hud_alpha(1.);hud.command_surface.set_reveal(1.)
 var surf:Control=hud.command_surface
 var index:=-1
 for i in world.side_jobs.size():
  if world.side_jobs[i].id=="side_medical_camp":index=i;break
 if index<0:check(false,"generated ward");get_tree().quit(1);return
 var job=world.side_jobs[index]
 actor.global_position=job.search_position(0)+Vector2(12,18)
 var nearby:=await refresh()
 var row:Dictionary=surf._nearby_optional(actor)
 var reached:bool=int(nearby.get("navigation_side_index",-1))==index and nearby.has("side_brief") and int(nearby.navigation_distance)==roundi(actor.global_position.distance_to(Vector2(row.pos))) and hud.tracked_side_index==-1
 if "--capture" in OS.get_cmdline_user_args():
  await get_tree().create_timer(.3).timeout;await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("/tmp/bl-contextual-course/capture.png")
 actor.global_position=world.landing_pos
 var away:=await refresh()
 check(reached and int(away.get("navigation_side_index",-1))==-1 and hud.tracked_side_index==-1,"unselected local brief and course agree; leaving restores main route")
 var other:=(index+1)%world.side_jobs.size()
 actor.global_position=job.search_position(0)+Vector2(12,18)
 hud.set_tracked_side(other)
 var manual:=await refresh()
 hud.set_tracked_side(-1)
 actor.carrying_cargo=true
 var carrying:bool=surf._course_optional(actor).is_empty()
 actor.carrying_cargo=false
 check(int(manual.get("navigation_side_index",-1))==other and carrying and hud.tracked_side_index==-1,"manual selection and existing cargo route take precedence")
 actor.global_position=world.objectives[0].zone
 var main:=await refresh()
 actor.global_position=job.search_position(0)+Vector2(12,18)
 world.phase="extraction";world.extraction_state="idle"
 var evacuation:=await refresh()
 hud.set_tracked_side(index)
 world.extraction_state="holding"
 var active:=await refresh()
 check(int(main.get("navigation_side_index",-1))==-1 and int(evacuation.get("navigation_side_index",-1))==-1 and int(active.get("navigation_side_index",-1))==-1 and hud.tracked_side_index==-1,"main site and extraction stay primary, active evac clears manual selection")
 print("CONTEXT_COURSE_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
