extends Node2D
var failures:=0
var checks:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;push_error("SOV "+msg)
func _ready()->void:run.call_deferred()
func run()->void:
 var seed:=SovietFaction.mark_seed(777,true)
 ck(SovietFaction.from_seed(seed)==SovietFaction.SOVIET and SovietFaction.from_seed(777)==SovietFaction.INFECTED,"seed front")
 ck(MapNoise.dominant_for(seed)==MapNoise.dominant_for(777),"preserve biome")
 var catalog:=SovietFaction.operation_pool()
 ck(catalog.size()==10 and catalog.all(func(o):return str(o.id).begins_with("sov_")),"own operations")
 # Every regional panel keeps the actual puzzle payload, not a reskinned answer.
 for key in SovietFaction.TERMINAL_LABELS:
  var input:Dictionary={"key":key,"kind":"test","title":"ДЕЛЬТА-9 / ПРОВЕРКА","target":[1,2,3],"record":["ЛИСТ · ДЕЛЬТА-9"],"pos":Vector2(7,8)}
  var regional:=SovietFaction.regional_terminal_offer(input)
  ck(regional.title.begins_with("С-7 · ") and regional.target==input.target and regional.pos==input.pos and regional.kind==input.kind and regional.key==key and not str(regional.record[0]).contains("ДЕЛЬТА-9") and input.title.begins_with("ДЕЛЬТА-9"),"regional presentation "+key)
  var codec=preload("res://world/missions/field_terminal_wire.gd")
  var payload:Dictionary={"fto":{0:regional}}
  ck(codec.unpack_state(codec.pack_state(payload))==payload,"regional offer wire retains title and data "+key)
 var rng:=RandomNumberGenerator.new();rng.seed=22
 for level in [1,5,10]:
  for n in 10:
   var squad:=SovietFaction.squad(level,12,rng,"jungle")
   var cost:=0
   for id in squad:cost+=int(SovietFaction.ROSTER[id].cost)
   ck(not squad.is_empty() and cost<=12 and squad.size()<=5 and squad.all(func(id):return SovietFaction.allowed(id,level)),"bounded class pool")
 var patrol_roles:Dictionary={}
 for i in 24:
  var members:=SovietFaction.patrol_members(10,i,seed)
  ck(members.size() in [2,3] and members.all(func(id):return SovietFaction.allowed(id,10) and id not in ["sov_air","sov_tank"]),"bounded regional patrol")
  for id in members:patrol_roles[id]=true
 ck(patrol_roles.has("sov_scout") and patrol_roles.has("sov_guard") and patrol_roles.has("sov_officer"),"actual regional patrol role variety")
 var summary:=MissionGenerator.generate_summary(seed,8)
 ck(summary.faction=="soviet" and summary.region.contains("СЕВЕРНЫЙ"),"region summary")
 ck(summary.stations.all(func(st):return str(st.objective.id).begins_with("sov_")),"separate operation pool")
 var sm:=get_node("/root/SoundManager")
 ck(sm.get_sound_stream("Soviet.Dog.Bark.ogg")!=null,"real dog bark")
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=seed;w.difficulty_index=8;add_child(w)
 await get_tree().process_frame;await get_tree().physics_frame
 w.set_process(false);w._end_intro();w.phase="station"
 ck(w.plan.faction==summary.faction and w.plan.stations.size()==summary.stations.size(),"full mission agrees with summary")
 ck(w.plan.get("foot_trails",[]).size()>0 and w.current_room._groundcover_count>0,"approved terrain loaded in Soviet region")
 ck(is_instance_valid(w.current_room._wildlife) and w.current_room._wildlife.animals.size()>0,"decorative wildlife loaded")
 ck(w.spawn_director.virtual_squads.size()>0 and w.spawn_director.virtual_squads.all(func(sq):return sq.members.all(func(id):return SovietFaction.is_unit(id))),"real virtual patrols not infected")
 var regional_props:=w.current_room.get_node_or_null("NorthernFrontDressing")
 ck(regional_props!=null and regional_props.get_child_count()>0,"regional props")
 if is_instance_valid(regional_props):
  for prop in regional_props.get_children():
   if str(prop.name).begins_with("StationSign_"):
    var sign_mode:=str(prop.get_meta("soviet_site_mode",""))
    ck(str(prop.texture.resource_path).ends_with("/"+sign_mode+".svg") and prop.global_position.distance_to(Vector2(w.plan.stations[int(str(prop.name).get_slice("_",1))].pos))>=95.,"mode sign clear of objective")
 var p:=w._get_local_player();p.set_physics_process(false);p.spawn_invulnerability_timer=0.;p.lobby_invulnerable=false;p.health=p.max_health
 var site:=p.global_position
 var other:=w.spawn_monster(site+Vector2(350,0),"zombie",0) as SovietUnit
 ck(other!=null and other.role_id=="sov_rifle" and not other.is_emerging,"queued infected alias converted to human")
 if other:other.set_physics_process(false);other.queue_free()
 var dog:=w.spawn_soviet(site+Vector2(20,0),"sov_dog")
 dog.set_physics_process(false);dog.current_target=p
 var hp:=p.health;dog._release_game_action(20.)
 ck(p.health<hp,"light dog uses actual game damage")
 dog.queue_free()
 var rifle:=w.spawn_soviet(site+Vector2(85,0),"sov_rifle")
 rifle.set_physics_process(false);rifle.current_target=p;rifle._aim_dir=Vector2.LEFT
 var count:=w.projectiles.get_child_count()
 rifle._release_game_action(85.)
 ck(w.projectiles.get_child_count()>count and rifle.visual_root._attack_anim_timer>0.,"human releases actual projectile and pose")
 rifle.queue_free()
 var tank:=w.spawn_soviet(site+Vector2(120,0),"sov_tank");tank.set_physics_process(false)
 ck(tank.max_health>350. and tank.collision_shape.shape.radius>=25.,"heavy unit real HP and body")
 tank.take_damage(tank.max_health+1.);ck(tank.is_dead,"tank takes actual game damage")
 var air:=w.spawn_soviet(site,"sov_air");air.set_physics_process(false);air.current_target=p
 p.global_position=site;p.spawn_invulnerability_timer=0.;p.health=p.max_health
 air.tell_left=.05;hp=p.health;air._tick_air(.1)
 ck(air._air_released and p.health<hp,"telegraphed air pass confirmed")
 ck(w.enemies().all(func(e):return e is SovietUnit),"no infected living in Soviet mission")
 print("SOV_RESULT checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
