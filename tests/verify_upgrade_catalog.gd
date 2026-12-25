extends Node2D
## Digital perk data, actual purchase, inventory conservation and production
## gameplay effects. This fixture uses isolated SaveData.
var failures:=0
var checks:=0
var sd:Node
func check(condition:bool,label:String)->void:
 checks+=1
 if not condition:failures+=1;push_error("FAIL "+label)
 else:print("PASS "+label)
func _ready()->void:
 sd=get_node("/root/SaveData")
 sd.progress={"version":1,"rank":1,"xp":0,"samples":{"dogtag":300,"intel":100,"blackbox":50},"unlocked":[],"upgrades":{}}
 var projectiles:=Node2D.new();projectiles.name="Projectiles";add_child(projectiles)
 call_deferred("run")
func run()->void:
 var weapon_count:=0;var strat_count:=0
 var signatures:Dictionary={}
 for id in WeaponData.get_all_ids():
  var cap:=UpgradeManager.get_max_level(id,"weapon")
  var def:=UpgradeManager.get_item_def(id,"weapon")
  if cap>0 and not def.is_empty():weapon_count+=1
  var w:=MissionWorld._make_weapon(id)
  if not w:check(false,"actual catalogue weapon exists "+id);continue
  add_child(w);w.set_physics_process(false)
  var before:=[w.damage,w.max_ammo,w.cooldown_time,w.range_px,w.reload_time,w.spread_angle,w.move_speed_mult,w.penetration,w.blast_radius,w.game_effect_time_mult,w.bigger_bang,w.cluster_explode]
  UpgradeManager.apply_to_weapon(w,cap)
  var after:=[w.damage,w.max_ammo,w.cooldown_time,w.range_px,w.reload_time,w.spread_angle,w.move_speed_mult,w.penetration,w.blast_radius,w.game_effect_time_mult,w.bigger_bang,w.cluster_explode]
  check(before!=after,"real digital item has changed gameplay perk "+id)
  w.queue_free()
 for id in StratagemData.STRATAGEMS:
  var cap:=UpgradeManager.get_max_level(id,"stratagem")
  if cap>0:strat_count+=1
  var mods:=UpgradeManager.get_stratagem_modifiers(id,cap)
  signatures[str(mods)]=true
 check(weapon_count==24,"all 24 runtime catalogue items have an upgrade path")
 check(strat_count==24,"all 24 runtime stratagems have an upgrade path")
 check(signatures.size()>=20,"distinct final gameplay-modifier combinations "+str(signatures.size()))
 # Preserve same-ID weapon and call as two different purchase families.
 var before_tags:int=sd.get_trophy_count("dogtag")
 var a:=UpgradeManager.purchase_upgrade("m60",false,"weapon")
 var b:=UpgradeManager.purchase_upgrade("m60",false,"stratagem")
 check(a.ok and b.ok and sd.get_upgrade_level("m60")==1 and sd.get_upgrade_level("stratagem:m60")==1,"separate weapon/stratagem progress")
 check(sd.get_trophy_count("dogtag")==before_tags-7,"distinct purchase costs conserved")
 sd.set_upgrade_level("napalm",3,false)
 check(UpgradeManager.get_level("napalm_f4","stratagem")==3 and float(UpgradeManager.get_stratagem_modifiers("napalm_f4").duration_mult)>1.,"legacy stratagem alias retains paid levels")
 sd.set_upgrade_level("pistol",2,false)
 check(UpgradeManager.get_level("m1911","weapon")==2,"legacy weapon alias retains paid levels")
 var reserve:=MissionWorld._make_weapon("uzi");add_child(reserve)
 UpgradeManager.apply_to_weapon(reserve,1)
 var ammo_before:int=reserve.ammo
 var max_before:int=reserve.max_ammo
 check(max_before==reserve.mag_size*reserve.mag_count,"upgraded inventory matches actual discrete magazine budget")
 check(reserve.fire(Vector2(50,90),Vector2.RIGHT),"real game shot after purchased ammo perk")
 check(reserve.ammo==ammo_before-1 and reserve.max_ammo==max_before,"extra game ammunition remains after first shot")
 reserve.queue_free()
 # Real production mission functions, no synthetic perk-only mocks.
 var mw:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 mw.mission_seed=3
 get_tree().root.add_child(mw);get_tree().current_scene=mw
 mw.set_process(false)
 var turret:=mw.spawn_turret_stratagem("turret_m60",Vector2(350,350),UpgradeManager.get_stratagem_modifiers("turret_m60",3))
 check(turret.max_ammo>int(TurretBase.TURRET_CONFIGS["turret_m60"].get("ammo",0)),"turret game reserve actually increased")
 var wall:=mw.spawn_turret_stratagem("barricade_sandbags",Vector2(430,350),UpgradeManager.get_stratagem_modifiers("barricade_sandbags",2))
 check(wall.max_hp>float(TurretBase.TURRET_CONFIGS["barricade_sandbags"].get("hp",0)),"barricade digital durability actually increased")
 var flare:=mw.spawn_strike("flare",Vector2(300,300),Vector2(350,360),UpgradeManager.get_stratagem_modifiers("flare",3))
 check(is_equal_approx(flare.game_duration_mult,1.25) and is_equal_approx(flare.game_light_radius_mult,1.15),"flare duration and actual light zone configured")
 var spawned:=mw.spawn_resupply_crate(Vector2(620,520),int(UpgradeManager.get_stratagem_modifiers("resupply",2).resupply_bonus))
 check(spawned==6,"six actual resupply boxes with purchased perk")
 var dropped:=mw.spawn_equipment_drop("m60",Vector2(620,580),UpgradeManager.get_stratagem_modifiers("m60",3)) as SupplyPickup
 check(is_instance_valid(dropped) and is_equal_approx(dropped.temporary_lifetime,180.),"equipment delivery persists upgraded game lifetime")
 var alternate:=StratagemController.new();mw.add_child(alternate)
 var host_multiplier:=mw.stratagem_controller.cooldown_multiplier
 mw.spawn_equipment_drop("prc25",Vector2(620,620),UpgradeManager.get_stratagem_modifiers("prc25",3),alternate)
 check(is_equal_approx(alternate.cooldown_multiplier,.63) and is_equal_approx(mw.stratagem_controller.cooldown_multiplier,host_multiplier),"radio perk belongs to executing controller only")
 mw.phase="extraction";mw.extraction_state="idle"
 check(mw.call_extraction_from_stratagem(mw.extract_pos,float(UpgradeManager.get_stratagem_modifiers("extraction",2).extract_hold_mult)),"actual extraction call")
 check(is_equal_approx(mw.extraction_timer,mw.extraction_hold_duration*.9),"actual shorter game hold")
 var player:=mw.players[0]
 player.is_dead=true;player.medkits=0
 var reserve_before:=mw.reinforcements_left
 check(mw.revive_dead_players_at(mw.landing_pos,int(UpgradeManager.get_stratagem_modifiers("reinforce",3).revive_medkit_bonus))==1,"actual game reinforcement")
 mw._tick_reinforcement_flight(3.0)
 check(player.medkits==1 and mw.reinforcements_left==reserve_before-1 and mw.reinforcements_max==5,"unique medkit perk preserves fixed team reserve")
 print("UPGRADE_CATALOG_RESULT checks=",checks," failures=",failures," weapons=",weapon_count," stratagems=",strat_count)
 get_tree().quit(0 if failures==0 else 1)
