class_name VietnamUnit
extends CreatureBase
## Fictional environment-focused virtual NPC. Host owns all game states.
const Faction=preload("res://world/missions/vietnam_faction.gd")
const AUDIO=preload("res://scripts/audio/vietnam_audio.gd")
@export var role_id:String="vn_bamboo"
var score_value:=100
var _appearance_variant:=0
var current_target:Node2D
var target_clock:=0.
var action_clock:=.7
var warning_left:=0.
var warning_duration:=1.
var event_point:=Vector2.INF
var event_kind:=""
var _warning_visual:Node2D
var anchor_point:=Vector2.INF
var anchor_clock:=0.
var patrol:PackedVector2Array=PackedVector2Array()
var patrol_index:=0
var squad_id:=-1
var _replica_warning:=0.
var _replica_active:=false
var _replica_tree:=false
var _replica_buff:=false
var _replica_guard:=false
var role_buff_left:=0.
var guard_left:=0.
var role_clock:=2.
@onready var agent:NavigationAgent2D=get_node_or_null("NavigationAgent2D")
func _ready()->void:
 if not Faction.is_unit(role_id):role_id="vn_bamboo"
 monster_id=role_id
 var cfg:Dictionary=Faction.ROSTER[role_id]
 max_health=float(cfg.hp);speed=float(cfg.speed);score_value=int(cfg.cost)*60
 armor_class=1 if role_id=="vn_thunder" else 0
 head_armor_class=armor_class;_appearance_variant=clampi(int(get_meta("appearance_biome",1))-1,0,3)
 add_to_group("enemies");add_to_group("vietnam_units")
 var shape:=CircleShape2D.new();shape.radius=float(cfg.size);collision_shape.shape=shape
 super._ready()
 if is_instance_valid(visual_root) and visual_root.has_method("refresh_human_pose"):visual_root.refresh_human_pose()
 damaged.connect(_on_hurt)
func _on_hurt(amount:float,_attacker:Node)->void:
 if amount>0.:AUDIO.hurt(self)
 if role_id=="vn_thunder" and not get_meta("network_visual_puppet",false) and role_clock<=0. and health>0. and health<max_health*.55:
  guard_left=1.5;role_clock=7.5
func take_damage(amount:float,attacker:Node=null,knockback_force:Vector2=Vector2.ZERO,source_type:String="")->void:
 super.take_damage(amount*(.75 if guard_left>0. else 1.),attacker,knockback_force,source_type)
func apply_difficulty(diff:Dictionary)->void:
 var cfg:Dictionary=Faction.ROSTER[role_id]
 max_health=float(cfg.hp)*clampf(float(diff.get("hp_mult",1.)),1.,1.35);health=max_health
 speed=float(cfg.speed)*clampf(float(diff.get("speed_mult",1.)),1.,1.12)
 health_changed.emit(health,max_health)
func play_infected_reaction(_death:bool=false,_source:Vector2=Vector2.INF)->void:pass
func _update_facing_visual()->void:pass
func setup_faction_patrol(trail:PackedVector2Array,index:int,group:int)->void:
 patrol=trail;patrol_index=clampi(index,0,maxi(0,trail.size()-1));squad_id=group
func role_visual_active()->bool:
 return _replica_active if get_meta("network_visual_puppet",false) else warning_left>0.
func role_buff_active()->bool:return _replica_buff if get_meta("network_visual_puppet",false) else role_buff_left>0.
func role_guard_active()->bool:return _replica_guard if get_meta("network_visual_puppet",false) else guard_left>0.
func role_tree_active()->bool:
 return _replica_tree if get_meta("network_visual_puppet",false) else warning_left>0. and event_kind=="tree"
func warning_fraction()->float:
 return _replica_warning if get_meta("network_visual_puppet",false) else clampf(warning_left/maxf(.01,warning_duration),0.,1.)
func _find_target()->void:
 var best:=INF;current_target=null
 for actor in CreatureBase.get_cached_living_players(get_tree()):
  if not is_instance_valid(actor) or actor.is_dead:continue
  var dist:=global_position.distance_squared_to(actor.global_position)
  if dist<best:best=dist;current_target=actor
 if not patrol.is_empty() and best>580.*580.:current_target=null
 AUDIO.contact(self,current_target)
func _move_game(point:Vector2,delta:float)->void:
 var next:=point
 if is_instance_valid(agent) and CreatureBase.cached_navigation_iteration(agent.get_navigation_map())>0:
  if agent.target_position.distance_to(point)>28.:agent.target_position=point
  var candidate:=agent.get_next_path_position()
  if candidate.is_finite() and candidate.distance_to(global_position)>1.:next=candidate
 var direction:=global_position.direction_to(next)
 if direction.length_squared()>.01:facing_direction=direction
 velocity=velocity.move_toward(direction*speed*(1.15 if role_buff_left>0. else 1.)*(.65 if guard_left>0. else 1.)*limb_mobility_mult()*terrain_mobility_mult()*get_status_speed_mult(),650.*delta)
 move_and_slide()
func _environment_anchor()->Vector2:
 var world:=get_tree().current_scene as MissionWorld
 if not is_instance_valid(world) or not is_instance_valid(world.current_room):return Vector2.INF
 if not world.current_room.has_method("delta_game_anchor"):return Vector2.INF
 return world.current_room.delta_game_anchor(global_position)
func _begin_warning(kind:String,point:Vector2,duration:float)->void:
 event_kind=kind;event_point=point;warning_duration=duration;warning_left=duration
 if point.is_finite() and point.distance_to(global_position)>.2:facing_direction=global_position.direction_to(point)
 AUDIO.action(self,"gong" if kind=="gong" else ("tree" if kind=="tree" else ("trap" if kind=="trap" else "call")))
 if point.is_finite():
  var world:=get_tree().current_scene
  if is_instance_valid(world) and world.has_method("present_delta_warning"):_warning_visual=world.present_delta_warning(point,duration,kind)
func _cancel_warning_visual()->void:
 if not is_instance_valid(_warning_visual):return
 var world:=get_tree().current_scene
 if is_instance_valid(world) and world.has_method("cancel_delta_warning"):world.cancel_delta_warning(_warning_visual)
 _warning_visual=null
func _physics_process(delta:float)->void:
 if is_dead or get_meta("network_visual_puppet",false):return
 super._physics_process(delta)
 if is_dead:return
 if is_stunned():
  velocity=Vector2.ZERO;warning_left=0.;_cancel_warning_visual();return
 target_clock-=delta;action_clock=maxf(0.,action_clock-delta);anchor_clock-=delta
 role_clock=maxf(0.,role_clock-delta);role_buff_left=maxf(0.,role_buff_left-delta);guard_left=maxf(0.,guard_left-delta)
 if target_clock<=0. or (is_instance_valid(current_target) and bool(current_target.get("is_dead"))):
  target_clock=.36+float(get_instance_id()%5)*.045;_find_target()
 if warning_left>0.:
  velocity=Vector2.ZERO;warning_left=maxf(0.,warning_left-delta)
  if warning_left<=0.:
   _complete_game_event();action_clock=3.0
  return
 if not is_instance_valid(current_target):
  if not patrol.is_empty():
   if global_position.distance_to(patrol[patrol_index])<25.:patrol_index=posmod(patrol_index+1,patrol.size())
   _move_game(patrol[patrol_index],delta)
  else:velocity=Vector2.ZERO
  return
 var point:=current_target.global_position
 var distance:=global_position.distance_to(point)
 if role_id=="vn_gong":
  if distance>48.:_move_game(point,delta);return
  velocity=Vector2.ZERO
  if action_clock<=0.:_begin_warning("gong",global_position,1.35)
  return
 # Environment-first fictional game role. Only real scenery anchors from
 # the generated level are eligible and a visible warning precedes effects.
 if role_id in ["vn_shadow","vn_weaver"] and action_clock<=0. and not (has_lost_limb("arm_left") and has_lost_limb("arm_right")):
  if anchor_clock<=0.:
   anchor_clock=1.2;anchor_point=_environment_anchor()
  if anchor_point.is_finite():
   if global_position.distance_to(anchor_point)>24.:_move_game(anchor_point,delta);return
   if distance<=170.:
    velocity=Vector2.ZERO;_begin_warning("tree" if role_id=="vn_shadow" else "trap",anchor_point,1.10);return
 if role_id in ["vn_magpie","vn_elder"] and role_clock<=0. and distance<210.:
  velocity=Vector2.ZERO;role_clock=8.5;_begin_warning("support" if role_id=="vn_magpie" else "command",global_position,.8);return
 if distance>72.:_move_game(point,delta);return
 velocity=Vector2.ZERO
 if action_clock<=0. and not (has_lost_limb("arm_left") and has_lost_limb("arm_right")):
  _begin_warning("action",point,.62 if role_id!="vn_thunder" else .95)
func _complete_game_event()->void:
 _warning_visual=null
 if event_point.is_finite() and is_instance_valid(visual_root):visual_root._attack_anim_timer=.25
 # Bounded non-realistic game HP/status events; all use the visible warning.
 var center:=event_point
 if not center.is_finite():return
 if event_kind in ["support","command"]:
  var admitted:=0
  for ally in get_tree().get_nodes_in_group("vietnam_units"):
   if not ally is VietnamUnit or not is_instance_valid(ally) or ally==self or ally.is_dead or ally.get_meta("network_visual_puppet",false):continue
   if ally.global_position.distance_squared_to(center)>112.*112.:continue
   if event_kind=="support":ally.role_buff_left=maxf(ally.role_buff_left,3.)
   else:ally.action_clock=minf(ally.action_clock,.6)
   admitted+=1
   if admitted>=4:break
  event_kind="";event_point=Vector2.INF;return
 if event_kind=="trap":
  var world:=get_tree().current_scene as MissionWorld
  if is_instance_valid(world):world.spawn_delta_trap(center,self)
  event_kind="";event_point=Vector2.INF;return
 var radius:=50. if event_kind=="gong" else (36. if event_kind=="tree" else 30.)
 for actor in CreatureBase.get_cached_living_players(get_tree()):
  if not is_instance_valid(actor) or actor.is_dead or actor.global_position.distance_squared_to(center)>radius*radius:continue
  actor.take_damage(18. if event_kind=="gong" else 9.,self,Vector2.ZERO,"delta_game_event")
 AUDIO.action(self,"finish")
 if event_kind=="gong":
  var world:=get_tree().current_scene as MissionWorld
  if is_instance_valid(world):world.present_delta_burst(center)
  die()
 event_kind="";event_point=Vector2.INF
func apply_wire_pose(pose:Vector3i)->void:
 _replica_warning=float(pose.y&127)/127.
 _replica_active=(pose.y&127)>0
 _replica_tree=(pose.z&1)!=0
 _replica_buff=(pose.z&2)!=0;_replica_guard=(pose.z&4)!=0
 if is_instance_valid(visual_root):visual_root._attack_anim_timer=float(pose.x&127)*.01
 if (pose.y&128)!=0 and not is_dead:preload("res://effects/actor_burn.gd").attach(self,.45)
 else:
  var fire:=get_node_or_null("ActorBurn")
  if is_instance_valid(fire):fire.replica_left=0.
func apply_replica_death_visual(fresh_snapshot:bool=false)->void:
 if is_dead:return
 super.apply_replica_death_visual(fresh_snapshot)
 if is_instance_valid(visual_root):
  var end:float=visual_root.prepare_death_visual()
  if fresh_snapshot:visual_root.rotation=end
  else:create_tween().tween_property(visual_root,"rotation",end,.25)
func _play_death_animation()->void:
 _cancel_warning_visual()
 if not is_instance_valid(visual_root):queue_free();return
 var end:float=visual_root.prepare_death_visual()
 var t:=create_tween();t.tween_property(visual_root,"rotation",end,.25);t.tween_interval(1.0);t.tween_property(visual_root,"modulate:a",0.,.6);t.tween_callback(queue_free)
