extends Node2D
# Real simulated obstacle collision, melee windup, and projectile traversal.
const Z=preload("res://entities/zombie.tscn")
const HERO=preload("res://entities/player.tscn")
const BULLET=preload("res://weapons/bullet.tscn")
var failures:=0
class TestTarget extends StaticBody2D:
	var hp:=100.
	func take_damage(amount:float,_owner:Node=null,_force:Vector2=Vector2.ZERO)->void:
		hp-=amount

func check(ok:bool,msg:String)->void:
	print("BARRICADE ",msg," ok=",ok)
	if not ok:failures+=1

func _ready()->void:run.call_deferred()

func run()->void:
	var wall:=TurretBase.new()
	wall.position=Vector2(300,300);add_child(wall);wall.setup("barricade_sandbags");wall.set_physics_process(false)
	var hero:=HERO.instantiate() as PlayerEntity
	hero.position=Vector2(251,460);add_child(hero);hero.set_physics_process(false)
	var z:=Z.instantiate() as ZombieEntity
	z.position=Vector2(251,258);add_child(z);z.set_physics_process(false)
	wall.hp=z.attack_damage*1.5
	var hp:=wall.hp
	await get_tree().physics_frame
	z._find_nearest_target()
	for i in 100:
		await get_tree().physics_frame
		if z.melee_draw_left>0.:break
		z._follow_path_and_move(.05)
	check(z._draw_target==wall and z.melee_draw_left>0. and wall.hp==hp,"at wall end, actual collision selects a timed swing")
	z._physics_process(.1)
	check(wall.hp==hp,"no touch damage before swing")
	z._physics_process(.1)
	check(is_equal_approx(wall.hp,hp-z.attack_damage),"first swing damages barricade")
	z.attack_timer=0.;z._nudge_timer=0.
	for i in 20:
		await get_tree().physics_frame
		if z.melee_draw_left>0.:break
		z._follow_path_and_move(.05)
	z._physics_process(.1);z._physics_process(.1)
	check(wall.is_destroyed,"second swing destroys weakened wall")
	z.queue_free();hero.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	var cover:=TurretBase.new()
	cover.position=Vector2(700,300);add_child(cover);cover.setup("barricade_sandbags");cover.set_physics_process(false)
	var target:=TestTarget.new()
	target.position=Vector2(700,380);add_child(target)
	var col:=CollisionShape2D.new();var shape:=RectangleShape2D.new();shape.size=Vector2(40,20);col.shape=shape;target.add_child(col)
	await get_tree().physics_frame
	var shot:=BULLET.instantiate() as BulletProjectile
	shot.position=Vector2(700,250);shot.direction=Vector2.DOWN;shot.damage=17.
	add_child(shot);shot.set_physics_process(false)
	var cover_hp:=cover.hp
	await get_tree().physics_frame
	shot._on_body_entered(cover)
	check(not shot.has_hit and cover.hp==cover_hp,"overlap callback ignores low cover")
	for i in 16:
		if not is_instance_valid(shot) or shot.has_hit:break
		shot._physics_process(.02)
	check(target.hp==83. and cover.hp==cover_hp and shot.has_hit,"actual swept projectile passes barricade and stops at next solid target")
	# Static non-barricade bodies must still block the same projectile.
	var solid:=TestTarget.new()
	solid.position=Vector2(780,300);add_child(solid)
	var c2:=CollisionShape2D.new();var s2:=RectangleShape2D.new();s2.size=Vector2(40,20);c2.shape=s2;solid.add_child(c2)
	await get_tree().physics_frame
	var second:=BULLET.instantiate() as BulletProjectile
	second.position=Vector2(780,250);second.direction=Vector2.DOWN;second.damage=17.
	add_child(second);second.set_physics_process(false)
	for i in 10:
		if second.has_hit:break
		second._physics_process(.02)
	check(second.has_hit and solid.hp==83.,"ordinary solid collision retained")
	print("BARRICADE_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
