extends Node
## Three bounded, actual virtual game scenes / phases. No weapon modeling.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;push_error("FACTION_GEAR "+label)
 else:print("FACTION_GEAR PASS "+label)
func _ready()->void:run.call_deferred()
func make_world(soviet:bool)->MissionWorld:
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=SovietFaction.mark_seed(777,soviet);w.difficulty_index=9;add_child(w)
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.set_physics_process(false)
 if p.airlift_active:p.finish_airlift()
 for enemy in w.enemies():enemy.queue_free()
 await get_tree().process_frame
 return w
func spawn(w:MissionWorld,id:String,at:Vector2)->CreatureBase:
 var c:=w.spawn_monster(at,id,0,false) as CreatureBase
 if is_instance_valid(c):c.set_physics_process(false)
 return c
func ground(w:MissionWorld)->Vector2:
 var base:=w._get_local_player().global_position
 for r in [80.,145.,215.,290.]:
  for n in 24:
   var p:=base+Vector2.from_angle(float(n)*TAU/24.)*float(r)
   if w.is_spawn_pos_walkable(p,14.):return p
 return base
func run()->void:
 var w:=await make_world(true)
 var pt:=ground(w)
 var m:=w.field_devices
 var p:=w._get_local_player()
 var rifle:=spawn(w,"sov_rifle",pt)
 var dog:=spawn(w,"sov_dog",pt)
 var tank:=spawn(w,"sov_tank",pt)
 var air:=spawn(w,"sov_air",pt)
 var id:int=m.deliver("field_lotus",pt,{})
 var r:Dictionary=m.devices[id];r.active=true
 for c in [rifle,dog,tank,air]:c.global_position=r.pos
 var hp:float=rifle.health
 m.scan_timer=0.;m.tick(.5)
 ck(rifle.has_status(DamageSystem.STATUS_STUN) and dog.has_status(DamageSystem.STATUS_STUN),"C-7 lotus controls infantry and dog")
 ck(not tank.has_status(DamageSystem.STATUS_STUN) and not air.has_status(DamageSystem.STATUS_STUN),"lotus excludes vehicles")
 ck(r.reserve==1 and rifle.health==hp,"lotus consumes two charges and no HP")
 m.scan_timer=0.;m.tick(.5);ck(r.reserve==1,"same characters cannot drain resource twice")
 m.devices.erase(id)
 # 2. Existing game effect remains finite for both fronts. In C-7
 # the audible marker never pulls human NPCs, only a brief final status.
 id=m.deliver("field_stasis",pt,{})
 r=m.devices[id];r.active=true;r.wire_first=true;r.activation_owner=p.player_index
 for c in [rifle,dog,tank,air]:c.global_position=r.pos
 var tank_hp:=tank.health
 hp=rifle.health
 m.scan_timer=0.;m.tick(.5)
 ck(rifle.has_status(DamageSystem.STATUS_SLOW) and dog.has_status(DamageSystem.STATUS_SLOW) and rifle.health<hp and r.reserve==10,"C-7 wire applies finite slow and HP")
 ck(tank.health==tank_hp and not tank.has_status(DamageSystem.STATUS_SLOW) and not air.has_status(DamageSystem.STATUS_SLOW),"wire excludes vehicles")
 hp=rifle.health;m.scan_timer=0.;m.tick(.5)
 ck(rifle.health==hp and r.reserve==10,"wire does not repeat on same actor")
 m.devices.erase(id)
 id=m.launch_signal_decoy(pt,p.player_index,1.)
 ck(id>0,"C-7 echo starts")
 r=m.devices[id]
 for c in [rifle,dog,tank,air]:c.global_position=r.pos
 m.tick(.5)
 ck(r.active and not rifle.has_meta("operation_lure_target") and not dog.has_meta("operation_lure_target"),"C-7 characters do not follow lure")
 hp=rifle.health;tank_hp=tank.health
 m.tick(20.)
 ck(not m.devices.has(id) and rifle.health<hp and dog.has_status(DamageSystem.STATUS_STUN),"C-7 final game burst")
 ck(tank.health==tank_hp and not air.has_status(DamageSystem.STATUS_STUN),"C-7 burst excludes vehicles")
 hp=rifle.health;m.tick(20.);ck(rifle.health==hp,"final effect exactly once")
 w.queue_free();await get_tree().process_frame;await get_tree().process_frame
 # 3. Original infected effect remains unchanged, including lure and final HP.
 w=await make_world(false);m=w.field_devices;pt=ground(w);p=w._get_local_player()
 var z:=spawn(w,"normal",pt) as ZombieEntity
 var heavy:=spawn(w,"tank",pt)
 id=m.deliver("field_lotus",pt,{})
 r=m.devices[id];r.active=true;z.global_position=r.pos;heavy.global_position=r.pos
 m.scan_timer=0.;m.tick(.5)
 ck(z.has_status(DamageSystem.STATUS_STUN) and not heavy.has_status(DamageSystem.STATUS_STUN) and r.reserve==2,"infected lotus unchanged")
 m.devices.erase(id)
 id=m.launch_signal_decoy(pt,p.player_index,1.)
 r=m.devices[id];z.global_position=r.pos
 m.tick(.5)
 ck(z.has_meta("operation_lure_target"),"infected echo still attracts ordinary infected")
 hp=z.health;m.tick(20.)
 ck(z.health<hp and not m.devices.has(id),"infected echo final effect unchanged")
 print("FACTION_GEAR_RESULT scenarios=3 checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
