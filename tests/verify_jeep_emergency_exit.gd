extends Node2D
# Real vehicle and native visual rigs. No enemy, weapon or projectile test.
const CAR=preload("res://entities/vehicles/jeep_m151.gd")
const HERO=preload("res://entities/player.tscn")
var errors:=0
var crew:Array[PlayerEntity]=[]
var out:=OS.get_environment("BL_EJECT_QA_OUT")
var frames:Array=[]
var exported:Dictionary={}
func ck(ok:bool,msg:String)->void:
 print("JEEP_EJECT ",msg," ok=",ok)
 if not ok:errors+=1
func _ready()->void:run.call_deferred()
func capture(label:String)->void:
 if out.is_empty():return
 var rows:Array=[]
 for p in crew:
  var rig:Node=p.visual_root.get("_body_rig")
  for key in rig.ORDER:
   var art:Sprite2D=rig.get_part(key)
   if not art.is_visible_in_tree() or not art.texture:continue
   var tid:=str(art.texture.get_instance_id())
   if not exported.has(tid):
    var im:=art.texture.get_image()
    if im.is_compressed():im.decompress()
    im.save_png(out+"/"+tid+".png");exported[tid]=true
   var tx:=art.global_transform
   var r:=art.get_rect()
   rows.append({"path":tid+".png","z":art.z_index+p.z_index,"order":rows.size(),"rect":[r.position.x,r.position.y,r.size.x,r.size.y],"x":[tx.x.x,tx.x.y],"y":[tx.y.x,tx.y.y],"origin":[tx.origin.x,tx.origin.y],"flip_h":art.flip_h,"flip_v":art.flip_v})
 frames.append({"id":label,"rows":rows})
func run()->void:
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 var car:=CAR.new();car.position=Vector2(220,180);add_child(car);car.set_physics_process(false)
 car.rotation=PI*.25;car._view.rotation=-car.rotation;car._art.drive(Vector2.from_angle(car.rotation),0.)
 for i in 4:
  var p:=HERO.instantiate() as PlayerEntity;p.player_index=i+1;p.skin_id=["gijoe","chief","deadpool","bond"][i];add_child(p);p.set_physics_process(false);p.global_position=car.global_position+Vector2(0,6*i)
  crew.append(p)
  ck(car.enter(p) and not p.visible,"actual seat "+str(i))
 await get_tree().physics_frame
 car.die()
 ck(car.is_dead and car.ejection_pending() and not car.is_queued_for_deletion() and car.riders.all(func(p):return p==null),"wreck waits after ejecting all seats")
 var distinct:Dictionary={}
 for p in crew:
  ck(p.jeep_eject_active and p.visible and p.input_locked and p.collision_layer!=0,"actual operative restored from cabin "+str(p.player_index))
  distinct[Vector2i(p.global_position)]=true
 ck(distinct.size()==4,"four different grounded landing positions")
 for phase in [.10,.42,.92]:
  for p in crew:
   p._advance_jeep_eject(phase);p.visual_root._sync_visuals(.035)
   var rig:Node=p.visual_root._body_rig
   var ok:bool=(p.jeep_eject_height>0. if phase<.84 else p.jeep_eject_height<.001) and rig.is_configured()
   for key in rig.ORDER:
    var art:Sprite2D=rig.get_part(key)
    ok=ok and art.visible and art.global_position.is_finite() and art.scale.is_equal_approx(rig._inv_art_density)
   ck(ok,"connected native parts "+p.skin_id+" phase "+str(phase))
  capture(str(phase))
 # Progress in the actual tween, then verify both animation and delayed
 # wreck lifecycle without examining or changing the game's blast.
 await get_tree().create_timer(.67).timeout
 ck(is_instance_valid(car) and car.ejection_pending(),"crew lands before wreck disappears")
 for p in crew:
  ck(not p.jeep_eject_active and not p.input_locked and p.visual_root.position.is_zero_approx() and p.z_index==0,"control and visual restored "+str(p.player_index))
 await get_tree().create_timer(.18).timeout
 ck(not is_instance_valid(car),"ordinary wreck path completes after the presentation")
 # Replica visual event must not keep seats hidden or replay a double exit.
 var fake:=CAR.new();fake.replica=true;fake.position=Vector2(400,200);add_child(fake);fake.set_physics_process(false)
 var q:=crew[0]
 if q.is_dead:q.reset_state(Vector2(400,200))
 q.global_position=fake.global_position;fake._seat(q,0)
 var event:=[{"slot":1,"origin":fake.global_position-Vector2(0,12),"point":fake.global_position+Vector2(55,0),"dir":Vector2.RIGHT}]
 fake.apply_emergency_exit_visual(event,self);fake.apply_emergency_exit_visual(event,self)
 ck(fake.ejection_pending() and q.jeep_eject_active and q.visible and fake.riders[0]==null,"replica releases seat once and starts same animation")
 q._finish_jeep_eject()
 fake.queue_free()
 if not out.is_empty():
  var f:=FileAccess.open(out+"/frames.json",FileAccess.WRITE);f.store_string(JSON.stringify(frames))
 print("JEEP_EJECT_RESULT failures=",errors)
 get_tree().quit(1 if errors else 0)
func _get_player_by_index(slot:int)->PlayerEntity:
 return crew[slot-1] if slot>0 and slot<=crew.size() else null
