extends Node
## Game-role behavior only. Real actors, no new weapons, no real-world model.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;push_error("ROLE "+label)
 else:print("ROLE PASS "+label)
func _ready()->void:run.call_deferred()
func make(w:MissionWorld,id:String,at:Vector2)->SovietUnit:
 var u:=w.spawn_soviet(at,id)
 u.set_physics_process(false)
 return u
func run()->void:
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=SovietFaction.mark_seed(777,true);w.difficulty_index=9;add_child(w)
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.set_physics_process(false)
 if p.airlift_active:p.finish_airlift()
 for e in w.enemies():e.queue_free()
 await get_tree().process_frame
 var pt:=p.global_position+Vector2(120.,0.)
 for n in 24:
  var cp:=p.global_position+Vector2.from_angle(float(n)*TAU/24.)*145.
  if w.is_spawn_pos_walkable(cp,15.):pt=cp;break
 var scout:=make(w,"sov_scout",pt)
 scout.role_cooldown=0.
 scout._move_toward_point(pt+Vector2(90.,0.),.05)
 ck(scout.role_mode_left>0. and scout.role_visual_active() and scout._role_mobility()>1.,"scout movement burst")
 scout._update_role_state(1.)
 ck(scout.role_mode_left==0. and scout.role_recovery_left>0. and scout._role_mobility()<1.,"scout recovery before next burst")
 scout._update_role_state(1.)
 ck(scout.role_cooldown>0. and is_equal_approx(scout._role_mobility(),1.),"scout bounded rhythm")
 scout.queue_free();await get_tree().process_frame
 var guard:=make(w,"sov_guard",pt)
 var hp:=guard.health
 guard.take_damage(10.,p)
 ck(is_equal_approx(hp-guard.health,10.) and guard.role_visual_active(),"guard first hit begins visible brace")
 hp=guard.health;guard.take_damage(10.,p)
 ck(is_equal_approx(hp-guard.health,8.) and guard.role_mode_left>0.,"guard brief partial HP reduction, never immune")
 guard.apply_status(DamageSystem.STATUS_STUN,1.)
 guard._update_role_state(.1)
 hp=guard.health;guard.take_damage(10.,p)
 ck(not guard.role_visual_active() and is_equal_approx(hp-guard.health,10.),"stun interrupts brace")
 guard.queue_free();await get_tree().process_frame
 var officer:=make(w,"sov_officer",pt)
 var allies:Array[SovietUnit]=[]
 for i in 4:allies.append(make(w,["sov_rifle","sov_scout","sov_guard","sov_radio"][i],pt+Vector2(float(i*12+24),25.)))
 var tank:=make(w,"sov_tank",pt+Vector2(0,40))
 var dog:=make(w,"sov_dog",pt+Vector2(30,40))
 officer.role_cooldown=0.
 ck(officer._try_officer_role() and officer.role_visual_active(),"officer starts visibly before buff")
 ck(allies.all(func(a):return a.role_buff_left==0.),"no immediate invisible buff")
 officer._update_role_state(1.)
 var affected:=0
 for a in allies:
  if a.role_visual_buff():affected+=1
 ck(affected==3 and tank.role_buff_left==0. and dog.role_buff_left==0.,"officer bounded pulse, no heavy/event buff")
 ck(not officer._try_officer_role(),"pulse cooldown")
 for a in allies:a.role_buff_left=0.
 officer.role_cooldown=0.;officer._try_officer_role()
 officer.apply_status(DamageSystem.STATUS_STUN,1.)
 officer._update_role_state(1.)
 ck(allies.all(func(a):return a.role_buff_left==0.) and not officer.role_visual_active(),"interrupted pulse never buffs")
 print("SOV_ROLE_RESULT checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
