extends Node2D
const SCENE=preload("res://entities/soviet_unit.tscn")
const BULLET=preload("res://weapons/bullet.tscn")
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
 checks+=1
 if ok:print("SOV_BODY PASS ",label)
 else:failures+=1;push_error("SOV_BODY FAIL "+label)
func spawn(id:String,at:Vector2)->SovietUnit:
 var z:=SCENE.instantiate() as SovietUnit
 z.role_id=id
 z.position=at;add_child(z);z.set_physics_process(false)
 z.max_health=300.;z.health=300.
 z.facing_direction=Vector2.DOWN;z.visual_root._last_direction=Vector2.DOWN;z.visual_root.refresh_human_pose()
 return z
func _ready()->void:
 var origin:=Vector2(200,150);var target:=Vector2(400,180)
 var aim:=PlayerEntity.game_cursor_direction(origin,Vector2.RIGHT,target)
 ck((origin+aim*origin.distance_to(target)).distance_to(target)<.01,"virtual cursor and drawn origin agree")
 for id in ["sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer"]:
  var z:=spawn(id,Vector2(200,180))
  await get_tree().physics_frame
  var rig=z.visual_root._body_rig
  ck(z.supports_limb_damage() and rig._zones.size()==12,id+" real segmented game hit zones")
  for key in ["head","torso","forearm_left","foot_right"]:
   var art:Sprite2D=rig.get_part(key)
   var zone:LimbHitZone=rig._zones[key]
   ck(art.is_visible_in_tree() and zone.contains_world_point(art.global_position),id+" exact visible "+key)
  var head:Sprite2D=rig.get_part("head")
  var start:=head.global_position-Vector2(90,0)
  var b:=BULLET.instantiate() as BulletProjectile
  b.damage=12.;b.penetration=3;b.collision_mask=4;b.direction=Vector2.RIGHT
  add_child(b);b.global_position=start
  for i in 12:await get_tree().physics_frame
  ck(z.health<300. and z.trauma_state.has("head@cells"),id+" actual virtual shot meets raised head")
  if is_instance_valid(b):b.queue_free()
  var part:Sprite2D=rig.get_part("forearm_left")
  var point:=part.global_position
  z.take_localized_damage(12.,null,Vector2.ZERO,"arm_left",point,Vector2.RIGHT,"bullet",true,"forearm_left")
  var first:int=z.trauma_state.get("forearm_left@cells",0)
  z.take_localized_damage(12.,null,Vector2.ZERO,"arm_left",point,Vector2.RIGHT,"bullet",true,"forearm_left")
  ck(first!=0 and (int(z.trauma_state.get("forearm_left@cells",0))&first)==first and (int(z.trauma_state.get("forearm_left@cells",0))>>16)>0,id+" persistent wound")
  z.take_localized_damage(90.,null,Vector2.ZERO,"arm_left",point,Vector2.RIGHT,"bullet",true,"forearm_left")
  ck(z.has_lost_limb("arm_left") and not rig.get_part("upper_arm_left").visible and not rig._zones["forearm_left"]._enabled,id+" detached branch and absent hit zone")
  ck(get_tree().get_node_count_in_group("detached_limbs")>0,id+" detached art node")
  var leg:Sprite2D=rig.get_part("thigh_right")
  z.take_localized_damage(100.,null,Vector2.ZERO,"leg_right",leg.global_position,Vector2.RIGHT,"bullet",true,"thigh_right")
  ck(z.has_lost_limb("leg_right") and not rig.get_part("foot_right").visible and z.is_crawling() and z.limb_mobility_mult()<.5,id+" leg loss and slow crawl")
  z.visual_root.refresh_human_pose()
  var torso:Sprite2D=rig.get_part("torso")
  var fireball:=load("res://weapons/fireball_projectile.tscn").instantiate() as FireballProjectile
  fireball.scorches_vegetation=true;fireball.localized_hits=true;fireball.damage=2.;fireball.penetration=3
  fireball.collision_mask=4;fireball.speed=320.;fireball.direction=Vector2.RIGHT
  add_child(fireball);fireball.global_position=torso.global_position-Vector2(45.,0.)
  for frame in 12:await get_tree().physics_frame
  ck(z.is_burning(),id+" actual virtual flame reaches visible body")
  if is_instance_valid(fireball):fireball.queue_free()
  z._update_statuses(.35)
  var fire:=z.get_node_or_null("ActorBurn")
  ck(is_instance_valid(fire) and int(z.trauma_state.get("burn",0))>=1,id+" persistent burning art")
  if is_instance_valid(fire):
   fire.show_moment(.7)
   ck(fire._anchors.size()>=2 and fire._jets.size()>=2,id+" attached visible body flames")
  ck(get_tree().get_node_count_in_group("blood_streams")>0,id+" bounded blood stream")
  z.queue_free()
  await get_tree().process_frame
  for effect in get_tree().get_nodes_in_group("detached_limbs"):effect.queue_free()
  for effect in get_tree().get_nodes_in_group("blood_streams"):effect.queue_free()
  await get_tree().process_frame
 var dog:=spawn("sov_dog",Vector2(300,180))
 dog.apply_status(DamageSystem.STATUS_BURN,3.)
 var dog_burn=dog.get_node_or_null("ActorBurn")
 ck(not dog.supports_limb_damage() and dog_burn!=null and dog_burn._cheap.size.x>=50.,"dog full-body fire, independent atlas")
 var tank:=spawn("sov_tank",Vector2(500,180))
 ck(not tank.supports_limb_damage() and tank.visual_root._body_rig==null,"vehicle separate non-human hit policy")
 print("SOV_BODY_RESULT checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
