extends Node2D
# Checks actual purchased game actions and co-op HP protection, not real equipment.
const EXP:=preload("res://weapons/explosion_helper.gd")
const PLAYER:=preload("res://entities/player.tscn")
var sd:Node
var p:PlayerEntity
var mate:PlayerEntity
var enemy:CreatureBase
var projectiles:Node2D
var entities:Node2D
var failures:=0
var checks:=0
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:
  failures+=1
  push_error("COOP_PROTECTION_FAIL "+label)
 else:print("COOP_PROTECTION_PASS "+label)
func _ready()->void:run.call_deferred()
func setup()->void:
 sd=get_node("/root/SaveData")
 get_node("/root/SoundManager").sound_active=false
 projectiles=Node2D.new();projectiles.name="Projectiles";add_child(projectiles)
 entities=Node2D.new();entities.name="Entities";add_child(entities)
 p=PLAYER.instantiate() as PlayerEntity;mate=PLAYER.instantiate() as PlayerEntity
 for actor in [p,mate]:
  actor.position=Vector2(200.,200.);entities.add_child(actor)
  actor.set_physics_process(false);actor.spawn_invulnerability_timer=0.;actor.lobby_invulnerable=false
  actor.max_health=1000.;actor.health=1000.;actor.armor_class=0
 enemy=preload("res://entities/zombie.tscn").instantiate() as CreatureBase
 enemy.position=Vector2(200.,200.);entities.add_child(enemy);enemy.set_physics_process(false)
 enemy.max_health=1000.;enemy.health=1000.;enemy.armor_class=0
func buy(id:String,bid:String,level:int)->WeaponBase:
 for old in p.weapons.duplicate():
  if is_instance_valid(old):old.free()
 p.weapons.clear();p.active_weapon=null;p.active_weapon_index=-1
 sd.progress={"version":1,"rank":25,"xp":999999,"samples":{"dogtag":99999,"intel":99999,"blackbox":99999},"unlocked":WeaponData.get_all_ids(),"upgrades":{},"upgrade_branches":{}}
 if level>0:
  ck(UpgradeManager.select_branch(id,bid,"weapon",false),id+" chosen")
  for i in level:ck(bool(UpgradeManager.purchase_upgrade(id,false,"weapon").ok),id+" paid")
 var w:=MissionWorld._make_weapon(id)
 if not w.data_applied:w.apply_weapon_data(WeaponData.get_weapon(id))
 if w.weapon_category==WeaponData.CAT_GRENADE:WeaponData.prepare_operation_grenade(w)
 p.equip_weapon(w);w.set_physics_process(false);w.external_visual_flash=true
 return w
func spawn(w:WeaponBase)->Node2D:
 for node in projectiles.get_children():
  node.free()
 for node in entities.get_children():
  if node is ProximityMine or node is GrenadeProjectile or node is RocketProjectile:node.free()
 ck(w.fire(Vector2(200.,200.),Vector2.RIGHT),"actual game action")
 for node in projectiles.get_children()+entities.get_children():
  if node is ProximityMine or node is GrenadeProjectile or node is RocketProjectile:return node
 ck(false,"missing game object");return null
func hp(context:Dictionary)->Vector3:
 p.health=1000.;mate.health=1000.;enemy.health=1000.
 EXP.detonate(self,Vector2(200.,200.),40.,40.,p,0,0,false,context)
 return Vector3(1000.-p.health,1000.-mate.health,1000.-enemy.health)
func run()->void:
 setup()
 await get_tree().physics_frame
 var args:=OS.get_cmdline_user_args()
 var scenario:=int(args[args.size()-1]) if not args.is_empty() else 1
 if scenario==1:
  var base:=spawn(buy("blooper_m79","a",0))
  var base_hp:=hp(base.game_effect_context)
  ck(base_hp.x>0. and base_hp.y>0. and base_hp.z>0.,"unpaid game injury unchanged")
  var a:=spawn(buy("blooper_m79","a",1))
  var a_hp:=hp(a.game_effect_context)
  ck(is_zero_approx(a_hp.x) and is_equal_approx(a_hp.y,base_hp.y) and is_equal_approx(a_hp.z,base_hp.z),"paid self protection only")
  var b:=spawn(buy("blooper_m79","b",1))
  var b_hp:=hp(b.game_effect_context)
  ck(is_equal_approx(b_hp.x,base_hp.x*.2) and is_equal_approx(b_hp.y,base_hp.y*.2) and is_equal_approx(b_hp.z,base_hp.z),"paid team HP protection")
 elif scenario==2:
  var base:=spawn(buy("m79_thumper","b",1))
  var base_hp:=hp(base.game_effect_context)
  ck(base_hp.y>0.,"first tier not free second perk")
  var upgraded:=spawn(buy("m79_thumper","b",2))
  var up_hp:=hp(upgraded.game_effect_context)
  ck(is_equal_approx(up_hp.y,base_hp.y*.25) and is_equal_approx(up_hp.x,base_hp.x) and is_equal_approx(up_hp.z,base_hp.z),"paid ally HP protection")
 else:
  var ordinary:=spawn(buy("claymore","a",0)) as ProximityMine
  ck(ordinary._is_valid_trigger(mate),"unpaid normal game behavior")
  var ordinary_hp:=hp(ordinary.game_effect_context)
  var protected:=spawn(buy("claymore","a",1)) as ProximityMine
  ck(not protected._is_valid_trigger(p) and not protected._is_valid_trigger(mate) and protected._is_valid_trigger(enemy),"paid team trigger protection")
  var protected_hp:=hp(protected.game_effect_context)
  ck(is_equal_approx(protected_hp.x,ordinary_hp.x*.15) and is_equal_approx(protected_hp.y,ordinary_hp.y*.15) and is_equal_approx(protected_hp.z,ordinary_hp.z),"paid team HP protection")
 print("COOP_PROTECTION_RESULT scenario=",scenario," checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
