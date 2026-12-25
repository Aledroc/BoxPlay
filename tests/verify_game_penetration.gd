extends Node2D
## Tests the existing fictional item data, actual spawned gameplay projectile
## and actual creature damage handler. These are digital balance categories.
var errs:=0
var baseline:=false
var actor:PlayerEntity
func check(ok:bool,msg:String)->void:
 print("PASS " if ok else "FAIL ",msg)
 if not ok:errs+=1
func _ready()->void:
 baseline=OS.get_cmdline_user_args().has("--baseline")
 actor=load("res://entities/player.tscn").instantiate() as PlayerEntity;add_child(actor);actor.set_physics_process(false)
 for kind in ["spitter","tank"]:
  var ratios:Array[float]=[]
  for id in ["m1911","m14","m21"]:
   var target:=load("res://entities/"+kind+".tscn").instantiate() as CreatureBase;add_child(target)
   target.global_position=Vector2(500.,300.);target.facing_direction=Vector2.LEFT;target.set_physics_process(false)
   var weapon:=WeaponData.create_weapon_instance(id);actor.equip_weapon(weapon);actor.select_weapon_index(actor.weapons.find(weapon))
   var shot:=launch(weapon)
   var before:=target.health
   shot._hit_limb="torso";shot._hit_part="torso";shot._hit_position=target.global_position;shot.direction=Vector2.RIGHT
   shot._apply_damage_to_target(target)
   ratios.append((before-target.health)/minf(before,weapon.damage))
   target.queue_free();actor.weapons.erase(weapon);weapon.queue_free();await get_tree().process_frame
  print("GAME_ARMOR ",kind," light/medium/heavy ratios=",ratios)
  if kind=="spitter":check(absf(ratios[0]-.25)<.001 and absf(ratios[1]-1.)<.001 and absf(ratios[2]-1.)<.001,"game Spitter armor resolves light versus higher classes")
  else:check(absf(ratios[0])<.001 and absf(ratios[1]-.25)<.001 and absf(ratios[2]-1.)<.001,"game Tank armor resolved exactly once")
 var support:=MissionWorld._make_weapon("m60");actor.equip_weapon(support);actor.select_weapon_index(actor.weapons.find(support))
 var shot:=launch(support);var expected:=int(WeaponData.get_weapon("m60").penetration)
 print("GAME_SUPPORT_CLASS ",shot.penetration," expected=",expected)
 check(shot.penetration==expected,"older support launcher preserves configured game penetration")
 shot.queue_free()
 print("GAME_PENETRATION_RESULT failures=",errs)
 get_tree().quit(0 if baseline or errs==0 else 1)
func launch(w:WeaponBase)->ProjectileBase:
 actor.global_position=Vector2(-1000.,-1000.);actor.current_aim_direction=Vector2.RIGHT;actor.facing_direction=Vector2.RIGHT
 actor.input_locked=false;w.cooldown_timer=0.;w.spread_angle=0.
 var old:Dictionary={}
 for n in get_children():
  if n is ProjectileBase:old[n.get_instance_id()]=true
 assert(actor.fire_active_weapon())
 for n in get_children():
  if n is ProjectileBase and not old.has(n.get_instance_id()):return n
 assert(false,"actual game shot did not spawn");return null
