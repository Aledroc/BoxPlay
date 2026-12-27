extends Node
## A real solo operation must not wait for nonexistent squadmates, and
## the actual debrief/save must credit its evacuated trophy only once.
var step:=0
var begin:=0
var sd:Node
var original_xp:=0
var expected_xp:=0
var original_trophies:=0
var failures:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 sd=get_node("/root/SaveData")
 original_xp=sd.get_xp();original_trophies=sd.get_trophy_count("dogtag")
 get_tree().current_scene=null
 begin=Time.get_ticks_msec()
 call_deferred("start_solo")
func start_solo()->void:
 var gm:=get_node("/root/GameManager")
 gm.set_game_mode(GameManager.GameMode.SINGLE)
 gm.change_state(GameManager.State.INIT_WORLD)
 get_node("/root/NetworkManager").start_operation(3,1,{1:["pistol"]})
func check(ok:bool,label:String)->void:
 print("SOLO_REWARD ",label," ok=",ok)
 if not ok:failures+=1
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-begin>90000:push_error("solo reward timeout");get_tree().quit(1);return
 var scene:=get_tree().current_scene
 if step==0 and scene is MissionWorld:
  var mission:=scene as MissionWorld
  mission.set_process(false);mission.hazards.set_physics_process(false)
  mission.phase="station"
  var actor:=mission._get_local_player()
  actor.set_physics_process(false)
  for ms in mission.station_modifier_states:ms.mods=[];ms.state="hidden"
  # Controlled objective outcomes before the real extraction. Use actual
  # logic for side credit, random bonus, modifier and death penalty.
  mission.objectives[0].done=true
  mission.station_modifier_states[0].mods=[MissionModifiers.get_by_id("rice_fog")];mission.station_modifier_states[0].state="cleared"
  mission.side_jobs[0].done=true
  mission._mission_deaths=1
  var nm:=get_node("/root/NetworkManager")
  nm.operation_profiles[1]={"random":true}
  expected_xp=int(ProgressionData.calculate_mission_xp({"difficulty_index":mission.difficulty_index,"completed_objectives":1,"modifier_count":1,"side_bonus":mission.side_jobs[0].bonus_xp,"random_loadout":true,"deaths":1}).total_xp)
  mission.spawn_trophy("dogtag",actor.global_position,"qa_solo_pickup")
  mission._collect_nearest_trophy(actor)
  assert(actor.carried_trophies.dogtag==1)
  mission.run_score=1900
  var progress_before:int=sd.get_xp()
  check(not mission._award_legacy_world_score({"success":true},mission.run_score,19,1,"qa_mission",false) and sd.get_xp()==progress_before,"mission does not award legacy kill score as additional XP")
  mission.trigger_command_recall()
  mission.extraction_timer=.03;mission._tick_extraction(.05)
  check(mission.players.size()==1 and mission.extraction_state=="landed","actual solo helicopter landing")
  check(sd.get_trophy_count("dogtag")==original_trophies,"no trophy credit before boarding")
  actor.global_position=mission.extract_pos
  for i in 45:
   if mission.extraction_heli_touchdown():break
   mission._tick_extraction(.05)
  check(mission.extraction_heli_touchdown() and not mission._finished,"actual ground contact precedes reward")
  step=1
  mission._tick_extraction(.05)
  check(mission._finished and mission.extraction_timer>0.0,"single player departs immediately without artificial wait")
  mission._finish_mission(true) # Duplicate completion must not pay again.
  return
 if step==1 and scene is ScreenDebrief:
  var summary:Dictionary=scene.mission_summary
  check(bool(summary.get("success",false)) and summary.get("evacuated_slots",[])==[1] and int(summary.get("evacuation_squad_size",0))==1,"actual debrief shows one of one evacuated")
  check(scene.title_label.text.ends_with("1/1") and scene.score_label.text=="+%d XP"%expected_xp and scene._mission_dossier.find_child("Trophy_dogtag",true,false).text=="1","actual report displays evacuation, exact XP and real trophy")
  check(sd.get_trophy_count("dogtag")==original_trophies+1 and sd.get_xp()==original_xp+expected_xp and int(summary.xp_breakdown.random_bonus)>0 and int(summary.xp_breakdown.side_bonus)>0 and int(summary.xp_breakdown.death_penalty)>0,"exact objective, side, modifier, RANDOM and death penalty credited once")
  sd.load_data()
  check(sd.get_trophy_count("dogtag")==original_trophies+1 and sd.get_xp()==original_xp+expected_xp,"actual save reload")
  step=2
  if OS.get_cmdline_user_args().has("--capture"):
   for i in 12:await get_tree().process_frame
   await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/debrief-actual-solo.png")
  print("SOLO_REWARD_RESULT failures=",failures)
  get_tree().quit(0 if failures==0 else 1)
