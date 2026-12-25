extends Node
func _ready()->void:
 var scene:=preload("res://weapons/bullet.tscn")
 var expected:Dictionary={"pistol":"res://assets/sprites/weapons/bullet_projectile.svg","crossbow":"res://assets/sprites/weapons/bolt_projectile.svg"}
 var passed:=true
 for id in expected:
  var shot:=scene.instantiate() as BulletProjectile;shot.projectile_visual_id=id;add_child(shot)
  var art:=shot.get_node("Visual") as Sprite2D
  var ok:bool=art.texture.resource_path==expected[id] and art.scale.is_equal_approx(Vector2.ONE*(.105 if id=="crossbow" else .19))
  print("PROJECTILE ART ",id," ",art.texture.resource_path," ",art.scale," ",ok)
  passed=passed and ok;shot.queue_free()
 print("PASS distinct real projectile art" if passed else "FAIL projectile art")
 get_tree().quit(0 if passed else 1)
