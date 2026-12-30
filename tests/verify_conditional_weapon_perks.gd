extends Node2D
const PLAYER:=preload("res://entities/player.tscn")
var p:PlayerEntity
var entities:Node2D
var projectiles:Node2D
var checks:=0
var failures:=0
var scenario:=0
func ck(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("CONDITIONAL_FAIL "+what)
func _ready()->void:run.call_deferred()
func spawn_trophy(_kind:String,_pos:Vector2)->Node:return null

func equip(id:String,bid:String,level:int,perk:String)->WeaponBase:
	for old in p.weapons.duplicate():
		if is_instance_valid(old):old.free()
	p.weapons.clear();p.active_weapon=null;p.active_weapon_index=-1
	p.operation_slots.clear();p.operation_grenade=null;p.operation_slots_enabled=false
	var sd:=get_node("/root/SaveData")
	sd.progress={"version":1,"rank":25,"xp":999999,"samples":{"dogtag":99999,"intel":99999,"blackbox":99999},"unlocked":WeaponData.get_all_ids(),"upgrades":{},"upgrade_branches":{},"gear_finishes":{}}
	ck(UpgradeManager.select_branch(id,bid,"weapon",false),id+" selected")
	for n in level:
		ck(bool(UpgradeManager.purchase_upgrade(id,false,"weapon").get("ok",false)),id+" paid "+str(n+1))
	var w:=MissionWorld._make_weapon(id)
	if not w.data_applied:w.apply_weapon_data(WeaponData.get_weapon(id))
	p.equip_weapon(w)
	w.damage=10.0;w.penetration=4;w.spread_angle=0.0
	set_loaded(w,10)
	ck((perk in w.branch_perk_ids)==(level>0),id+" paid perk ownership")
	return w

func set_loaded(w:WeaponBase,n:int)->void:
	w.mag_ammo=mini(n,w.mag_size)
	w.magazines_left=maxi(0,w.mag_count-1)
	w.ammo=w.mag_ammo+w.magazines_left*w.mag_size
	w.is_reloading=false
func enemy(id:String,hp:float,distance:float,elite:bool=false)->CreatureBase:
	var e:=CreatureBase.new()
	e.monster_id=id;e.max_health=hp;e.is_elite=elite
	e.position=p.position+Vector2(distance,0.0)
	e.add_to_group("enemies")
	entities.add_child(e);e.set_physics_process(false)
	return e
func hit(w:WeaponBase,e:CreatureBase)->int:
	var before:=w.mag_ammo
	w.reset_cooldown()
	ck(w.fire(p.global_position,Vector2.RIGHT),"actual virtual fire "+w.weapon_id)
	var q:ProjectileBase
	for candidate in projectiles.get_children():
		if candidate is ProjectileBase and not candidate.is_queued_for_deletion():q=candidate
	ck(is_instance_valid(q),"created game action")
	if not is_instance_valid(q):return -999
	q._apply_damage_to_target(e)
	q.queue_free()
	ck(w.mag_ammo>=0 and w.mag_ammo<=w.mag_size and w.ammo==w.mag_ammo+w.magazines_left*w.mag_size,"magazine/reserve invariant")
	return w.mag_ammo-(before-1)

func run()->void:
	scenario=int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 1
	get_node("/root/SoundManager").sound_active=false
	projectiles=Node2D.new();projectiles.name="Projectiles";add_child(projectiles)
	entities=Node2D.new();entities.name="Entities";add_child(entities)
	p=PLAYER.instantiate() as PlayerEntity;p.position=Vector2(200.,200.);p.use_mouse_aim=false
	entities.add_child(p);p.set_physics_process(false)
	if scenario==1:two_hit_and_stun()
	elif scenario==2:range_and_heal()
	else:elite_and_unearned()
	print("CONDITIONAL_RESULT scenario=",scenario," checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)

func two_hit_and_stun()->void:
	var w:=equip("m1_carbine","b",3,"m1_carbine_b3")
	var e:=enemy("zombie",15.,30.)
	ck(hit(w,e)==0 and not e.is_dead,"first hit no award")
	ck(hit(w,e)==2 and e.is_dead,"exact two-hit kill refunds two")
	ck(hit(w,e)==0,"corpse cannot repeat award")
	var single:=enemy("zombie",5.,30.)
	ck(hit(w,single)==0 and single.is_dead,"single-hit kill no award")
	var third:=enemy("zombie",25.,30.)
	ck(hit(w,third)==0 and hit(w,third)==0 and hit(w,third)==0 and third.is_dead,"third-hit kill no award")
	var transfer:=enemy("zombie",15.,30.)
	ck(hit(w,transfer)==0,"old item first hit")
	w=equip("m1_carbine","b",3,"m1_carbine_b3")
	ck(hit(w,transfer)==0 and transfer.is_dead,"new item cannot inherit previous hit")
	w=equip("m3_grease_gun","b",2,"m3_b2")
	var normal:=enemy("zombie",100.,30.)
	hit(w,normal);hit(w,normal)
	ck(not normal.is_stunned(),"first two normal hits not stunned")
	hit(w,normal)
	ck(normal.is_stunned() and normal.stun_timer>=0.79,"third positive normal hit stuns")
	var special:=enemy("runner",100.,30.)
	hit(w,special);hit(w,special);hit(w,special)
	ck(not special.is_stunned(),"special infected excluded")
	var resistant:=enemy("zombie",100.,30.)
	resistant.set_meta("network_visual_puppet",true)
	hit(w,resistant);hit(w,resistant);hit(w,resistant)
	ck(not resistant.is_stunned() and resistant.health==100.,"visual replica excluded")

func range_and_heal()->void:
	var w:=equip("m3_grease_gun","a",3,"m3_a3")
	ck(hit(w,enemy("zombie",5.,64.))==5,"close inclusive five")
	ck(hit(w,enemy("zombie",5.,65.))==0,"far excluded")
	set_loaded(w,w.mag_size)
	ck(hit(w,enemy("zombie",5.,60.))==1 and w.mag_ammo==w.mag_size,"cap loaded only")
	w=equip("m21","b",2,"m21_b2")
	ck(hit(w,enemy("runner",5.,200.))==1,"far special inclusive")
	ck(hit(w,enemy("runner",5.,199.))==0,"near special excluded")
	ck(hit(w,enemy("zombie",5.,300.))==0,"ordinary excluded")
	ck(hit(w,enemy("sov_kedr",5.,300.))==0,"other faction excluded")
	w=equip("xm177","b",3,"xm177_b3")
	p.health=p.max_health-30.
	hit(w,enemy("bomber",5.,110.))
	ck(is_equal_approx(p.health,p.max_health-20.),"close special heals ten")
	hit(w,enemy("runner",5.,111.))
	hit(w,enemy("zombie",5.,40.))
	ck(is_equal_approx(p.health,p.max_health-20.),"far and ordinary no heal")
	p.health=p.max_health-3.
	hit(w,enemy("runner",5.,60.))
	ck(is_equal_approx(p.health,p.max_health),"heal capped")

func elite_and_unearned()->void:
	var w:=equip("ak47","b",1,"ak47_b1")
	var full:=0
	var none:=0
	seed(9812)
	for n in 40:
		set_loaded(w,10)
		var delta:=hit(w,enemy("zombie",5.,50.,true))
		if w.mag_ammo==w.mag_size:full+=1
		elif delta==0:none+=1
		else:ck(false,"invalid partial elite award")
	ck(full>0 and none>0 and full+none==40,"both chance outcomes observed")
	print("CONDITIONAL_ELITE refill=",full," no_refill=",none)
	set_loaded(w,10)
	ck(hit(w,enemy("zombie",5.,50.))==0,"ordinary kill no chance award")
	w=equip("m3_grease_gun","a",0,"m3_a3")
	ck(hit(w,enemy("zombie",5.,30.))==0,"unearned branch never grants reward")
