class_name SovietUnit
extends CreatureBase
## Experimental game AI. Uses only existing fictional gameplay abstractions.
signal faction_alarm(at:Vector2)
const Faction=preload("res://world/missions/soviet_faction.gd")
const BULLET_SCENE=preload("res://weapons/bullet.tscn")
@export var role_id:String="sov_rifle"
var score_value:=100
var attack_damage:=8.
var attack_range:=220.
var attack_interval:=1.6
var tell_duration:=.48
var tell_left:=0.
var attack_clock:=.7
var reload_left:=0.
var shots_left:=3
var squad_id:=-1
var patrol:PackedVector2Array=PackedVector2Array()
var patrol_index:=0
var current_target:Node2D
var target_clock:=0.
var _air_age:=0.
var _air_released:=false
var _alarm_sent:=false
var _aim_dir:=Vector2.RIGHT
var _appearance_variant:=0
# Fictional game roles: a run/rest rhythm, temporary brace and a team pace pulse.
var role_mode_left:=0.
var role_cooldown:=0.
var role_recovery_left:=0.
var role_buff_left:=0.
var _replica_role_active:=false
var _replica_role_buff:=false
@onready var agent:NavigationAgent2D=get_node_or_null("NavigationAgent2D")
func _ready()->void:
 if not Faction.is_unit(role_id):role_id="sov_rifle"
 monster_id=role_id
 var cfg:Dictionary=Faction.ROSTER[role_id]
 max_health=float(cfg.hp);speed=float(cfg.speed);attack_damage=float(cfg.damage)
 attack_range=float(cfg.range);attack_interval=float(cfg.delay);tell_duration=float(cfg.tell);armor_class=int(cfg.armor)
 head_armor_class=armor_class;score_value=int(cfg.cost)*60
 var habitat:=clampi(int(get_meta("appearance_biome",1)),1,4)
 _appearance_variant=posmod(habitat,2) if role_id=="sov_dog" else habitat-1
 add_to_group("enemies");add_to_group("soviet_units")
 if role_id=="sov_air":
  collision_layer=0;collision_mask=0;collision_shape.disabled=true;z_index=2
 else:
  var shape:=CircleShape2D.new();shape.radius=float(cfg.size);collision_shape.shape=shape
 super._ready()
 if is_instance_valid(visual_root) and visual_root.has_method("refresh_human_pose"):visual_root.refresh_human_pose()
 if role_id=="sov_guard":damaged.connect(_on_guard_damaged)
 if role_id=="sov_scout":role_cooldown=2.2+float(get_instance_id()%5)*.24
 if role_id=="sov_officer":role_cooldown=4.5+float(get_instance_id()%5)*.30
 if role_id=="sov_tank":
  armor_ricocheted.connect(_on_tank_ricochet)
  damaged.connect(_on_tank_damaged)
func role_visual_active()->bool:
 return _replica_role_active if get_meta("network_visual_puppet",false) else role_mode_left>0.
func role_visual_buff()->bool:
 return _replica_role_buff if get_meta("network_visual_puppet",false) else role_buff_left>0.
func _role_cue()->void:
 if role_id=="sov_officer":_cue("Stratagem.Radio.wav",.49)
 elif role_id=="sov_guard":_cue("Weapon.Reload.Start.wav",.28)
func _on_guard_damaged(amount:float,_attacker:Node)->void:
 if get_meta("network_visual_puppet",false) or role_cooldown>0. or health<=0. or amount<=0. or is_stunned():return
 role_mode_left=1.15;role_cooldown=7.5;tell_left=0.;_stop();_role_cue()
func take_damage(amount:float,attacker:Node=null,knockback_force:Vector2=Vector2.ZERO,_source_type:String="")->void:
 # Brief visible arcade protection, never invulnerability. A status stun
 # interrupts the stance. No reload, projectile or weapon data changes.
 if role_id=="sov_guard" and role_mode_left>0. and not is_stunned():amount*=.80
 super.take_damage(amount,attacker,knockback_force,_source_type)
func _role_mobility()->float:
 var mult:=1.12 if role_buff_left>0. else 1.
 if role_id=="sov_scout":
  if role_mode_left>0.:mult*=1.28
  elif role_recovery_left>0.:mult*=.74
 return mult
func _nearby_role_allies()->Array[SovietUnit]:
 var units:Array[SovietUnit]=[]
 for node in get_tree().get_nodes_in_group("soviet_units"):
  if node==self or not node is SovietUnit or node.is_dead or node.role_id in ["sov_air","sov_tank","sov_dog","sov_officer"]:continue
  if node.get_meta("network_visual_puppet",false) or node.global_position.distance_squared_to(global_position)>180.*180.:continue
  units.append(node)
 return units
func _try_officer_role()->bool:
 if role_id!="sov_officer" or role_cooldown>0. or role_mode_left>0.:return false
 if _nearby_role_allies().is_empty():role_cooldown=.85;return false
 role_mode_left=.85;role_cooldown=10.;_stop();_role_cue()
 return true
func _update_role_state(delta:float)->void:
 role_cooldown=maxf(0.,role_cooldown-delta)
 role_buff_left=maxf(0.,role_buff_left-delta)
 role_recovery_left=maxf(0.,role_recovery_left-delta)
 if is_stunned():
  role_mode_left=0.;return
 if role_mode_left<=0.:return
 role_mode_left=maxf(0.,role_mode_left-delta)
 if role_mode_left>0.:return
 if role_id=="sov_scout":role_recovery_left=.65
 elif role_id=="sov_officer":
  var allies:=_nearby_role_allies()
  for i in mini(3,allies.size()):
   allies[i].role_buff_left=maxf(allies[i].role_buff_left,3.8)
func _on_tank_ricochet(_attacker:Node,_pen:int,_armor:int,dir:Vector2)->void:
 if is_instance_valid(visual_root):visual_root.present_tank_impact(dir,true)
 _cue("Soviet.Tank.Hit1.ogg",.63)
func _on_tank_damaged(_amount:float,attacker:Node)->void:
 var d:=Vector2.UP
 if attacker is Node2D:d=global_position.direction_to(attacker.global_position)
 if is_instance_valid(visual_root):visual_root.present_tank_impact(d,false)
 _cue("Soviet.Tank.Hit2.ogg",.66)
func apply_difficulty(diff:Dictionary)->void:
 var cfg:Dictionary=Faction.ROSTER[role_id]
 var multiplier:=clampf(float(diff.get("hp_mult",1.)),1.,1.35)
 max_health=float(cfg.hp)*multiplier;health=max_health
 speed=float(cfg.speed)*clampf(float(diff.get("speed_mult",1.)),1.,1.12)
 attack_damage=float(cfg.damage)*clampf(float(diff.get("damage_mult",1.)),.7,1.3)
 health_changed.emit(health,max_health)
func supports_limb_damage()->bool:
 return role_id not in ["sov_tank","sov_air","sov_dog"] and super.supports_limb_damage()
func play_infected_reaction(_death:bool=false,_source:Vector2=Vector2.INF)->void:pass
func _update_facing_visual()->void:pass
func _spawn_blood_splat(force_dir:Vector2=Vector2.ZERO)->void:
 if role_id not in ["sov_tank","sov_air"]:super._spawn_blood_splat(force_dir)
func _spawn_blood_pool()->void:
 if role_id not in ["sov_tank","sov_air"]:super._spawn_blood_pool()
func setup_faction_patrol(trail:PackedVector2Array,index:int,group:int)->void:
 patrol=trail;patrol_index=clampi(index,0,maxi(0,trail.size()-1));squad_id=group
func _find_target()->void:
 var best:=INF
 current_target=null
 for actor in CreatureBase.get_cached_living_players(get_tree()):
  if not is_instance_valid(actor) or actor.is_dead:continue
  var dist:float=actor.global_position.distance_squared_to(global_position)
  if dist<best:
   best=dist;current_target=actor
 if role_id!="sov_air" and not patrol.is_empty() and best>580.*580.:current_target=null
 if is_instance_valid(agent) and is_instance_valid(current_target):agent.target_position=current_target.global_position
func _visual_attack()->void:
 if is_instance_valid(visual_root):visual_root._attack_anim_timer=.22
func _cue(id:String,gain:float=0.65)->void:
 var listener:=CreatureBase._action_sound_listener(self,global_position,650.)
 if not is_instance_valid(listener):return
 var sm:=get_node_or_null("/root/SoundManager")
 if is_instance_valid(sm):sm.play_sound_positional(id,listener.global_position,global_position,650.,gain)
func _shot_cue()->String:
 match role_id:
  "sov_scout":return "Soviet.Scout.Fire.ogg"
  "sov_radio":return "Soviet.Radio.Fire.ogg"
  "sov_guard":return "Soviet.Guard.Fire.ogg"
  "sov_officer":return "Soviet.Officer.Fire.ogg"
  "sov_tank":return "Soviet.Tank.Fire.ogg"
  _:return "Soviet.Rifle.Fire.ogg"
func _game_path_clear(point:Vector2)->bool:
 var q:=PhysicsRayQueryParameters2D.create(global_position,point,1,[get_rid()])
 return get_world_2d().direct_space_state.intersect_ray(q).is_empty()
func _move_toward_point(point:Vector2,delta:float)->void:
 var step:=point
 if is_instance_valid(agent) and NavigationServer2D.map_get_iteration_id(agent.get_navigation_map())>0:
  if agent.target_position.distance_to(point)>28.:agent.target_position=point
  var next:=agent.get_next_path_position()
  if next.is_finite() and next.distance_to(global_position)>1.:step=next
 var direction:=global_position.direction_to(step)
 if direction.length_squared()>.01:facing_direction=direction
 if role_id=="sov_scout" and role_cooldown<=0. and role_mode_left<=0. and role_recovery_left<=0. and direction.length_squared()>.01:
  role_mode_left=.85;role_cooldown=5.8
 velocity=velocity.move_toward(direction*speed*_role_mobility()*limb_mobility_mult()*terrain_mobility_mult()*get_status_speed_mult(),700.*delta)
 move_and_slide()
func _stop()->void:
 velocity=Vector2.ZERO
func _begin_tell()->void:
 tell_left=tell_duration
 if role_id=="sov_dog":_cue("Soviet.Dog.Bark.ogg",.7)
 elif role_id=="sov_radio" and not _alarm_sent:_cue("Stratagem.Radio.wav",.7)
func _physics_process(delta:float)->void:
 if is_dead or get_meta("network_visual_puppet",false):return
 super._physics_process(delta)
 if is_dead:return
 _update_role_state(delta)
 if role_id=="sov_air":
  _tick_air(delta);return
 if is_stunned():
  _stop();tell_left=0.;return
 if role_mode_left>0. and role_id in ["sov_guard","sov_officer"]:
  _stop();return
 target_clock-=delta
 if target_clock<=0. or (is_instance_valid(current_target) and bool(current_target.get("is_dead"))):
  target_clock=.32+float(get_instance_id()%5)*.045;_find_target()
 attack_clock=maxf(0.,attack_clock-delta)
 if reload_left>0.:
  reload_left=maxf(0.,reload_left-delta);_stop()
  if reload_left<=0.:shots_left=3
  return
 if not is_instance_valid(current_target):
  tell_left=0.
  if not patrol.is_empty():
   if global_position.distance_to(patrol[patrol_index])<25.:patrol_index=posmod(patrol_index+1,patrol.size())
   _move_toward_point(patrol[patrol_index],delta)
  else:_stop()
  return
 if tell_left<=0. and _try_officer_role():return
 var target_pos:=current_target.global_position
 var distance:=global_position.distance_to(target_pos)
 if tell_left>0.:
  _stop();tell_left=maxf(0.,tell_left-delta)
  if tell_left<=0.:
   _release_game_action(distance)
   attack_clock=attack_interval
  return
 if distance>attack_range*.86 or not _game_path_clear(target_pos):
  _move_toward_point(target_pos,delta);return
 _stop()
 if attack_clock<=0. and not (supports_limb_damage() and has_lost_limb("arm_left") and has_lost_limb("arm_right")):
  _aim_dir=global_position.direction_to(target_pos)
  if _aim_dir.length_squared()>.01:facing_direction=_aim_dir
  _begin_tell()
func _release_game_action(distance:float)->void:
 if not is_instance_valid(current_target) or current_target.is_dead:return
 if role_id=="sov_dog":
  if distance<=attack_range+8. and _game_path_clear(current_target.global_position):
   current_target.take_damage(attack_damage,self,Vector2.ZERO,"soviet_game")
   _visual_attack();_cue("Soviet.Dog.Action.ogg",.48)
  return
 if role_id=="sov_radio" and not _alarm_sent:
  _alarm_sent=true;faction_alarm.emit(global_position)
 if distance>attack_range+25.:return
 var world:Node=get_parent().get_parent() if is_instance_valid(get_parent()) else null
 var projectiles:Node=world.get_node_or_null("Projectiles") if is_instance_valid(world) else null
 if is_instance_valid(world) and "projectiles" in world:projectiles=world.projectiles
 if not is_instance_valid(projectiles):projectiles=get_parent()
 if not is_instance_valid(projectiles):return
 var shot:=BULLET_SCENE.instantiate() as ProjectileBase
 if not shot:return
 shot.source_owner=self;shot.direction=_aim_dir;shot.damage=attack_damage
 shot.collision_mask=3;shot.max_range=attack_range+28.;shot.lifetime=1.1;shot.localized_hits=false
 shot.knockback_mult=.1;shot.tracer_color=Color("#efc17d")
 projectiles.add_child(shot);shot.global_position=global_position+_aim_dir*(32. if role_id=="sov_tank" else 14.)
 _visual_attack();_cue(_shot_cue())
 if role_id!="sov_tank":
  shots_left-=1
  if shots_left<=0:
   reload_left=1.25 if role_id!="sov_guard" else 1.65
   _cue("Weapon.Reload.Start.wav",.38)
func _tick_air(delta:float)->void:
 _air_age+=delta
 if _air_age>13. or _air_released:
  if _air_released and is_instance_valid(visual_root) and visual_root._attack_anim_timer>0.:
   global_position+=facing_direction*speed*delta;return
  queue_free();return
 if not is_instance_valid(current_target) or bool(current_target.get("is_dead")):_find_target()
 if not is_instance_valid(current_target):return
 if tell_left>0.:
  _stop();tell_left=maxf(0.,tell_left-delta)
  if tell_left<=0.:
   for actor in CreatureBase.get_cached_living_players(get_tree()):
    if is_instance_valid(actor) and actor.global_position.distance_to(global_position)<attack_range:
     actor.take_damage(attack_damage,self,Vector2.ZERO,"soviet_game")
   _air_released=true;_visual_attack();visual_root._attack_anim_timer=.65;_cue("Soviet.Air.Impact.ogg",.82)
  return
 var p:=current_target.global_position
 if global_position.distance_to(p)<80.:
  tell_left=tell_duration;_cue("Soviet.Air.Pass.ogg",.68);_cue("Stratagem.Radio.wav",.63);return
 facing_direction=global_position.direction_to(p)
 global_position=global_position.move_toward(p,speed*delta)
func apply_wire_pose(pose:Vector3i)->void:
 # Host replication only: visual timer and sound, never guest damage.
 var previous:=tell_left
 tell_left=float(pose.y&127)/127.*tell_duration
 if (pose.y&128)!=0 and not is_dead:preload("res://effects/actor_burn.gd").attach(self,.45)
 else:
  var fire:=get_node_or_null("ActorBurn")
  if is_instance_valid(fire):fire.replica_left=0.
 reload_left=float(pose.z&127)/127.*1.65
 var before:float=visual_root._attack_anim_timer
 visual_root._attack_anim_timer=float(pose.x&127)*.01
 var prior_role:=_replica_role_active
 _replica_role_active=(pose.x&128)!=0
 _replica_role_buff=(pose.z&128)!=0
 if _replica_role_active and not prior_role:_role_cue()
 if previous<=0. and tell_left>0.:
  if role_id=="sov_dog":_cue("Soviet.Dog.Bark.ogg",.55)
  elif role_id=="sov_air":_cue("Soviet.Air.Pass.ogg",.68)
  elif role_id=="sov_radio" and not _alarm_sent:_cue("Stratagem.Radio.wav",.55)
 if before<.05 and (pose.x&127)>0:
  if role_id=="sov_air":_cue("Soviet.Air.Impact.ogg",.75)
  elif role_id=="sov_dog":_cue("Soviet.Dog.Action.ogg",.43)
  else:_cue(_shot_cue(),.67)
func apply_replica_death_visual(fresh_snapshot:bool=false)->void:
 if is_dead:return
 super.apply_replica_death_visual(fresh_snapshot)
 if is_instance_valid(visual_root) and is_dead:
  if fresh_snapshot:visual_root.rotation=.95 if role_id!="sov_tank" else .05
  else:create_tween().tween_property(visual_root,"rotation",.95 if role_id!="sov_tank" else .05,.25)
func _play_death_animation()->void:
 if not is_instance_valid(visual_root):queue_free();return
 if is_instance_valid(visual_root._body_rig):visual_root._body_rig.disable_hit_zones()
 var t:=create_tween()
 t.tween_property(visual_root,"rotation",.95 if role_id!="sov_tank" else .05,.25)
 t.tween_interval(1.0);t.tween_property(visual_root,"modulate:a",0.,.6)
 t.tween_callback(queue_free)
