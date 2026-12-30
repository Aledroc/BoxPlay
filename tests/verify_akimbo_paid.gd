extends Node2D
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
 checks+=1
 if ok:print("AKIMBO PASS ",label)
 else:failures+=1;push_error("AKIMBO FAIL "+label)
func _ready()->void:call_deferred("run")
func run()->void:
 var sd:=get_node("/root/SaveData")
 sd.progress={"version":1,"rank":25,"xp":0,"samples":{"dogtag":300,"intel":100,"blackbox":50},"unlocked":[],"upgrades":{},"upgrade_branches":{}}
 ck(UpgradeManager.select_branch("m1911","b","weapon",false),"select B on disposable profile")
 var buy:=UpgradeManager.purchase_upgrade("m1911",false,"weapon")
 ck(bool(buy.ok) and UpgradeManager.get_level("m1911","weapon")==1 and UpgradeManager.get_selected_branch("m1911","weapon")=="b","actual paid rank-one B")
 var nm:=get_node("/root/NetworkManager")
 var profile:Dictionary=nm.local_operation_profile()
 ck(str(profile.weapon_branches.get(UpgradeManager.storage_key("m1911","weapon"),""))=="b","accepted client profile contains purchased branch")
 var sanitized:Dictionary=nm._sanitize_operation_profile({"rank":25,"upgrades":{"pistol":1},"weapon_branches":{"pistol":"invalid"}})
 ck(sanitized.weapon_branches.is_empty(),"invalid peer branch rejected")
 var menu:=preload("res://ui/loadout_screen.gd").new()
 var choices:Array[String]=menu._choices("secondary")
 var aliases:=0
 for id in choices:
  if WeaponData.resolve_id(id)=="m1911":aliases+=1
 ck(aliases==1 and menu._choice_id("secondary","pistol")=="m1911","legacy pistol collapses into one canonical loadout card")
 menu.free()
 var projectiles:=Node2D.new();projectiles.name="Projectiles";add_child(projectiles)
 var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
 p.skin_id="boxhead";p.use_mouse_aim=false;p.position=Vector2(350,250)
 add_child(p);p.set_physics_process(false)
 var weapon:=p.equip_weapon_by_id("m1911")
 p.select_weapon_index(p.weapons.find(weapon))
 ck(weapon.is_dual_pistol() and weapon.mag_size==14 and weapon.mag_ammo==14,"actual equipped pair and fourteen combined game charges")
 var vis=p.visual_root
 for i in 8:
  var dir:=Vector2.from_angle(float(i)*PI/4.)
  p.facing_direction=dir;p.current_aim_direction=dir
  for f in 6:vis._sync_visuals(.05)
  var a:Dictionary=vis.drawn_weapon_flash_pose("m1911")
  var b:Dictionary=vis.drawn_weapon_flash_pose("m1911",true)
  ck(vis._weapon_sprite.visible and is_instance_valid(vis._dual_weapon_sprite) and vis._dual_weapon_sprite.visible and vis._weapon_sprite.texture==vis._dual_weapon_sprite.texture,"two original pictured pistols direction "+str(i))
  ck(not a.is_empty() and not b.is_empty() and Vector2(a.position).distance_to(Vector2(b.position))>3.,"distinct two hand origins direction "+str(i))
 p.facing_direction=Vector2.RIGHT;p.current_aim_direction=Vector2.RIGHT
 for f in 6:vis._sync_visuals(.05)
 var origins:Array[Vector2]=[]
 var offhands:Array[bool]=[]
 p.confirmed_shot.connect(func(_actor:PlayerEntity,payload:Dictionary):
  origins.append(payload.pos);offhands.append(bool(payload.get("dual_secondary",false))))
 ck(p.fire_active_weapon(),"first actual game shot")
 weapon.cooldown_timer=0.;weapon._semi_trigger_consumed=false
 ck(p.fire_active_weapon(),"second actual game shot")
 ck(origins.size()==2 and origins[0].distance_to(origins[1])>3. and offhands[0]!=offhands[1],"alternating independent game hand origins")
 ck(weapon.mag_ammo==12,"two clicks consume exactly two game charges")
 var bullets:=0
 for node in projectiles.get_children():
  if node is BulletProjectile and is_equal_approx(node.speed,1050.):bullets+=1
 ck(bullets==2,"ordinary virtual rounds 50 percent faster")
 var unowned:=WeaponData.create_weapon_instance("m1911")
 UpgradeManager.apply_to_weapon(unowned,0,"b")
 ck(not unowned.is_dual_pistol(),"selected but unpurchased branch cannot show two items")
 unowned.free()
 ck(bool(UpgradeManager.purchase_upgrade("m1911",false,"weapon").ok) and bool(UpgradeManager.purchase_upgrade("m1911",false,"weapon").ok),"actual paid remaining Akimbo levels")
 UpgradeManager.apply_to_weapon(weapon)
 ck("m1911_b3" in weapon.branch_perk_ids and is_equal_approx(weapon.cooldown_time,weapon.fire_rate/WeaponBase.LOGIC_FPS),"paid B3 captured and base game tempo works")
 weapon.cooldown_timer=0.;weapon._semi_trigger_consumed=false
 for node in projectiles.get_children():node.free()
 var victim:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
 victim.position=p.position+Vector2(38,0);add_child(victim);victim.set_physics_process(false);victim.health=1.
 ck(p.fire_active_weapon(),"paid B3 actual game shot")
 for node in projectiles.get_children():
  if node is BulletProjectile:node._apply_damage_to_target(victim);break
 ck(victim.is_dead and is_equal_approx(p.akimbo_momentum_left,2.),"confirmed game kill gives temporary sprint bonus")
 victim.queue_free()
 var front:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
 var behind:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
 var distant:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
 front.position=p.position+Vector2(25,0);behind.position=p.position-Vector2(25,0);distant.position=p.position+Vector2(85,0)
 for unit in [front,behind,distant]:add_child(unit);unit.set_physics_process(false)
 var hp:=front.health;var rear_hp:=behind.health;var far_hp:=distant.health
 p.begin_brush_action(Vector2.RIGHT,-1);p._update_brush_action(p.BRUSH_ACTION_DURATION*.65)
 ck(front.health<hp and behind.health==rear_hp and distant.health==far_hp,"actual close game machete swing, no rear or distant hit")
 hp=front.health;p._update_brush_action(p.BRUSH_ACTION_DURATION)
 ck(front.health==hp,"same swing cannot hit twice")
 print("AKIMBO_RESULT checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
