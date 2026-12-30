extends Node2D
const UNIT:=preload("res://entities/soviet_unit.tscn")
const BULLET:=preload("res://weapons/bullet.tscn")
const PLAYER:=preload("res://entities/player.tscn")
var entities:Node2D
var projectiles:Node2D
var p:PlayerEntity
var sm:Node
var failures:=0
var checks:=0
var events:Array[String]=[]
func ck(ok:bool,label:String)->void:
 checks+=1
 print("SOV_GAME_CHECK ","PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func make_unit(id:String,at:Vector2)->SovietUnit:
 var u:=UNIT.instantiate() as SovietUnit
 u.role_id=id
 u.position=at
 entities.add_child(u)
 u.set_physics_process(false)
 return u
func run()->void:
 entities=Node2D.new();entities.name="Entities";add_child(entities)
 projectiles=Node2D.new();projectiles.name="Projectiles";add_child(projectiles)
 p=PLAYER.instantiate() as PlayerEntity;p.position=Vector2(100,100);p.use_mouse_aim=false
 entities.add_child(p);p.set_physics_process(false)
 if not p.is_in_group("players"):p.add_to_group("players")
 sm=get_node("/root/SoundManager");sm.sound_active=true;sm.sfx_volume=.8
 sm.sound_played.connect(func(id,_pos):events.append(str(id)))
 await get_tree().physics_frame
 # Game projectile collision: send three virtual damage classes through the existing scene.
 var tank:=make_unit("sov_tank",Vector2(230,100))
 var hit_counts:=[0,0]
 tank.armor_ricocheted.connect(func(_a,_p,_e,_d):hit_counts[0]+=1)
 tank.armor_glanced.connect(func(_a,_r,_f,_e):hit_counts[1]+=1)
 await get_tree().physics_frame
 for tier in [0,1,2]:
  var initial:float=tank.health
  events.clear()
  var b:=BULLET.instantiate() as BulletProjectile
  b.source_owner=p;b.direction=Vector2.RIGHT;b.penetration=tier;b.damage=40.;b.collision_mask=4;b.knockback_mult=0.;b.global_position=Vector2(130,100)
  var hits:=[0]
  b.hit_target.connect(func(target,_at):
   if target==tank:hits[0]+=1)
  projectiles.add_child(b)
  for n in 22:await get_tree().physics_frame
  var expected:float=[0.,10.,40.][tier]
  ck(hits[0]==1 and is_equal_approx(initial-tank.health,expected),"virtual projectile collided with tank, tier "+str(tier)+" HP delta "+str(initial-tank.health))
  ck(("Soviet.Tank.Hit1.ogg" if tier==0 else "Soviet.Tank.Hit2.ogg") in events,"dedicated virtual armor impact cue "+str(tier))
 ck(hit_counts==[1,1],"game armor signals emitted for blocked/glancing hits")
 ck(tank.visual_root._actor==tank and tank.health<tank.max_health,"real tank visual and health feedback")
 tank.queue_free();await get_tree().process_frame
 # Actual local action cues are checked by SoundManager's playback signal.
 var used:Dictionary={}
 for id in SovietFaction.IDS:
  var u:=make_unit(id,p.position+Vector2(20. if id=="sov_dog" else 60.,0))
  p.health=p.max_health;p.spawn_invulnerability_timer=0.;p.lobby_invulnerable=false
  u.current_target=p;u._aim_dir=Vector2.LEFT
  events.clear()
  if id=="sov_air":
   u._tick_air(.01);u.tell_left=.05;u._tick_air(.10)
  else:
   u._begin_tell();u._release_game_action(u.position.distance_to(p.position))
  var cue:= "Soviet.Air.Impact.ogg" if id=="sov_air" else ("Soviet.Dog.Bark.ogg" if id=="sov_dog" else u._shot_cue())
  if id=="sov_dog":
   for event in events:
    if event.begins_with("Soviet.Dog.Bark"):cue=event;break
  var clip:AudioStream=sm.get_sound_stream(cue)
  ck(clip!=null and clip.get_length()>.04 and cue in events,"actual "+id+" audio cue "+cue)
  if clip!=null:used[cue]=str(clip.resource_path);print("SOV_GAME_AUDIO ",id," ",clip.resource_path," ",clip.get_length()," all=",events)
  ck(u.visual_root._attack_anim_timer>0.,"action pose triggered "+id)
  if id!="sov_air":
   var phase:float=u.visual_root._phase
   u.velocity=Vector2(60,0)
   u.visual_root._process(.15)
   ck(not is_equal_approx(u.visual_root._phase,phase),"locomotion phase progresses "+id)
  u.queue_free()
  for ch in projectiles.get_children():ch.queue_free()
  for voice in sm._spatial_pool+sm._soviet_pool:voice.stop()
  await get_tree().process_frame
 ck(used.size()==8,"distinct imported action cues for all eight game roles")
 print("SOV_GAME_RESULT checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
