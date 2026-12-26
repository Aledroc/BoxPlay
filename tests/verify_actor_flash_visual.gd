extends Node2D
## Compare the attached game flash and projectile origin with the actual
## rendered sprite. No damage or other gameplay parameters are changed.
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
 for id in WeaponData.get_all_ids():
  var weapon:=WeaponData.create_weapon_instance(id)
  if weapon and weapon.weapon_category!=WeaponData.CAT_GRENADE and weapon.projectile_scene and weapon.projectile_scene.resource_path=="res://weapons/bullet.tscn":actor.equip_weapon(weapon)
  elif weapon:weapon.free()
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
 for weapon in actor.weapons.duplicate():
  if not weapon.projectile_scene or weapon.projectile_scene.resource_path!="res://weapons/bullet.tscn":continue
  var name:String=weapon.weapon_id
  actor.select_weapon_index(actor.weapons.find(weapon))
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
   var expect_flash:bool=not weapon.is_silent and name!="crossbow"
   if expect_flash:assert(is_instance_valid(fx))
   var error:=fx.global_position.distance_to(expected) if is_instance_valid(fx) else 0.
   var expected_axis:=Vector2.from_angle(sprite.global_rotation+(PI if sprite.flip_h else 0.))
   var angle_error:=absf(wrapf(fx.global_rotation-expected_axis.angle(),-PI,PI)) if is_instance_valid(fx) else 0.
   samples+=1;max_error=maxf(max_error,error)
   var projectiles:=get_node("Projectiles").get_children()
   assert(not projectiles.is_empty())
   var shot_error:=0.
   for projectile in projectiles:shot_error=maxf(shot_error,projectile.global_position.distance_to(expected))
   var ok:=error<1.0 and angle_error<.1 and shot_error<1.0
   if not ok:failures+=1
   print("FLASH_ALIGN ",name," heading=",heading," flip=",sprite.flip_v," error=",error," angle_error=",angle_error," projectile_error=",shot_error," ok=",ok)
   if is_instance_valid(fx):fx.queue_free()
   for projectile in get_node("Projectiles").get_children():projectile.queue_free()
   await get_tree().process_frame
 print("FLASH_RESULT samples=",samples," failures=",failures," max_error=",max_error)
 get_tree().quit(0 if baseline or failures==0 else 1)
