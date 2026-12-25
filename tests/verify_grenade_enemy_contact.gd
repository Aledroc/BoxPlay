extends Node2D
## Real Godot body overlaps and terrain collision, using production infected
## scenes and the shared digital grenade projectile. No altered gameplay stats.
var baseline:=false
var elapsed:=0.0
var lanes:Array[Dictionary]=[]
func _ready()->void:
 baseline="--baseline" in OS.get_cmdline_user_args()
 var scene_ids:=["zombie","devil","tank"]
 for i in scene_ids.size():
  var y:=100.+float(i)*160.
  var enemy:CreatureBase=load("res://entities/"+scene_ids[i]+".tscn").instantiate()
  add_child(enemy);enemy.global_position=Vector2(95.,y);enemy.set_physics_process(false)
  # A real solid map obstacle, not a second enemy or a mock callback.
  var wall:=StaticBody2D.new();wall.collision_layer=1
  var shape:=CollisionShape2D.new();var rect:=RectangleShape2D.new();rect.size=Vector2(18,75);shape.shape=rect;wall.add_child(shape)
  add_child(wall);wall.global_position=Vector2(245,y)
  var grenade:GrenadeProjectile=load("res://weapons/grenade_projectile.tscn").instantiate()
  grenade.direction=Vector2.RIGHT;grenade.position=Vector2(25,y)
  add_child(grenade)
  lanes.append({"id":scene_ids[i],"grenade":grenade,"enemy":enemy,"passed":false,"wall":false,"max_x":25.0,"enemy_reversed":false})
func _physics_process(delta:float)->void:
 elapsed+=delta
 for lane in lanes:
  var g:GrenadeProjectile=lane.grenade
  if not is_instance_valid(g):continue
  lane.max_x=maxf(float(lane.max_x),g.global_position.x)
  if g.global_position.x<165. and g.velocity.x<0.:lane.enemy_reversed=true
  if g.global_position.x>145. and g.velocity.x>0.:lane.passed=true
  if g.global_position.x>205. and g.velocity.x<0.:lane.wall=true
 if elapsed<1.6:return
 var failures:=0
 for lane in lanes:
  var ok:bool=lane.passed and lane.wall and not lane.enemy_reversed
  if not ok:failures+=1
  print("GRENADE_CONTACT ",lane.id," passed=",lane.passed," terrain_bounce=",lane.wall," enemy_reversed=",lane.enemy_reversed," max_x=",lane.max_x," ok=",ok)
 print("GRENADE_CONTACT_RESULT failures=",failures)
 get_tree().quit(0 if baseline or failures==0 else 1)
