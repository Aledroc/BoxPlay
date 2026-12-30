extends Node2D
## Exhaustive digital catalogue audit, not a balance/real-world weapon test.
## Only purchase/persistence/aggregate/factory invariants fail CI. Advertised
## gameplay discrepancies are recorded as explicit GAP records for repair.
const PLAYER:=preload("res://entities/player.tscn")
const MULT_KEYS:=["damage_mult","ammo_mult","fire_rate_mult","range_mult","spread_mult","reload_mult","movement_mult","blast_mult","blast_radius_mult","knockback_mult","effect_time_mult"]
const ADD_KEYS:=["penetration_bonus","bigger_bang_bonus","burn_on_hit","poison_on_hit","move_speed_bonus"]
var sd:Node
var nm:Node
var p:PlayerEntity
var projectiles:Node2D
var entities:Node2D
var checks:=0
var failures:=0
var gaps:Dictionary={}
var branch_count:=0
var tier_count:=0
var spawn_count:=0
var paid_mode:=true
var decoy_world:MissionWorld

func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("WEAPON_AUDIT_FAIL "+label)
func gap(kind:String,at:String,detail:Variant="")->void:
 gaps[kind]=int(gaps.get(kind,0))+1
 print("WEAPON_AUDIT_GAP ",kind," ",at," ",str(detail))
func _ready()->void:run.call_deferred()

func fresh_profile()->void:
 sd.progress={"version":1,"rank":25,"xp":999999,"samples":{"dogtag":99999,"intel":99999,"blackbox":99999},"unlocked":WeaponData.get_all_ids(),"upgrades":{},"upgrade_branches":{},"gear_finishes":{}}

func clear_inventory()->void:
 var old_items:Array=p.weapons.duplicate()
 p.weapons.clear();p.active_weapon=null;p.active_weapon_index=-1
 p.operation_slots.clear();p.operation_grenade=null;p.operation_slots_enabled=false
 for old in old_items:
  if is_instance_valid(old):old.free()

func build(id:String)->WeaponBase:
 clear_inventory()
 var w:=MissionWorld._make_weapon(id)
 if not is_instance_valid(w):return null
 # Match production PlayerEntity.equip_weapon: native subclasses obtain
 # canonical catalog data, and the hand slot's finite capacity is prepared.
 if not w.data_applied and WeaponData.has_weapon(id):w.apply_weapon_data(WeaponData.get_weapon(id))
 if w.weapon_category==WeaponData.CAT_GRENADE:WeaponData.prepare_operation_grenade(w)
 return w

func state(w:WeaponBase)->Dictionary:
 return {
  "damage":w.damage,"fire_rate":w.fire_rate,"cooldown":w.cooldown_time,
  "range":w.range_px,"spread":w.spread_angle,"reload":w.reload_time,
  "speed":w.move_speed_mult,"penetration":w.penetration,"pierce":w.penetration_bonus,
  "blast":w.blast_radius,"knockback":w.knockback_mult,"burn":w.burn_on_hit,
  "poison":w.poison_on_hit,"cluster":w.cluster_explode,"ammo":w.max_ammo,
  "size":w.mag_size,"magazines":w.mag_count,"is_auto":w.is_auto,
  "effect_time":w.game_effect_time_mult
 }

func initial_expected()->Dictionary:
 var m:Dictionary={}
 for key in MULT_KEYS:m[key]=1.0
 for key in ADD_KEYS:m[key]=0
 m["cluster_explode"]=0
 return m

func accumulate(m:Dictionary,e:Dictionary)->void:
 for k in e:
  if k in MULT_KEYS:m[k]=float(m.get(k,1.))*float(e[k])
  elif k in ADD_KEYS:m[k]=float(m.get(k,0.))+float(e[k])
  elif k=="cluster_explode":m[k]=maxi(int(m.get(k,0)),int(e[k]))
  else:m[k]=e[k]

func check_mods(expected:Dictionary,actual:Dictionary,at:String)->void:
 for k in expected:
  if expected[k] is int or expected[k] is float:
   ck(actual.has(k) and is_equal_approx(float(actual.get(k,-1000.)),float(expected[k])),at+" accumulated "+k)
  else:ck(actual.has(k) and actual[k]==expected[k],at+" accumulated "+k)

func check_fields(w:WeaponBase,b:Dictionary,m:Dictionary,at:String)->void:
 # All ordinary cumulative scalar modifiers must reach the actual equipped
 # item. Ammo is checked as an invariant, not assumed to be a magazine-size
 # formula: the baseline reserve-only implementation is reported below.
 ck(is_equal_approx(w.damage,float(b.damage)*float(m.damage_mult)),at+" actual damage")
 ck(is_equal_approx(w.range_px,float(b.range)*float(m.range_mult)),at+" actual range")
 ck(is_equal_approx(w.spread_angle,float(b.spread)*float(m.spread_mult)),at+" actual spread")
 ck(is_equal_approx(w.fire_rate,maxf(float(b.fire_rate)*float(m.fire_rate_mult),2.) if float(m.fire_rate_mult)!=1. else float(b.fire_rate)),at+" actual interval frames")
 ck(is_equal_approx(w.reload_time,maxf(.1,float(b.reload)*float(m.reload_mult))),at+" actual reload")
 ck(is_equal_approx(w.move_speed_mult,float(b.speed)*float(m.movement_mult)+float(m.move_speed_bonus)),at+" actual speed")
 ck(w.penetration==clampi(int(b.penetration)+int(m.penetration_bonus),DamageSystem.ARMOR_NONE,DamageSystem.ARMOR_FORTIFIED),at+" actual game armor class")
 ck(is_equal_approx(w.blast_radius,float(b.blast)*float(m.blast_radius_mult)),at+" actual radius property")
 ck(is_equal_approx(w.knockback_mult,float(m.knockback_mult)),at+" actual knockback property")
 ck(w.burn_on_hit==bool(m.burn_on_hit) and w.poison_on_hit==bool(m.poison_on_hit),at+" actual status flags")
 ck(w.cluster_explode==int(m.cluster_explode),at+" actual cluster flag")
 if int(m.get("mag_size_override",0))>0:ck(w.mag_size==int(m.mag_size_override),at+" actual advertised game magazine")
 if int(m.get("ammo_total_override",0))>0:ck(w.max_ammo==int(m.ammo_total_override),at+" actual advertised total reserve")
 if bool(m.get("auto_fire",false)):ck(w.is_auto,at+" purchased automatic game mode")
 if int(m.get("pellet_override",0))>0:ck(w.pellets==int(m.pellet_override),at+" actual purchased game projectile count")
 if bool(m.get("silent_mode",false)):ck(w.is_silent and is_equal_approx(w.game_noise_radius,float(m.noise_radius_override)),at+" actual quiet game mode")
 if m.has("smoke_color"):ck(w.smoke_color==m.smoke_color,at+" actual cosmetic smoke color")
 if w.mag_size>0 and w.mag_count>0:
  ck(w.max_ammo==w.mag_size*w.mag_count and w.ammo==w.mag_ammo+w.magazines_left*w.mag_size,at+" finite inventory invariant")
 if float(m.ammo_mult)>1. and int(b.ammo)==WeaponBase.INFINITE_AMMO and w.mag_size==int(b.size):gap("infinite_reserve_ignores_ammo_tier",at,w.mag_size)
 elif float(m.ammo_mult)>1. and w.mag_size==int(b.size) and w.mag_size>0:gap("mag_size_unchanged",at,{"mag_size":w.mag_size,"reserve_magazines":w.mag_count})
 if float(m.blast_radius_mult)!=1. and is_zero_approx(w.blast_radius):gap("zero_blast_scalar",at)
 if m.has("smoke_color") and not ("smoke_color" in w):gap("no_smoke_color_field",at)

func profile_branch_seen(id:String,bid:String,at:String)->void:
 var profile:Dictionary=nm.local_operation_profile()
 var levels:Dictionary=profile.get("upgrades",{})
 ck(UpgradeManager.level_from_profile(levels,id,"weapon")==UpgradeManager.get_level(id,"weapon"),at+" profile rank/level survives")
 var branches:Dictionary=profile.get("weapon_branches",profile.get("weapon_upgrade_branches",{}))
 var key:=UpgradeManager.storage_key(id,"weapon")
 ck(str(branches.get(key,branches.get(id,"")))==bid,at+" exact selected branch in LAN profile")

func ready_weapon(id:String)->WeaponBase:
 var w:=build(id)
 if not is_instance_valid(w):return null
 p.equip_weapon(w)
 w.set_physics_process(false)
 return w

func paid_item(id:String)->void:
 fresh_profile()
 var branches:Array=UpgradeManager.get_branches(id,"weapon")
 ck(not branches.is_empty(),id+" branches exist")
 if branches.is_empty():return
 var w0:=ready_weapon(id)
 if not is_instance_valid(w0):ck(false,id+" factory");return
 ck(UpgradeManager.get_level(id,"weapon")==0 and UpgradeManager.get_selected_branch(id,"weapon").is_empty(),id+" unpurchased")
 ck(w0.branch_id.is_empty(),id+" no unearned branch")
 ck(w0.tracer_color.a<=.01,id+" no unearned color")
 clear_inventory()
 for br in branches:
  branch_count+=1
  UpgradeManager.reset_branch(id,"weapon",false)
  var bid:=str(br.id)
  var prefix:=id+"/"+bid
  ck(UpgradeManager.select_branch(id,bid,"weapon",false) and UpgradeManager.get_selected_branch(id,"weapon")==bid,prefix+" select")
  var tiers:Array=br.get("tiers",[])
  ck(tiers.size()==3,prefix+" three tiers")
  var expected:=initial_expected()
  var marker_count:=0
  var previous:Dictionary={}
  for i in tiers.size():
   var tier:Dictionary=tiers[i]
   var level:int=i+1
   var at:=prefix+"/"+str(level)
   var before_tags:int=sd.get_trophy_count("dogtag")
   var before_intel:int=sd.get_trophy_count("intel")
   var before_blackbox:int=sd.get_trophy_count("blackbox")
   var next:Dictionary=UpgradeManager.get_next_tier(id,"weapon")
   ck(next==tier,at+" correct next tier")
   var bought:=UpgradeManager.purchase_upgrade(id,false,"weapon")
   tier_count+=1
   ck(bool(bought.get("ok",false)) and int(bought.get("level",0))==level,at+" purchase")
   var cost:Dictionary=tier.cost
   ck(sd.get_trophy_count("dogtag")==before_tags-int(cost.get("dogtag",0)) and sd.get_trophy_count("intel")==before_intel-int(cost.get("intel",0)) and sd.get_trophy_count("blackbox")==before_blackbox-int(cost.get("blackbox",0)),at+" spend exact trophies")
   ck(UpgradeManager.get_level(id,"weapon")==level and UpgradeManager.get_selected_branch(id,"weapon")==bid,at+" selected paid level")
   for other in branches:
    if str(other.id)!=bid:ck(not UpgradeManager.select_branch(id,str(other.id),"weapon",false),at+" branch exclusivity")
   accumulate(expected,tier.effects)
   if tier.effects.has("branch_perk_id"):marker_count+=1
   var actual:=UpgradeManager.get_weapon_modifiers(id)
   ck(str(actual.get("branch_id",""))==bid,at+" branch in accumulated modifiers")
   check_mods(expected,actual,at)
   profile_branch_seen(id,bid,at)
   var w:=build(id)
   if not is_instance_valid(w):ck(false,at+" factory invalid");continue
   var base:=state(w)
   p.equip_weapon(w);w.set_physics_process(false)
   ck(w.branch_id==bid,at+" actual equipped branch")
   check_fields(w,base,actual,at)
   var now:=state(w)
   if previous.is_empty():previous=base
   if now==previous and not tier.effects.has("tracer_color"):gap("no_equipped_numeric_or_flag_delta",at,tier.effects.keys())
   previous=now
   if marker_count>1 and not actual.has("branch_perk_ids"):gap("only_latest_marker_exposed",at,str(actual.get("branch_perk_id","")))
   print("WEAPON_AUDIT_TIER ",at," ",JSON.stringify({"class":w.get_script().resource_path,"effects":tier.effects.keys(),"actual":now,"marker":str(actual.get("branch_perk_id",""))}))
   clear_inventory()
  ck(UpgradeManager.get_next_tier(id,"weapon").is_empty() and not bool(UpgradeManager.can_purchase(id,"weapon").get("ok",false)),prefix+" max cap")
  UpgradeManager.reset_branch(id,"weapon",false)
  ck(UpgradeManager.get_level(id,"weapon")==0 and UpgradeManager.get_selected_branch(id,"weapon").is_empty(),prefix+" reset")

func spawned_items()->Array[Node2D]:
 var found:Array[Node2D]=[]
 for node in projectiles.get_children()+entities.get_children():
  if node is ProjectileBase or node is GrenadeProjectile or node is RocketProjectile or node is ProximityMine:found.append(node)
 return found

func audit_projectile(w:WeaponBase,obj:Node2D,m:Dictionary,at:String)->void:
 var path:=str(obj.get_script().resource_path)
 if m.has("tracer_color") and obj is ProjectileBase and obj.tracer_color!=m.tracer_color:gap("tracer_not_on_projectile",at,path)
 var context:Dictionary=obj.get("game_effect_context") if "game_effect_context" in obj else {}
 if float(m.knockback_mult)!=1. and not is_equal_approx(float(context.get("knockback",obj.get("knockback_mult") if "knockback_mult" in obj else 1.)),w.knockback_mult):gap("knockback_not_on_projectile",at,path)
 if int(m.penetration_bonus)>0 and obj is ProjectileBase and obj.penetration_bonus<int(m.penetration_bonus):gap("pierce_not_on_projectile",at,path)
 if int(m.penetration_bonus)>0 and not obj is ProjectileBase and not bool(context.get("armor",false)):gap("no_explosion_armor_modifier_path",at,path)
 if bool(m.burn_on_hit) and not bool(context.get("burn",obj.get("burn_on_hit") if "burn_on_hit" in obj else false)):gap("burn_flag_not_on_projectile",at,path)
 if bool(m.poison_on_hit) and not bool(context.get("poison",obj.get("poison_on_hit") if "poison_on_hit" in obj else false)):gap("poison_flag_not_on_projectile",at,path)
 if int(m.cluster_explode)>0 and (not ("cluster_explode" in obj) or int(obj.get("cluster_explode"))<int(m.cluster_explode)):gap("cluster_not_on_projectile",at,path)
 if obj is GrenadeProjectile and obj.branch_id!=w.branch_id:gap("branch_not_snapshotted",at,path)
 if obj is ProjectileBase and int(m.get("pierce_targets_override",0))>0:ck(obj.game_pierce_targets==int(m.pierce_targets_override),at+" actual virtual contact count override")
 if m.has("smoke_color"):ck(context.get("smoke_color",Color.TRANSPARENT)==m.smoke_color,at+" cosmetic modifier reaches game object")
 if float(m.range_mult)!=1. and not ("max_range" in obj):gap("range_not_on_projectile",at,path)
 if w.blast_radius>0. and "configured_radius" in obj and not is_equal_approx(float(obj.get("configured_radius")),w.blast_radius):gap("configured_radius_not_on_projectile",at,path)

func projectile_item(id:String)->void:
 fresh_profile()
 for br in UpgradeManager.get_branches(id,"weapon"):
  branch_count+=1
  UpgradeManager.reset_branch(id,"weapon",false)
  var bid:=str(br.id)
  ck(UpgradeManager.select_branch(id,bid,"weapon",false),id+"/"+bid+" select")
  for i in br.tiers.size():
   var level:int=i+1
   var at:=id+"/"+bid+"/"+str(level)
   sd.set_upgrade_level(UpgradeManager.storage_key(id,"weapon"),level,false)
   tier_count+=1
   var w:=ready_weapon(id)
   if not is_instance_valid(w):ck(false,at+" missing item");continue
   var mods:=UpgradeManager.get_weapon_modifiers(id)
   for old in spawned_items():old.free()
   w.external_visual_flash=true
   var mag_before:=w.mag_ammo
   var ammo_before:=w.ammo
   if id=="signal_decoy":
    ck(is_instance_valid(decoy_world),at+" actual field-device world")
    var old_pos:=p.global_position;p.global_position=decoy_world.landing_pos
    var old_count:int=decoy_world.field_devices.devices.size()
    var ok:bool=w.deploy_signal(decoy_world,p,p.global_position)
    ck(ok and w.ammo==ammo_before-1 and decoy_world.field_devices.devices.size()==old_count+1,at+" real deployed device and inventory consumption")
    if ok:
     var key=decoy_world.field_devices.devices.keys().back()
     var record:Dictionary=decoy_world.field_devices.devices[key]
     ck(is_equal_approx(float(record.remaining),8.*clampf(w.game_effect_time_mult,1.,1.5)),at+" real duration from purchased branch")
     decoy_world.field_devices.devices.erase(key);decoy_world.field_devices._sync_art();spawn_count+=1
    p.global_position=old_pos;clear_inventory();continue
   var fired:=w.fire(p.global_position+Vector2(70.,0.),Vector2.RIGHT)
   var spawned:=spawned_items()
   if fired and not spawned.is_empty():
    spawn_count+=1
    # Fresh item and one normal game fire; no projectile simulation or hit.
    if w.uses_magazines():ck(mag_before>w.mag_ammo or w.is_reloading,at+" actual magazine consumption")
    elif ammo_before!=WeaponBase.INFINITE_AMMO:ck(ammo_before>w.ammo,at+" actual hand inventory consumption")
    audit_projectile(w,spawned[0],mods,at)
   else:ck(false,at+" missing actual game action")
   var obj_path:=str(spawned[0].get_script().resource_path) if not spawned.is_empty() else ""
   print("WEAPON_AUDIT_SHOT ",at," ",JSON.stringify({"count":spawned.size(),"class":obj_path,"fired":fired}))
   for obj in spawned:obj.free()
   clear_inventory()

func check_explosion_effect()->void:
 var target:=preload("res://entities/zombie.tscn").instantiate() as CreatureBase
 target.position=Vector2(650,300);add_child(target);target.set_physics_process(false)
 target.max_health=300.;target.health=300.;target.armor_class=2
 preload("res://weapons/explosion_helper.gd").detonate(self,target.global_position,40.,28.,p,0,0,false,{"armor":true,"penetration":0,"knockback":1.})
 var low:=300.-target.health
 target.health=300.
 preload("res://weapons/explosion_helper.gd").detonate(self,target.global_position,40.,28.,p,0,0,false,{"armor":true,"penetration":3,"knockback":1.5,"burn":true,"poison":true})
 ck(300.-target.health>low,"actual virtual upgraded explosion respects game armor")
 ck(target.is_burning() and target.is_poisoned(),"actual virtual explosion carries purchased statuses")
 target.queue_free()

func run()->void:
 paid_mode=not OS.get_cmdline_user_args().has("--projectiles")
 sd=get_node("/root/SaveData");nm=get_node("/root/NetworkManager")
 var sm:=get_node("/root/SoundManager");sm.sound_active=false
 projectiles=Node2D.new();projectiles.name="Projectiles";add_child(projectiles)
 entities=Node2D.new();entities.name="Entities";add_child(entities)
 p=PLAYER.instantiate() as PlayerEntity;p.position=Vector2(200.,200.);p.use_mouse_aim=false
 entities.add_child(p);p.set_physics_process(false)
 var all_ids:=WeaponData.get_all_ids()
 var ids:Array[String]=[]
 for id in all_ids:
  if UpgradeManager.get_branches(id,"weapon").is_empty():gap("unbranched_catalog_item",id)
  else:ids.append(id)
 ck(all_ids.size()==25 and ids.size()==25 and all_ids.has("signal_decoy"),"all 25 canonical items have branches")
 if not paid_mode:
  decoy_world=preload("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
  decoy_world.mission_seed=777;add_child(decoy_world);decoy_world.set_process(false);decoy_world.set_physics_process(false)
 for id in ids:
  if paid_mode:paid_item(id)
  else:projectile_item(id)
 ck(branch_count==52 and tier_count==156,"52 branches and 156 tiers")
 if not paid_mode:
  ck(spawn_count==156,"actual action invoked on all 156 levels")
  check_explosion_effect()
 print("WEAPON_AUDIT_GAPS ",JSON.stringify(gaps))
 print("WEAPON_AUDIT_RESULT mode=","paid" if paid_mode else "projectiles"," checks=",checks," failures=",failures," items=",all_ids.size()," branched=",ids.size()," branches=",branch_count," tiers=",tier_count," spawned=",spawn_count)
 clear_inventory()
 get_tree().quit(1 if failures else 0)
