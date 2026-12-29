extends Node2D
# Direct fictional AI and in-game HP. No weapon, projectile or blast.
const CAR=preload("res://entities/vehicles/jeep_m151.gd")
const Z=preload("res://entities/zombie.tscn")
const HERO=preload("res://entities/player.tscn")
var errors:=0
func ck(ok:bool,msg:String)->void:
 print("JEEP_MELEE ",msg," ok=",ok)
 if not ok:errors+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var p:=HERO.instantiate() as PlayerEntity;add_child(p);p.set_physics_process(false)
 var car:=CAR.new();car.position=Vector2(220,180);add_child(car);car.set_physics_process(false);car.rotation=0.;car._view.rotation=0.
 var z:=Z.instantiate() as ZombieEntity;add_child(z);z.set_physics_process(false)
 p.global_position=car.global_position;ck(car.enter(p),"real occupied seat")
 z.global_position=car.global_position+Vector2(25,42)
 await get_tree().physics_frame
 z._find_nearest_target()
 var hp:=car.health;var ph:=p.health
 z._check_melee_attack()
 ck(z.current_target==car and z._draw_target==car and z.melee_draw_left>0. and is_equal_approx(car.health,hp),"chassis surface selected; no damage before swing")
 z._physics_process(.10);ck(is_equal_approx(car.health,hp),"windup must complete")
 z._physics_process(.10)
 ck(is_equal_approx(car.health,hp-z.attack_damage*.60) and is_equal_approx(p.health,ph) and z.attack_timer>0. and car._impact_flash>0.,"one timed impact damages only the occupied hull")
 var first:=car.health
 z._check_melee_attack()
 ck(z.melee_draw_left==0. and is_equal_approx(car.health,first),"no repeated damage from contact or cooldown")
 # Move the actual car out of reach while an attack is winding up.
 z.attack_timer=0.;z._check_melee_attack()
 ck(z._draw_target==car,"new timed attack at the door")
 car.global_position+=Vector2(180,0);car._sync_riders()
 z._physics_process(.10);z._physics_process(.10)
 ck(is_equal_approx(car.health,first) and z.melee_draw_left==0.,"departing vehicle cancels an out-of-range swing")
 # Different vehicle headings and a heavier infected still use the
 # same real hull surface and the same finite attack cycle.
 car.rotation=PI*.5;car._view.rotation=-car.rotation;car._sync_riders()
 z.apply_variant("brute");z.global_position=car.global_position+Vector2(42,-25)
 z.attack_timer=0.;z._find_nearest_target();z._check_melee_attack()
 ck(z._draw_target==car and z.melee_draw_left>0.,"brute reaches the rotated hull")
 z._physics_process(.10);z._physics_process(.10)
 ck(is_equal_approx(car.health,first-z.attack_damage*.85) and p.health==ph,"heavier zombie makes one stronger virtual hit")
 # Ordinary unmounted player prioritization stays unchanged.
 car.leave(p);p.global_position=Vector2(620,380);z.global_position=p.global_position+Vector2(25,0)
 await get_tree().physics_frame
 z._find_nearest_target();ck(z.current_target==p,"on-foot player remains normal target")
 # Parked, empty hull is not selected by attraction but an actual
 # obstruction can trigger the ordinary timed windup.
 car.rotation=0.;car._view.rotation=0.
 p.global_position=car.global_position+Vector2(0,-120)
 z.global_position=car.global_position+Vector2(0,39)
 z.attack_timer=0.;z.cancel_melee_draw();z._nudge_timer=0.;z.current_target=p
 z._update_navigation_path()
 var unobstructed_hp:=car.health
 for tick in 18:
  await get_tree().physics_frame
  if z.melee_draw_left>0.:break
  z._follow_path_and_move(.05)
 ck(z._draw_target==car and z.melee_draw_left>0. and is_equal_approx(car.health,unobstructed_hp),"blocked path starts a timed strike on an empty hull, no touch damage")
 z._physics_process(.10);z._physics_process(.10)
 ck(car.health<unobstructed_hp,"empty obstruction can be hit after the swing")
 # Snapshot health drop updates presentation for a visual replica only.
 var replica:=CAR.new();replica.replica=true;add_child(replica);replica.set_physics_process(false)
 replica.apply_replica(car.network_state(),self)
 ck(replica._impact_flash>0. and is_equal_approx(replica.health,car.health),"existing snapshot shows hull hit feedback on guest")
 print("JEEP_MELEE_RESULT failures=",errors)
 get_tree().quit(1 if errors else 0)
func _get_player_by_index(_slot:int)->PlayerEntity:return null
