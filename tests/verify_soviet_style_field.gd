extends Node2D
const WORLD:=preload("res://world/missions/mission_world.tscn")
var dst:=""
var w:MissionWorld
var units:Array[SovietUnit]=[]
var native:PlayerEntity
func _ready()->void:run.call_deferred()
func frame(name:String)->void:
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if not img or img.is_empty():push_error("FIELD_STYLE missing frame");return
 img.save_png(dst+"/"+name+".png")
func run()->void:
 dst=OS.get_environment("BL_SOV_VISUAL_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://soviet-style-field")
 DirAccess.make_dir_recursive_absolute(dst)
 get_node("/root/Settings").player_skin="leon"
 w=WORLD.instantiate() as MissionWorld
 w.mission_seed=SovietFaction.mark_seed(777,true)
 w.difficulty_index=7
 add_child(w)
 for n in 10:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 native=w._get_local_player()
 native.set_physics_process(false);native.use_mouse_aim=false;native.skin_id="leon"
 var center:=native.global_position
 for e in w.enemies():e.queue_free()
 native.global_position=center+Vector2(0,20)
 native.facing_direction=Vector2(.707,.707)
 var ids:=["sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer"]
 for i in ids.size():
  var u:=w.spawn_soviet(center+Vector2(-88.+float(i)*44.,-26.),ids[i])
  u.set_physics_process(false);u.facing_direction=Vector2(.707,.707);units.append(u)
 w.camera.position_smoothing_enabled=false
 w.camera.offset=Vector2.ZERO
 w.camera.global_position=center+Vector2(0,-17)
 w.camera.zoom=Vector2.ONE*2.3
 w.camera.reset_smoothing()
 for n in 8:await get_tree().process_frame
 await frame("field_diag")
 for u in units:u.facing_direction=Vector2.RIGHT
 native.facing_direction=Vector2.RIGHT
 for n in 6:await get_tree().process_frame
 await frame("field_side")
 for u in units:u.facing_direction=Vector2(.707,.707);u.velocity=Vector2(50,50)
 native.facing_direction=Vector2(.707,.707)
 for n in 24:await frame("field_walk_%03d"%n)
 print("SOV_FIELD_PREVIEW_PASS")
 get_tree().quit()
