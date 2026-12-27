extends Node2D
## Virtual-game health bookkeeping: bomber (including elite variant) must
## register reduced hits; do not make unrelated armored enemies vulnerable.
var failures:=0
func check(ok:bool,label:String)->void:
 print("BOMBER ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var b:=load("res://entities/bomber.tscn").instantiate() as BomberEntity
 add_child(b);b.set_physics_process(false)
 var hp:=b.health
 var info:=DamageSystem.make_hit(8.,0,DamageSystem.TYPE_BALLISTIC,null,DamageSystem.ZONE_BODY)
 var result:=b.take_damage_info(info)
 check(b.health<hp and result.final_damage>0. and not result.ricochet and b.armor_class==2,"ordinary bomber receives reduced hit, configured armor stays")
 b.apply_elite();hp=b.health
 result=b.take_damage_info(info)
 check(b.health<hp and result.final_damage>0. and b.armor_class==3,"elite bomber also receives reduced hit")
 var t:=load("res://entities/tank.tscn").instantiate() as TankEntity
 add_child(t);t.set_physics_process(false);hp=t.health
 result=t.take_damage_info(info)
 check(result.ricochet and t.health==hp,"tank's existing fictional armor rule is unchanged")
 print("BOMBER_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
