extends Node2D
# Presentation workload only. No weapons, projectiles, AI or health changes.
const ACTOR:=preload("res://entities/zombie.tscn")
const COUNT:=200
var actors:Array[ZombieEntity]=[]
var failures:=0
func check(ok:bool,msg:String)->void:
 print("HIT_BURST ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 seed(163)
 var baseline:=OS.get_cmdline_user_args().has("--baseline")
 for i in COUNT:
  var actor:=ACTOR.instantiate() as ZombieEntity
  actor.position=Vector2(70+(i%20)*54,80+(i/20)*45)
  add_child(actor);actor.set_physics_process(false)
  actors.append(actor)
 await get_tree().process_frame
 var base_colors:Array[Color]=[]
 for actor in actors:base_colors.append(actor.visual_root.modulate)
 var samples:Array[float]=[]
 var peak_tweens:=0
 var max_splats:=0
 for frame in 24:
  var before:=Time.get_ticks_usec()
  for i in COUNT:
   var actor:=actors[i]
   for event in 6:
    actor._play_hit_effect()
    # Existing localized effect entry point, called as a visual event.
    actor._spawn_localized_blood(actor.global_position+Vector2(0,-15),Vector2.RIGHT,5.,false)
   var rig:Node=actor.visual_root.get("_body_rig")
   var state:Dictionary=rig.trauma.duplicate()
   state["forearm_left"]=64|((64+frame)<<8)|(1<<16)
   rig.apply_trauma(state,false,Vector2.RIGHT)
  samples.append(float(Time.get_ticks_usec()-before)/1000.)
  peak_tweens=maxi(peak_tweens,get_tree().get_processed_tweens().size())
  max_splats=maxi(max_splats,get_tree().get_node_count_in_group("active_blood_splats"))
  await get_tree().process_frame
 samples.sort()
 print("HIT_BURST_PROFILE baseline=",baseline," median_event_ms=",samples[samples.size()/2]," p95_event_ms=",samples[int(samples.size()*.95)]," tweens=",peak_tweens," splats=",max_splats)
 if baseline:get_tree().quit();return
 var batch:=get_node_or_null("HitFeedbackBatch")
 check(is_instance_valid(batch) and batch.active.size()==COUNT and peak_tweens<100,"one active flash per actor; only bounded unrelated stain tweens")
 check(max_splats<=18,"bounded actual burst artwork")
 await get_tree().create_timer(.45).timeout
 var restored:=true
 for i in COUNT:
  restored=restored and actors[i].visual_root.modulate.is_equal_approx(base_colors[i])
 check(restored and batch.active.is_empty() and not batch.is_processing(),"all colours return and batch sleeps after burst")
 var rig:Node=actors[0].visual_root.get("_body_rig")
 var art:Sprite2D=rig.get_part("forearm_left")
 var wound:Vector4=art.get_instance_shader_parameter("wound")
 check(wound.z==1. and absf(wound.y-87./255.)<.001,"latest wound retained without rebuilding unrelated parts")
 var state:Dictionary=rig.trauma.duplicate()
 state["jaw"]=1;state["burn"]=1
 rig.apply_trauma(state,false,Vector2.ZERO)
 rig._set_direction(2)
 var head:Sprite2D=rig.get_part("head")
 var wound_after:Vector4=art.get_instance_shader_parameter("wound")
 check(wound_after.z==1. and wound_after.w>=1. and float(head.get_instance_shader_parameter("jaw_cut"))==.01,"full burn and heading repaint retains wound plus jaw mask")
 actors[0]._play_hit_effect();actors[0]._kill_hit_flash_tween()
 check(actors[0].visual_root.modulate.is_equal_approx(base_colors[0]) and batch.active.is_empty(),"cancel restores original tint")
 var doomed:=actors[1]
 doomed._play_hit_effect();doomed.queue_free()
 await get_tree().create_timer(.25).timeout
 check(batch.active.is_empty(),"freed actor removed without stale tint or callback")
 print("HIT_BURST_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
