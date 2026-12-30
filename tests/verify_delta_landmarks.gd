extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failed:=false
var dest:String
var first_seed:=0
var first_layout:=[]
func _ready()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
 print("DELTA_LANDMARK ",msg," ok=",ok)
 if not ok:failed=true
func signature(plan:Dictionary)->Array:
 var a:Array=[]
 for mark in plan.get("delta_landmarks",[]):
  a.append([mark.theme,mark.center,mark.parts.map(func(p):return [p.role,p.pos]),mark.access_path])
 return a
func capture(w:MissionWorld,site:Dictionary,p:PlayerEntity)->void:
 p.global_position=site.center;w.camera.global_position=site.center;w.camera.zoom=Vector2(.94,.94);w.camera.reset_smoothing();w.camera.force_update_scroll()
 w._hud.set_insertion_hud_alpha(0.)
 for i in 12:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 ck(img!=null and not img.is_empty() and img.save_png(dest+"/"+str(site.theme)+".png")==OK,"real renderer "+str(site.theme))
func run()->void:
 dest=OS.get_environment("LANDMARK_OUTPUT")
 if dest.is_empty():dest="/tmp/delta-landmark-review"
 DirAccess.make_dir_recursive_absolute(dest)
 # Scenario 1: every regional habitat, one real mission at a time.
 var themes:Array[String]=["granary","bamboo","fishing","pottery"]
 for raw in [776,777,778,779]:
  var seed_value:=FactionRegistry.mark_seed(raw,VietnamFaction.ID)
  var w:=WORLD.instantiate() as MissionWorld
  w.mission_seed=seed_value;w.difficulty_index=2;add_child(w)
  for i in 8:await get_tree().process_frame
  w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
  var p:=w._get_local_player();p.set_physics_process(false)
  if p.airlift_active:p.finish_airlift()
  p.input_locked=false
  var marks:Array=w.plan.get("delta_landmarks",[])
  var theme:String=themes[posmod(raw,4)]
  print("LANDMARK_THEME ",theme," sites=",marks.size()," biome=",w.plan.biome)
  ck(marks.size()>0 and marks.size()<=2 and marks.all(func(m):return m.theme==theme and m.parts.size()>=3 and m.parts.size()<=4 and m.access_path.size()==3),"bounded distinct "+theme)
  if marks.is_empty():w.queue_free();await get_tree().process_frame;continue
  if first_seed==0:first_seed=seed_value;first_layout=signature(w.plan)
  var site:Dictionary=marks[0]
  for i in 45:
   if w.archive_relay_reachable(Vector2(site.access_path[0]),Vector2(site.center)):break
   await get_tree().physics_frame
  ck(w.archive_relay_reachable(Vector2(site.access_path[0]),Vector2(site.center)) and w.is_spawn_pos_walkable(site.center,0.),"walkable real approach "+theme)
  ck(site.parts.all(func(part):return not w.is_spawn_pos_walkable(Vector2(part.pos),0.)),"matching physical props "+theme)
  await capture(w,site,p)
  w.queue_free();await get_tree().process_frame;await get_tree().process_frame
 # Scenario 2: fixed seed reproduces the same geometry, no alternate front mutation.
 if first_seed!=0:ck(signature(MissionGenerator.generate(first_seed,2))==first_layout,"deterministic regional decoration")
 var plain:=MissionGenerator.generate(777,2)
 var sov:=MissionGenerator.generate(SovietFaction.mark_seed(777,true),2)
 ck(not plain.has("delta_landmarks") and not sov.has("delta_landmarks"),"other fronts exclude unique structures")
 # Scenario 3: no objective, reward, enemy pool or side catalogue changes.
 var sum:=MissionGenerator.generate_summary(first_seed,2) if first_seed!=0 else {}
 if first_seed!=0:
  var plan:=MissionGenerator.generate(first_seed,2)
  ck(sum.side_types==plan.side_types and sum.station_count==plan.station_count and plan.get("enemy_pool",[])==VietnamFaction.eligible(3),"same real operation and enemy catalogue, only native structures")
 print("DELTA_LANDMARK_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
