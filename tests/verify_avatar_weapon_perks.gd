extends Node2D
const PLAYER:=preload("res://entities/player.tscn")
var p:PlayerEntity
var entities:Node2D
var projectiles:Node2D
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("AVATAR_FAIL "+label)
func near(a:float,b:float,label:String)->void:ck(absf(a-b)<0.001,label+" actual="+str(a)+" expected="+str(b))
func _ready()->void:run.call_deferred()
func spawn_trophy(_kind:String,_pos:Vector2)->Node:return null

func equip(id:String,bid:String,level:int,perk:String,should_have:bool=true)->WeaponBase:
	for old in p.weapons.duplicate():
		if is_instance_valid(old):old.free()
	p.weapons.clear();p.active_weapon=null;p.active_weapon_index=-1
	p.operation_slots.clear();p.operation_grenade=null;p.operation_slots_enabled=false;p._clear_avatar_perks()
	p.health=p.max_health;p.stamina=p.max_stamina
	var sd:=get_node("/root/SaveData")
	sd.progress={"version":1,"rank":25,"xp":999999,"samples":{"dogtag":99999,"intel":99999,"blackbox":99999},"unlocked":WeaponData.get_all_ids(),"upgrades":{},"upgrade_branches":{},"gear_finishes":{}}
	ck(UpgradeManager.select_branch(id,bid,"weapon",false),id+" selected")
	for n in level:ck(bool(UpgradeManager.purchase_upgrade(id,false,"weapon").get("ok",false)),id+" paid "+str(n+1))
	var w:=MissionWorld._make_weapon(id)
	if not w.data_applied:w.apply_weapon_data(WeaponData.get_weapon(id))
	p.equip_weapon(w)
	w.damage=10.;w.penetration=4;w.spread_angle=0.
	ck((perk in w.branch_perk_ids)==should_have,id+" ownership")
	return w

func loaded(w:WeaponBase)->void:
	w.mag_ammo=mini(5,w.mag_size);w.magazines_left=-1 if w.mag_count<0 else maxi(0,w.mag_count-1)
	w.ammo=w.max_ammo if w.mag_count<0 else w.mag_ammo+w.magazines_left*w.mag_size
	w.is_reloading=false;w.reload_timer=0.;w.reset_cooldown()
func shot(w:WeaponBase,by_player:bool=false)->ProjectileBase:
	loaded(w)
	ck(p.fire_active_weapon() if by_player else w.fire(p.global_position,Vector2.RIGHT),"actual game action "+w.weapon_id)
	var q:ProjectileBase
	for candidate in projectiles.get_children():
		if candidate is ProjectileBase and not candidate.is_queued_for_deletion():q=candidate
	ck(is_instance_valid(q),"game projectile exists")
	return q
func hit(w:WeaponBase,hp:float,by_player:bool=false)->CreatureBase:
	var e:=CreatureBase.new();e.monster_id="zombie";e.max_health=hp;e.position=p.position+Vector2(100.,0.)
	e.add_to_group("enemies");entities.add_child(e);e.set_physics_process(false)
	var q:=shot(w,by_player)
	if is_instance_valid(q):
		q._apply_damage_to_target(e);q.queue_free()
	return e
func empty_actions()->void:
	for q in projectiles.get_children():
		if q is ProjectileBase:q.queue_free()

func speed_for(run_key:bool)->float:
	p.stamina=p.max_stamina
	p.set_remote_input(Vector2.RIGHT,Vector2.RIGHT,false,0,run_key)
	p._update_stamina_and_dive(.01)
	p.move_velocity=Vector2.ZERO;p.velocity=Vector2.ZERO
	p._handle_movement(.05)
	return p.move_velocity.length()
func actual_reload(w:WeaponBase)->float:
	loaded(w)
	# A partially used game inventory has space for a reload.
	w.mag_ammo=1
	w.ammo=w.max_ammo if w.mag_count<0 else w.mag_ammo+w.magazines_left*w.mag_size
	ck(w.start_reload(),"actual reload starts "+w.weapon_id)
	return w.reload_timer

func run()->void:
	var scenario:=int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 1
	get_node("/root/SoundManager").sound_active=false
	projectiles=Node2D.new();projectiles.name="Projectiles";add_child(projectiles)
	entities=Node2D.new();entities.name="Entities";add_child(entities)
	p=PLAYER.instantiate() as PlayerEntity;p.position=Vector2(200.,200.);p.use_mouse_aim=false
	entities.add_child(p);p.set_physics_process(false);p.is_remote_controlled=true;p.acceleration=100000.
	if scenario==1:sprint_dash()
	elif scenario==2:firing_reload()
	else:low_health()
	print("AVATAR_RESULT scenario=",scenario," checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)

func sprint_dash()->void:
	var w:=equip("m1_carbine","a",0,"m1_carbine_a1",false)
	var walk:=speed_for(false);var sprint:=speed_for(true)
	var base_spread:=p.get_spread_multiplier()
	ck(sprint>walk and p.is_sprinting,"real sprint transition")
	w=equip("m1_carbine","a",1,"m1_carbine_a1")
	near(speed_for(false),walk,"paid perk not walking")
	near(speed_for(true),sprint*1.15,"paid sprint +15%")
	near(p.get_spread_multiplier(),base_spread*.85,"paid sprint accuracy")
	ck(hit(w,5.).is_dead and p.avatar_dash_left==0.0,"tier one no tier-two dash")
	w=equip("m1_carbine","a",2,"m1_carbine_a2")
	ck(not hit(w,50.).is_dead and p.avatar_dash_left==0.0,"nonlethal no dash")
	ck(hit(w,5.).is_dead and is_equal_approx(p.avatar_dash_left,1.5),"authoritative kill triggers game dash")
	near(speed_for(false),walk*1.20,"temporary movement factor")
	var codec:=WorldScene.new()
	var packet:=codec._encode_player_extension(p)
	var state:=codec._decode_player_extension(packet)
	near(float(state.get("avatar_dash",-1.)),1.5,"actual motion snapshot includes dash")
	var guest:=PLAYER.instantiate() as PlayerEntity
	guest.position=Vector2(900.,900.);guest.is_network_puppet=true;entities.add_child(guest);guest.set_physics_process(false)
	guest.apply_network_state(guest.global_position,Vector2.ZERO,0.,100.,100.,false,"",0,0,false,state)
	near(guest.avatar_dash_left,1.5,"remote presentation/prediction receives dash")
	var legacy:PackedFloat32Array=packet[2];legacy.resize(9);packet[2]=legacy
	guest.apply_network_state(guest.global_position,Vector2.ZERO,0.,100.,100.,false,"",0,0,false,codec._decode_player_extension(packet))
	near(guest.avatar_dash_left,0.,"backward-compatible absent tail clears")
	codec.free();guest.free()
	p.set_meta("in_deep_water",true)
	var wet_dash:=speed_for(false)
	p.avatar_dash_left=0.
	near(speed_for(false),wet_dash,"dash does not bypass water")
	p.remove_meta("in_deep_water")
	p.grant_avatar_dash()
	for i in 16:p._advance_avatar_perks(.1)
	near(speed_for(false),walk,"dash expires")
	p.grant_avatar_dash();p.die()
	near(p.avatar_dash_left,0.,"death clears dash")
	p.resurrect(100.,Vector2(200.,200.))
	near(p.avatar_dash_left,0.,"respawn clears dash")

func firing_reload()->void:
	var w:=equip("xm177","a",0,"xm177_a1",false)
	var walk:=speed_for(false);var sprint:=speed_for(true)
	w=equip("xm177","a",2,"xm177_a2")
	ck("xm177_a1" in w.branch_perk_ids,"both purchased perk IDs")
	near(speed_for(true),sprint,"no sprint bonus without actual shot")
	near(actual_reload(w),w.reload_time,"no reload bonus before kill")
	ck(not hit(w,50.,true).is_dead and p.avatar_reload_left==0.0,"nonlethal does not grant reload window")
	near(speed_for(false),walk,"actual shot no bonus walking")
	near(speed_for(true),sprint*1.12,"actual shot plus sprint")
	for i in 3:p._advance_avatar_perks(.1)
	near(speed_for(true),sprint,"actual shot window expires")
	ck(hit(w,5.,true).is_dead and is_equal_approx(p.avatar_reload_left,5.),"authoritative kill grants reload window")
	near(actual_reload(w),w.reload_time*.5,"actual reload half duration")
	for i in 51:p._advance_avatar_perks(.1)
	near(actual_reload(w),w.reload_time,"reload window expires")
	hit(w,5.,true);p.die();p.resurrect(100.,Vector2(200.,200.))
	near(p.avatar_reload_left,0.,"death/respawn clears reload")
	near(actual_reload(w),w.reload_time,"no carryover after respawn")

func low_health()->void:
	var w:=equip("m14","b",3,"m14_b3")
	p.health=p.max_health*.40
	var q:=shot(w);if_valid_free(q)
	near(w.cooldown_timer,w.cooldown_time,"40 percent exact boundary normal")
	near(actual_reload(w),w.reload_time,"boundary normal reload")
	p.health=p.max_health*.39
	q=shot(w);if_valid_free(q)
	near(w.cooldown_timer,w.cooldown_time/1.4,"low health +40% game cadence")
	near(actual_reload(w),w.reload_time*.8,"low health reload duration")
	p.health=p.max_health
	q=shot(w);if_valid_free(q)
	near(w.cooldown_timer,w.cooldown_time,"healed normal again")
	w=equip("m1911","a",2,"m1911_a2")
	p.health=p.max_health*.35
	q=shot(w);if_valid_free(q)
	near(w.cooldown_timer,w.cooldown_time,"35 percent boundary")
	p.health=p.max_health*.34
	q=shot(w);if_valid_free(q)
	near(w.cooldown_timer,w.cooldown_time/1.5,"low health +50% game cadence")
	near(actual_reload(w),w.reload_time*.6,"low health reload −40%")
	w=equip("m1911","a",1,"m1911_a2",false)
	p.health=p.max_health*.1
	q=shot(w);if_valid_free(q)
	near(w.cooldown_timer,w.cooldown_time,"unearned low health cadence absent")
	near(actual_reload(w),w.reload_time,"unearned low health reload absent")
func if_valid_free(q:ProjectileBase)->void:
	if is_instance_valid(q):q.queue_free()
