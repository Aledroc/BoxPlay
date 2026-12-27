extends Node
var failures:=0
func check(ok:bool,label:String)->void:
 print("BACKWEAR ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func capture(label:String)->void:
 if not "--capture" in OS.get_cmdline_user_args():return
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/backwear-"+label+".png")
func step(visual:Node2D,seconds:float)->void:
 for i in roundi(seconds*30.):visual._sync_visuals(1./30.)
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;add_child(w);w.set_process(false);w.set_physics_process(false);w.phase="station"
 var p:PlayerEntity=w.players[0]
 if p.airlift_active:p.finish_airlift()
 p.set_physics_process(false);p.velocity=Vector2.ZERO;p.skin_id="gijoe"
 for i in 12:
  var q:=w.landing_pos+Vector2.from_angle(i*TAU/12.)*420.
  if w.is_spawn_pos_walkable(q,16.):p.global_position=q;break
 w.camera.global_position=p.global_position+Vector2(0,-15)
 w.camera.zoom=Vector2.ONE*3.2;w.camera.force_update_scroll()
 var v:=p.visual_root
 v.set_process(false);p.facing_direction=Vector2.LEFT
 await get_tree().process_frame
 v._sync_visuals(0.)
 w.spawn_equipment_drop("prc25",p.global_position)
 step(v,.43)
 var pack:Node2D=v._backwear_board
 var fitting:bool=p.is_fitting_backwear() and pack.rig==v._body_rig and pack.bag.visible and not v._weapon_sprite.visible
 await capture("pack-mid")
 step(v,2.1)
 p.facing_direction=Vector2.UP;v._sync_visuals(.1)
 await capture("pack-done")
 check(fitting and not p.is_fitting_backwear() and pack.wear.visible and pack.wear.rendered_direction==6 and not pack.bag.visible and is_equal_approx(w.stratagem_controller.cooldown_multiplier,.7),"radio dressing on real rig, fitted turn and existing effect")
 p.facing_direction=Vector2.RIGHT
 p.skin_id="boxhead";v._sync_visuals(.1)
 pack=v._backwear_board
 w.spawn_equipment_drop("flak_m69",p.global_position)
 step(v,1.17)
 var vest:Node2D=v._backwear_board
 var second:bool=p.is_fitting_backwear() and vest.rig==v._body_rig and vest.leaves[0].visible and not pack.wear.visible
 await capture("vest-mid")
 step(v,1.54)
 await capture("vest-clasp")
 step(v,.66)
 await capture("vest-done")
 check(second and vest.garment.visible and not p.is_fitting_backwear() and not vest.loose.visible and is_equal_approx(float(p.get_meta("damage_taken_mult")), .75) and is_equal_approx(float(p.get_meta("speed_mult")),.9) and is_equal_approx(w.stratagem_controller.cooldown_multiplier,1.),"vest dressing replaces radio; closed fitted garment and original vest stats")
 w.spawn_equipment_drop("prc25",p.global_position)
 step(v,.5)
 p.die();v._sync_visuals(.01);await get_tree().process_frame
 p.resurrect(100.,p.global_position);v._sync_visuals(.1)
 var restored:Node2D=v._backwear_board
 check(not p.is_fitting_backwear() and restored.wear.visible and not p.has_meta("damage_taken_mult") and not p.has_meta("speed_mult") and is_equal_approx(w.stratagem_controller.cooldown_multiplier,.7),"death interrupts dressing; respawn restores retained radio without prior armor")
 print("BACKWEAR_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
