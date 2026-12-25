extends Node2D
## Only the position of the cosmetic flash is measured against the actual
## rendered game sprite. Projectile origins, game parameters and damage are
## deliberately not modified.
var baseline:=false
var actor:PlayerEntity
var samples:=0
var failures:=0
var max_error:=0.0
func _ready()->void:
 baseline="--baseline" in OS.get_cmdline_user_args()
 var container:=Node2D.new();container.name="Projectiles";add_child(container)
 actor=load("res://entities/player.tscn").instantiate()
 add_child(actor);actor.global_position=Vector2(350,290);actor.set_physics_process(false)
 actor.visual_root.character_skin="boxhead"
 actor.equip_weapon(MissionWorld._make_weapon("shotgun"))
 actor.equip_weapon(MissionWorld._make_weapon("uzi"))
 call_deferred("run")
func expected_point(sprite:Sprite2D)->Vector2:
 var img:=sprite.texture.get_image()
 if img.is_compressed():img.decompress()
 var rect:=img.get_used_rect()
 var edge:=rect.end.x
 var start:=maxi(rect.position.x,edge-maxi(2,roundi(rect.size.x*.02)))
 var sum:=0.0
 var count:=0
 for x in range(start,edge):
  for y in range(rect.position.y,rect.end.y):
   if img.get_pixel(x,y).a>=.45:sum+=y+.5;count+=1
 var uv:=Vector2(float(edge)/img.get_width(),(sum/count if count>0 else rect.get_center().y)/img.get_height())
 if sprite.flip_h:uv.x=1.-uv.x
 if sprite.flip_v:uv.y=1.-uv.y
 var drawn:=sprite.get_rect()
 return sprite.to_global(drawn.position+drawn.size*uv)
func run()->void:
 for name in ["pistol","shotgun","uzi"]:
  for i in actor.weapons.size():
   if actor.weapons[i].weapon_id==name:actor.select_weapon_index(i)
  for heading in 8:
   var dir:=Vector2.from_angle(heading*PI/4.)
   actor.facing_direction=dir;actor.current_aim_direction=dir;actor.confirmed_shot_pose=0.
   for i in 16:actor.visual_root._sync_visuals(.0167)
   var sprite:Sprite2D=actor.visual_root._weapon_sprite
   assert(sprite.visible and sprite.texture!=null)
   var expected:=expected_point(sprite)
   var prior:=get_children()
   actor.active_weapon.cooldown_timer=0.
   actor.active_weapon.is_reloading=false
   if actor.active_weapon.uses_magazines():actor.active_weapon.mag_ammo=actor.active_weapon.mag_size
   actor.active_weapon._last_fire_attempt_tick=-1
   assert(actor.fire_active_weapon())
   var fx:MuzzleFlashEffect=null
   for child in get_children():
    if child is MuzzleFlashEffect and not child in prior:fx=child;break
   assert(is_instance_valid(fx))
   var error:=fx.global_position.distance_to(expected)
   var expected_axis:=Vector2.from_angle(sprite.global_rotation+(PI if sprite.flip_h else 0.))
   var angle_error:=absf(wrapf(fx.global_rotation-expected_axis.angle(),-PI,PI))
   samples+=1;max_error=maxf(max_error,error)
   var ok:=error<1.0 and angle_error<.1
   if not ok:failures+=1
   print("FLASH_ALIGN ",name," heading=",heading," flip=",sprite.flip_v," error=",error," angle_error=",angle_error," ok=",ok)
   fx.queue_free()
   for projectile in get_node("Projectiles").get_children():projectile.queue_free()
   await get_tree().process_frame
 print("FLASH_RESULT samples=",samples," failures=",failures," max_error=",max_error)
 get_tree().quit(0 if baseline or failures==0 else 1)
