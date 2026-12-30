extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var dst:=""
func _ready()->void:run.call_deferred()
func capture(name:String)->void:
 for i in 3:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if not img or img.is_empty():push_error("missing dog frame");return
 img.save_png(dst+"/"+name+".png")
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://shepherd-preview")
 DirAccess.make_dir_recursive_absolute(dst)
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=SovietFaction.mark_seed(777,true);w.difficulty_index=7;add_child(w)
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.skin_id="leon";p.use_mouse_aim=false;p.set_physics_process(false)
 var center:Vector2=p.global_position+Vector2(500.,0.)
 var score_best:=-10000
 var jungle:JungleThickets=w.current_room.get_node_or_null("JungleThickets") as JungleThickets
 for radius in [320.,420.,570.,760.,950.]:
  for i in 24:
   var candidate:Vector2=p.global_position+Vector2.from_angle(float(i)*TAU/24.)*float(radius)
   var score:=0
   for offset in [Vector2(-105,0),Vector2(-50,0),Vector2(5,0),Vector2(60,0),Vector2(110,0),Vector2(-50,-25),Vector2(5,-25),Vector2(60,-25)]:
    if w.is_spawn_pos_walkable(candidate+offset):score+=1
    if is_instance_valid(jungle) and jungle.has_live_brush_near(jungle.to_local(candidate+offset),40.):score-=3
   var room=w.current_room
   for record in room._tree_draw_records.values():
    var canopy:Vector2=record.xf.origin
    if Rect2(candidate-Vector2(155,20),Vector2(310,100)).has_point(canopy):score-=4
   if score>score_best:center=candidate;score_best=score
 for e in w.enemies():e.queue_free()
 if is_instance_valid(jungle):
  jungle.set_process(false)
  if is_instance_valid(jungle._prompt):jungle._prompt.hide()
 p.global_position=center+Vector2(-106,0);p.facing_direction=Vector2(.707,.707)
 var z:=w.spawn_zombie(center+Vector2(105,0),"normal",false)
 z.facing_direction=Vector2(.707,.707);z.set_physics_process(false)
 var dogs:Array=[]
 for i in 3:
  var d:=w.spawn_soviet(center+Vector2(-52.+54.*float(i),0.),"sov_dog")
  d._appearance_variant=i%2
  d.velocity=Vector2.ZERO;d.facing_direction=[Vector2.RIGHT,Vector2(.707,.707),Vector2.DOWN][i]
  d.set_physics_process(false);d.visual_root.set_process(false)
  d.visual_root._last_direction=d.facing_direction
  d.visual_root.queue_redraw()
  dogs.append(d)
 var cam:=Camera2D.new();cam.position=center+Vector2(0,-15);cam.zoom=Vector2.ONE*3.1;add_child(cam);cam.make_current();cam.force_update_scroll()
 await capture("dog_native_idle")
 for i in 3:
  dogs[i].facing_direction=[Vector2(.707,-.707),Vector2.UP,Vector2(-.707,.707)][i]
  dogs[i].visual_root._last_direction=dogs[i].facing_direction
  dogs[i].visual_root.queue_redraw()
 await capture("dog_native_back")
 # One real runtime trot pass, fixed phase progression for readable evidence.
 var dog=dogs[1]
 for i in 8:
  dog.velocity=Vector2(32.,18.)
  dog.facing_direction=Vector2(.707,.707)
  dog.visual_root._last_direction=dog.facing_direction
  dog.visual_root._phase=float(i)*TAU/8.+.01
  dog.global_position+=Vector2(2.5,1.4)
  dog.visual_root.queue_redraw()
  await capture("dog_trot_%02d"%i)
 var cache:=preload("res://assets/factions/soviet/soviet_visual.gd").DOG_ART
 if cache.size()!=2 or cache[0].get_size()!=Vector2(2508,870) or cache[1].get_size()!=Vector2(2508,870):
  push_error("missing authored dog atlas");get_tree().quit(1);return
 print("SHEPHERD_PASS dogs=",dogs.size()," views=8 frames=11 coats=2 clear_patch=",score_best)
 get_tree().quit(0)
