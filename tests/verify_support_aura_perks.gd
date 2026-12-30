extends Node2D
const PLAYER:=preload("res://entities/player.tscn")
var p:PlayerEntity
var ally:PlayerEntity
var outside:PlayerEntity
var entities:Node2D
var projectiles:Node2D
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1;push_error("SUPPORT_FAIL "+label)
func near(a:float,b:float,label:String)->void:ck(absf(a-b)<.002,label+" actual="+str(a)+" expected="+str(b))
func _ready()->void:run.call_deferred()
func spawn_trophy(_kind:String,_pos:Vector2)->Node:return null

func actor(at:Vector2)->PlayerEntity:
	var who:=PLAYER.instantiate() as PlayerEntity;who.position=at;who.use_mouse_aim=false;entities.add_child(who);who.set_physics_process(false)
	return who

func equip(id:String,bid:String,level:int,perk:String,should_have:bool=true)->WeaponBase:
	for old in p.weapons.duplicate():
		if is_instance_valid(old):old.free()
	p.weapons.clear();p.active_weapon=null;p.active_weapon_index=-1
	p.operation_slots.clear();p.operation_grenade=null;p.operation_slots_enabled=false
	var sd:=get_node("/root/SaveData")
	sd.progress={"version":1,"rank":25,"xp":999999,"samples":{"dogtag":99999,"intel":99999,"blackbox":99999},"unlocked":WeaponData.get_all_ids(),"upgrades":{},"upgrade_branches":{},"gear_finishes":{}}
	ck(UpgradeManager.select_branch(id,bid,"weapon",false),id+" selected")
	for n in level:ck(bool(UpgradeManager.purchase_upgrade(id,false,"weapon").get("ok",false)),id+" paid "+str(n+1))
	var w:=MissionWorld._make_weapon(id)
	if not w.data_applied:w.apply_weapon_data(WeaponData.get_weapon(id))
	if w.weapon_category==WeaponData.CAT_GRENADE:WeaponData.prepare_operation_grenade(w)
	p.equip_weapon(w)
	ck((perk in w.branch_perk_ids)==should_have,id+" ownership")
	return w

func action(w:WeaponBase,at:Vector2)->Node2D:
	w.reset_cooldown();w.is_reloading=false;w.reload_timer=0.
	if w.uses_magazines():w.mag_ammo=maxi(1,w.mag_size)
	else:w.ammo=maxi(1,w.max_ammo)
	ck(w.fire(at,Vector2.RIGHT),"actual game action "+w.weapon_id)
	for q in projectiles.get_children():
		if not q.is_queued_for_deletion() and (q is GrenadeProjectile or q is FireballProjectile):
			q.global_position=at
			return q
	ck(false,"actual persistent-effect action created");return null

func cloud(w:WeaponBase)->SmokeCloudEffect:
	var q:=action(w,p.global_position) as GrenadeProjectile
	if not is_instance_valid(q):return null
	q.explode()
	for c in projectiles.get_children():
		if c is SmokeCloudEffect and not c.is_queued_for_deletion():
			c.set_process(false);return c
	ck(false,"native smoke created");return null

func flare(w:WeaponBase)->FlareLightEffect:
	var q:=action(w,p.global_position) as FireballProjectile
	if not is_instance_valid(q):return null
	q._expire()
	for c in projectiles.get_children():
		if c is FlareLightEffect and not c.is_queued_for_deletion():
			c.set_process(false);return c
	ck(false,"native persistent light created");return null

func actual_reload(w:WeaponBase)->float:
	w.is_reloading=false;w.reload_timer=0.
	w.mag_ammo=1;w.magazines_left=-1 if w.mag_count<0 else maxi(0,w.mag_count-1)
	w.ammo=w.max_ammo if w.mag_count<0 else w.mag_ammo+w.magazines_left*w.mag_size
	ck(w.start_reload(),"actual allied reload")
	return w.reload_timer

func victim(at:Vector2)->CreatureBase:
	var e:=CreatureBase.new();e.monster_id="zombie";e.max_health=100.;e.position=at;e.add_to_group("enemies");entities.add_child(e);e.set_physics_process(false);return e

func run()->void:
	var scenario:=int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 1
	get_node("/root/SoundManager").sound_active=false
	projectiles=Node2D.new();projectiles.name="Projectiles";add_child(projectiles)
	entities=Node2D.new();entities.name="Entities";add_child(entities)
	p=actor(Vector2(200.,200.));ally=actor(Vector2(220.,200.));outside=actor(Vector2(850.,200.))
	if scenario==1:await medical()
	elif scenario==2:illumination()
	else:wp_light()
	print("SUPPORT_RESULT scenario=",scenario," checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)

func medical()->void:
	var w:=equip("m18_smoke","a",0,"m18_a1",false)
	var c:=cloud(w)
	var base_radius:=c.end_scale;var base_supply:=w.max_ammo
	p.health=p.max_health-20.;ally.health=ally.max_health-20.;outside.health=outside.max_health-20.
	c._process(.5)
	near(p.health,p.max_health-20.,"unearned smoke no heal")
	near(ally.health,ally.max_health-20.,"unearned ally no heal")
	near(c.duration,12.,"base cloud duration")
	c.free()
	w=equip("m18_smoke","a",1,"m18_a1")
	c=cloud(w);c._process(.5)
	near(p.health,p.max_health-16.,"owner heal 4 each half-second")
	near(ally.health,ally.max_health-16.,"ally heal 4")
	near(outside.health,outside.max_health-20.,"outside no heal")
	ck(not c.medical_cover,"tier one no tier two cover")
	var aw:=MissionWorld._make_weapon("m1911");ally.equip_weapon(aw)
	near(actual_reload(aw),aw.reload_time,"tier one no team reload boost")
	c.free()
	w=equip("m18_smoke","a",2,"m18_a2")
	c=cloud(w);c._process(.5)
	near(actual_reload(aw),aw.reload_time*.70,"paid actual ally reload −30%")
	var before:=ally.position;ally.position=outside.position
	near(actual_reload(aw),aw.reload_time,"outside ally no reload boost")
	ally.position=before
	var z:=ZombieEntity.new();z.position=p.position+Vector2(5.,0.);entities.add_child(z);z.set_physics_process(false)
	z._find_nearest_target()
	ck(z.current_target==outside and not z._melee_target_valid(p),"ordinary infected loses covered targets")
	c._process(c.duration+.1)
	await get_tree().process_frame
	near(actual_reload(aw),aw.reload_time,"expired cloud no reload boost")
	z._find_nearest_target()
	ck(z.current_target!=outside,"expired cover restores normal acquisition")
	w=equip("m18_smoke","a",3,"m18_a3")
	c=cloud(w);c._process(.5)
	near(c.duration,16.8,"tier three duration +40 percent")
	near(c.end_scale,base_radius*1.4,"tier three actual radius +40 percent")
	ck(w.max_ammo==base_supply+1,"tier three stock +1")
	var codec:=WorldScene.new();codec.entities=entities
	var state:PackedFloat32Array=codec._net_object_extra(c,"zone_smoke")
	var replica:=codec._create_net_object("zone_smoke",666,p.position, [666,"zone_smoke",p.position.x,p.position.y,state]) as SmokeCloudEffect
	ck(is_instance_valid(replica) and replica.visual_replica and not replica.medical_healing and not replica.medical_cover,"real smoke codec cosmetic only")
	if is_instance_valid(replica):
		near(replica.modulate.g,c.modulate.g,"network tint")
		near(replica.duration,16.8,"network duration")
		replica.free()
	codec.free()

func illumination()->void:
	var w:=equip("flare_gun","a",0,"flare_gun_a1",false)
	var f:=flare(w)
	near(f.duration,12.,"unearned normal light duration")
	near(f.radius,160.,"unearned normal radius")
	ck(not f.marks_enemies and is_instance_valid(f._light),"existing native light no free mark")
	f.free()
	w=equip("flare_gun","a",1,"flare_gun_a1")
	f=flare(w)
	near(f.duration,14.,"earned hanging light 14 seconds")
	near(f.radius,216.,"earned illumination radius")
	var e:=victim(p.position+Vector2(50.,0.))
	e.take_damage(10.,p)
	near(e.health,90.,"tier one no damage mark")
	f.free()
	w=equip("flare_gun","a",2,"flare_gun_a2")
	f=flare(w)
	ck(f.marks_enemies,"paid marking light")
	e.health=100.
	var hit:=DamageSystem.make_hit(10.,4,DamageSystem.TYPE_BALLISTIC,ally,DamageSystem.ZONE_BODY,Vector2.RIGHT,Vector2.ZERO,false,&"")
	e.take_damage_info(hit)
	near(e.health,87.,"ally's actual game hit gets exactly +30%")
	e.take_damage(10.,p)
	near(e.health,74.,"direct credited game hit gets same once")
	var far_enemy:=victim(p.position+Vector2(217.,0.))
	far_enemy.take_damage_info(hit)
	near(far_enemy.health,90.,"outside light unaffected")
	e.take_damage(10.,far_enemy)
	near(e.health,64.,"non-player damage unaffected")
	var codec:=WorldScene.new();codec.entities=entities
	ck(codec._classify_net_node(f)=="zone_flare","registered persistent zone")
	var state:PackedFloat32Array=codec._net_object_extra(f,"zone_flare")
	var replica:=codec._create_net_object("zone_flare",667,f.position,[667,"zone_flare",f.position.x,f.position.y,state]) as FlareLightEffect
	ck(is_instance_valid(replica) and replica.visual_replica and not replica.marks_enemies and is_instance_valid(replica._light),"guest receives real native light, no authoritative marking")
	if is_instance_valid(replica):
		near(replica.duration,14.,"guest duration");near(replica.radius,216.,"guest radius")
	f._process(f.duration+.1)
	e.take_damage(10.,p)
	near(e.health,54.,"expired marked light no bonus")
	if is_instance_valid(replica):replica.free()
	codec.free()

func wp_light()->void:
	var w:=equip("m34_wp","b",1,"m34_b2",false)
	var q:=action(w,Vector2(1500.,1500.)) as GrenadeProjectile
	if is_instance_valid(q):q.explode()
	ck(get_tree().get_node_count_in_group(FlareLightEffect.ACTIVE_GROUP)==0,"tier one no earned secondary light")
	w=equip("m34_wp","b",2,"m34_b2")
	q=action(w,Vector2(1600.,1600.)) as GrenadeProjectile
	if is_instance_valid(q):q.explode()
	var lights:=get_tree().get_nodes_in_group(FlareLightEffect.ACTIVE_GROUP)
	ck(lights.size()==1,"paid secondary illumination created once")
	if lights.size()==1:
		var f:=lights[0] as FlareLightEffect
		near(f.duration,8.,"secondary light duration exactly eight")
		ck(is_instance_valid(f._light) and not f.marks_enemies,"native light only, no free mark")
		f._process(8.1)
		ck(f.is_queued_for_deletion(),"light expires cleanly")
