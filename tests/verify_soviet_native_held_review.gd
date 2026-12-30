extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var dst:=""
func _ready()->void:run.call_deferred()
func capture(name:String)->void:
 for i in 6:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if not img or img.is_empty():push_error("missing candidate frame");return
 img.save_png(dst+"/"+name+".png")
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://native-held-preview")
 DirAccess.make_dir_recursive_absolute(dst)
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=SovietFaction.mark_seed(777,true);w.difficulty_index=7;add_child(w)
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.skin_id="leon";p.use_mouse_aim=false;p.set_physics_process(false)
 p.equip_weapon_by_id("m14")
 for i in p.weapons.size():
  if p.weapons[i].weapon_id=="m14":p.select_weapon_index(i);break
 var center:Vector2=p.global_position+Vector2(500.,0.)
 var jungle:JungleThickets=w.current_room.get_node_or_null("JungleThickets") as JungleThickets
 var score_best:=-10000
 for radius in [240.,320.,420.,570.,760.,950.]:
  for i in 24:
   var candidate:Vector2=p.global_position+Vector2.from_angle(float(i)*TAU/24.)*float(radius)
   var score:=0
   for offset in [Vector2(-135,0),Vector2(-81,0),Vector2(-27,0),Vector2(27,0),Vector2(81,0),Vector2(135,0),Vector2(-135,-25),Vector2(-81,-25),Vector2(-27,-25),Vector2(27,-25),Vector2(81,-25),Vector2(135,-25)]:
    if w.is_spawn_pos_walkable(candidate+offset):score+=1
    if is_instance_valid(jungle) and jungle.has_live_brush_near(jungle.to_local(candidate+offset),45.):score-=3
   if score>score_best:center=candidate;score_best=score
 for e in w.enemies():e.queue_free()
 # Hide only the debug-fixture contextual hint, never edit the gameplay UI.
 if is_instance_valid(jungle):
  jungle.set_process(false)
  if is_instance_valid(jungle._prompt):jungle._prompt.hide()
 p.global_position=center+Vector2(-135,0);p.facing_direction=Vector2(.707,.707)
 var roles:=["sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer"]
 var soldiers:Array[Node2D]=[]
 for i in roles.size():
  var soldier:=w.spawn_soviet(center+Vector2(-81.+54.*float(i),0.),roles[i])
  soldier.facing_direction=Vector2(.707,.707)
  soldier.set_physics_process(false)
  soldiers.append(soldier)
 var cam:=Camera2D.new();cam.position=center+Vector2(0,-20);cam.zoom=Vector2.ONE*3.2;add_child(cam);cam.make_current();cam.force_update_scroll()
 await capture("held_diag")
 p.facing_direction=Vector2.RIGHT
 for soldier in soldiers:
  soldier.set("facing_direction",Vector2.RIGHT)
  soldier.queue_redraw()
 await capture("held_side")
 var ids:Dictionary=preload("res://assets/factions/soviet/soviet_human_art.gd")._cache
 var hashes:Dictionary={}
 for role in roles:
  var key:String="native_"+role
  if not ids.has(key):push_error("candidate asset did not render "+role);get_tree().quit(1);return
  var atlas:AtlasTexture=ids[key]
  var asset_path:String=atlas.atlas.resource_path
  if not asset_path.begins_with("res://assets/factions/soviet/held_hd/"):push_error("unexpected native asset "+asset_path);get_tree().quit(1);return
  if hashes.has(asset_path):push_error("shared candidate asset "+asset_path);get_tree().quit(1);return
  hashes[asset_path]=true
 print("NATIVE_HELD_PASS actors=",soldiers.size()," unique_assets=",hashes.size()," clear_patch=",score_best," native_skin=",p.get_resolved_skin_id())
 get_tree().quit(0)
