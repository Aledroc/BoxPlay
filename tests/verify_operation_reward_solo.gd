extends Node
## A real solo operation must not wait for nonexistent squadmates, and
## the actual debrief/save must credit its evacuated trophy only once.
var step:=0
var begin:=0
var sd:Node
var original_xp:=0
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
  mission.spawn_trophy("dogtag",actor.global_position,"qa_solo_pickup")
  mission._collect_nearest_trophy(actor)
  assert(actor.carried_trophies.dogtag==1)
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
  return
 if step==1 and scene is ScreenDebrief:
  var summary:Dictionary=scene.mission_summary
  check(bool(summary.get("success",false)) and summary.get("evacuated_slots",[])==[1] and int(summary.get("evacuation_squad_size",0))==1,"actual debrief shows one of one evacuated")
  check(scene.title_label.text.ends_with("1/1"),"existing debrief title displays actual count")
  check(sd.get_trophy_count("dogtag")==original_trophies+1 and sd.get_xp()==original_xp,"only real extracted trophy; no objective XP")
  sd.load_data()
  check(sd.get_trophy_count("dogtag")==original_trophies+1 and sd.get_xp()==original_xp,"actual save reload")
  print("SOLO_REWARD_RESULT failures=",failures)
  step=2;get_tree().quit(0 if failures==0 else 1)
