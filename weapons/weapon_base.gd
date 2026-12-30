class_name WeaponBase
extends Node2D

signal weapon_fired(weapon: WeaponBase)
signal ammo_changed(current_ammo: int, total_ammo: int)
signal weapon_empty(weapon: WeaponBase)
signal reload_started(weapon: WeaponBase, duration: float)
signal reload_finished(weapon: WeaponBase)
signal mag_changed(mag_ammo: int, mag_size: int, magazines_left: int)

const INFINITE_AMMO: int = 999999
const CELL_SIZE_PX: float = 32.0
const LOGIC_FPS: float = 25.0
const AVATAR_PERKS=preload("res://scripts/gameplay/avatar_weapon_perks.gd")

@export var weapon_id: String = "weapon"
@export var weapon_name: String = "Weapon"
@export var damage: float = 25.0
@export var fire_rate: float = 10.0 # frames at 25 FPS
@export var cooldown_time: float = 0.25 # seconds between shots
@export var is_auto: bool = false
@export var max_ammo: int = INFINITE_AMMO
@export var spread_angle: float = 0.0 # in radians or degrees
@export var range_px: float = 256.0 # 8 cells default
@export var weapon_category: String = "primary"
@export var penetration: int = 0
@export var ignores_armor: bool = false
@export var damage_type: String = "ballistic"
@export var pellets: int = 1
@export var mag_size: int = 0
@export var mag_count: int = -1
@export var reload_time: float = 1.5
@export var pierce_count: int = 0
@export var blast_radius: float = 0.0
@export var status_effect: String = ""
@export var is_silent: bool = false
var external_visual_flash:bool=false
# Optional virtual vehicle body occupied by the credited player.
var launch_host:CollisionObject2D=null
@export var move_speed_mult: float = 1.0
var data_applied: bool = false

var ammo: int = INFINITE_AMMO
var mag_ammo: int = 0
var magazines_left: int = -1
var is_reloading: bool = false:
	set(val):
		is_reloading = val
		if val:
			set_physics_process(true)
var reload_timer: float = 0.0
var cooldown_timer: float = 0.0:
	set(val):
		cooldown_timer = val
		if val > 0.0:
			set_physics_process(true)
var weapon_owner: Node2D = null
var wide_shot: int = 0
var bigger_bang: int = 0
var cluster_explode: int = 0

var _base_captured: bool = false
var _base_damage: float = 25.0
var _base_fire_rate: float = 10.0
var _base_max_ammo: int = INFINITE_AMMO
var _base_range_px: float = 256.0
var _base_reload_time:=1.5
var _base_spread_angle:=0.
var _base_move_speed_mult:=1.
var _base_penetration:=0
var _base_blast_radius:=0.
var _base_mag_count:=-1
var _base_mag_size:=0
var game_effect_time_mult:=1.0
var branch_id: String = ""
var branch_perk_id: String = ""
var branch_perk_ids:Array=[]
var game_slug_mode:=false
var game_pierce_targets:=0
var game_noise_radius:=0.
var tracer_color: Color = Color.TRANSPARENT
var smoke_color:Color=Color.TRANSPARENT
var burn_on_hit: bool = false
var poison_on_hit: bool = false
var knockback_mult: float = 1.0
var penetration_bonus: int = 0
var _applied_upgrades: Dictionary = {}
var _last_fire_attempt_tick: int = -1
var _semi_trigger_consumed:=false

@export var projectile_scene: PackedScene = null
var _game_action_scene_path: String = ""


func _init() -> void:
	ammo = max_ammo


func _ready() -> void:
	_capture_base_stats()
	if not data_applied and mag_size > 0:
		mag_ammo = mag_size
		magazines_left = -1 if mag_count < 0 else maxi(0, mag_count - 1)
		if mag_count >= 0:
			max_ammo = mag_size * mag_count
		ammo = max_ammo if mag_count < 0 else (mag_ammo + maxi(0, magazines_left) * mag_size)
		mag_changed.emit(mag_ammo, mag_size, magazines_left)
	else:
		ammo = max_ammo
	ammo_changed.emit(ammo, max_ammo)
	if get_parent() is Node2D:
		weapon_owner = get_parent()
	set_physics_process(cooldown_timer > 0.0 or is_reloading)


func _capture_base_stats() -> void:
	if _base_captured:
		return
	_base_captured = true
	_base_damage = damage
	_base_fire_rate = fire_rate
	_base_max_ammo = max_ammo
	_base_range_px = range_px
	_base_reload_time=reload_time;_base_spread_angle=spread_angle
	_base_move_speed_mult=move_speed_mult;_base_penetration=penetration;_base_blast_radius=blast_radius
	_base_mag_count=mag_count;_base_mag_size=mag_size


func apply_as2_upgrades(props: Dictionary) -> void:
	_capture_base_stats()
	if props.is_empty():
		return

	if props.get("FatalDamage", false):
		damage = _base_damage * 10.0
	elif props.get("QuadDamage", false):
		damage = _base_damage * 4.0
	elif props.get("DoubleDamage", false):
		damage = _base_damage * 2.0

	if props.get("RapidFire", false):
		fire_rate = maxf(roundf(_base_fire_rate / 4.0), 2.0)
		cooldown_time = fire_rate / LOGIC_FPS
		cooldown_timer = 0.0
		is_auto = true
	elif props.get("FastFire", false):
		is_auto = true

	if props.get("BiggerBang", false):
		bigger_bang = 2
	elif props.get("BigBang", false):
		bigger_bang = 1

	if props.get("ClusterExplode", false):
		cluster_explode = 1

	if props.get("WiderShot", false):
		wide_shot = 2
	elif props.get("WideShot", false):
		wide_shot = 1

	if props.get("InfinateAmmo", false) and not _applied_upgrades.get("InfinateAmmo", false):
		_applied_upgrades["InfinateAmmo"] = true
		max_ammo = INFINITE_AMMO
		ammo = INFINITE_AMMO
		ammo_changed.emit(ammo, max_ammo)
	elif props.get("QuadAmmo", false) and not _applied_upgrades.get("QuadAmmo", false):
		_applied_upgrades["QuadAmmo"] = true
		if _base_max_ammo != INFINITE_AMMO:
			max_ammo = _base_max_ammo * 4
			ammo = max_ammo
			ammo_changed.emit(ammo, max_ammo)
	elif props.get("DoubleAmmo", false) and not _applied_upgrades.get("DoubleAmmo", false):
		_applied_upgrades["DoubleAmmo"] = true
		if _base_max_ammo != INFINITE_AMMO:
			max_ammo = _base_max_ammo * 2
			ammo = max_ammo
			ammo_changed.emit(ammo, max_ammo)

	if props.get("InfinateRange", false):
		range_px = 100.0 * CELL_SIZE_PX
	elif props.get("LongShot", false):
		range_px = _base_range_px * 1.5


func is_dual_pistol()->bool:
	return weapon_id in ["pistol","m1911"] and branch_id=="b"

func apply_armory_upgrades(mods: Dictionary) -> void:
	_capture_base_stats()
	if mods.is_empty():
		return
	var dmg_mult := float(mods.get("damage_mult", 1.0))
	if dmg_mult != 1.0:
		damage = _base_damage * dmg_mult
	var fr_mult := float(mods.get("fire_rate_mult", 1.0))
	if fr_mult != 1.0:
		fire_rate = maxf(_base_fire_rate * fr_mult, 2.0)
		cooldown_time = maxf(fire_rate / LOGIC_FPS, 0.05)
	var range_mult := float(mods.get("range_mult", 1.0))
	if range_mult != 1.0:
		range_px = _base_range_px * range_mult
	var spread_mult := float(mods.get("spread_mult", 1.0))
	if spread_mult != 1.0:
		spread_angle = _base_spread_angle*spread_mult
	var reload_mult:=float(mods.get("reload_mult",1.0))
	if reload_mult!=1.:reload_time=maxf(.1,_base_reload_time*reload_mult)
	var movement_mult:=float(mods.get("movement_mult",1.0))
	var move_speed_bonus:=float(mods.get("move_speed_bonus",0.0))
	if movement_mult!=1. or move_speed_bonus!=0.:
		move_speed_mult=_base_move_speed_mult*movement_mult+move_speed_bonus
	var pen_bonus:=int(mods.get("penetration_bonus",0))
	penetration_bonus=pen_bonus
	if pen_bonus!=0:
		penetration=clampi(_base_penetration+pen_bonus,DamageSystem.ARMOR_NONE,DamageSystem.ARMOR_FORTIFIED)
	var blast_mult:=float(mods.get("blast_radius_mult",mods.get("blast_mult",1.0)))
	if blast_mult!=1.:blast_radius=_base_blast_radius*blast_mult
	if mods.has("knockback_mult"):
		knockback_mult=float(mods.get("knockback_mult",1.0))
	if mods.has("burn_on_hit"):
		burn_on_hit=bool(mods.get("burn_on_hit",false))
	if mods.has("poison_on_hit"):
		poison_on_hit=bool(mods.get("poison_on_hit",false))
	if mods.has("branch_id"):
		branch_id=str(mods.get("branch_id",""))
	branch_perk_id=str(mods.get("branch_perk_id",""))
	var raw_perks:Variant=mods.get("branch_perk_ids",[])
	branch_perk_ids=raw_perks.duplicate() if raw_perks is Array else []
	var sc:Variant=mods.get("smoke_color",Color.TRANSPARENT)
	smoke_color=sc if sc is Color else Color.TRANSPARENT
	var tc=mods.get("tracer_color",null)
	if tc is Color:
		tracer_color=tc
	elif tc is String and not str(tc).is_empty():
		tracer_color=Color(str(tc))
	else:
		var ac=mods.get("accent_color",null)
		if ac is Color:
			tracer_color=ac
		elif ac is String and not str(ac).is_empty():
			tracer_color=Color(str(ac))
	game_effect_time_mult=clampf(float(mods.get("effect_time_mult",1.0)),.5,2.)
	var ammo_mult:=float(mods.get("ammo_mult",1.0))
	var desired_mag:=int(mods.get("mag_size_override",0))
	var desired_total:=int(mods.get("ammo_total_override",0))
	if bool(mods.get("auto_fire",false)):is_auto=true
	var pellet_override:=int(mods.get("pellet_override",0))
	if pellet_override>0:pellets=pellet_override
	game_slug_mode=bool(mods.get("slug_mode",false))
	game_pierce_targets=int(mods.get("pierce_targets_override",0))
	game_noise_radius=float(mods.get("noise_radius_override",0.))
	if bool(mods.get("silent_mode",false)):is_silent=true
	if desired_mag<=0 and is_dual_pistol():desired_mag=14
	if desired_mag>0 and _base_mag_size>0:
		var spent:=maxi(0,mag_size-mag_ammo) if is_inside_tree() else 0
		var missing:=maxi(0,mag_count-1-magazines_left) if magazines_left>=0 and is_inside_tree() else 0
		mag_size=desired_mag
		mag_ammo=maxi(0,mag_size-spent)
		if _base_max_ammo!=INFINITE_AMMO and _base_mag_count>0:
			mag_count=maxi(1,roundi(float(_base_max_ammo)*ammo_mult/float(mag_size)))
			max_ammo=mag_count*mag_size;magazines_left=maxi(0,mag_count-1-missing)
			ammo=mag_ammo+magazines_left*mag_size
		mag_changed.emit(mag_ammo,mag_size,magazines_left);ammo_changed.emit(ammo,max_ammo)
	elif (ammo_mult!=1. or desired_total>0) and _base_max_ammo!=INFINITE_AMMO:
		# Reserve-only perks retain the original discrete magazine size.
		if _base_mag_size>0 and _base_mag_count>0:
			var old_mag_count:=mag_count
			var missing:=maxi(0,old_mag_count-1-magazines_left) if magazines_left>=0 and is_inside_tree() else 0
			mag_count=maxi(1,roundi(float(desired_total)/maxf(1.,float(_base_mag_size))) if desired_total>0 else roundi(float(_base_mag_count)*ammo_mult))
			mag_size=_base_mag_size
			max_ammo=mag_count*mag_size
			magazines_left=maxi(0,mag_count-1-missing)
			mag_ammo=mini(mag_ammo,mag_size) if is_inside_tree() else mag_size
			ammo=mag_ammo+magazines_left*mag_size
			mag_changed.emit(mag_ammo,mag_size,magazines_left)
		else:
			var consumed:=maxi(0,max_ammo-ammo)
			max_ammo=desired_total if desired_total>0 else maxi(1,roundi(float(_base_max_ammo)*ammo_mult))
			ammo=maxi(0,max_ammo-consumed)
		ammo_changed.emit(ammo,max_ammo)

	var bb_bonus := int(mods.get("bigger_bang_bonus", 0))
	if bb_bonus > 0:
		bigger_bang = maxi(bigger_bang, bb_bonus)
	var cluster := int(mods.get("cluster_explode", 0))
	if cluster > 0:
		cluster_explode = maxi(cluster_explode, cluster)


func _physics_process(delta: float) -> void:
	if cooldown_timer > 0.0:
		cooldown_timer = maxf(0.0, cooldown_timer - delta)
	if is_reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			reload_timer = 0.0
			is_reloading = false
			mag_ammo = mag_size
			if mag_count >= 0:
				ammo = mag_ammo + maxi(0, magazines_left) * mag_size
				ammo_changed.emit(ammo, max_ammo)
			mag_changed.emit(mag_ammo, mag_size, magazines_left)
			_play_reload_finish_sound()
			reload_finished.emit(self)
	if cooldown_timer <= 0.0 and not is_reloading:
		set_physics_process(false)


func uses_magazines() -> bool:
	return mag_size > 0


func can_fire() -> bool:
	if is_reloading:
		return false
	if cooldown_timer > 0.0:
		return false
	if is_empty():
		return false
	return true


func is_empty() -> bool:
	if uses_magazines():
		return mag_ammo <= 0
	if max_ammo == INFINITE_AMMO:
		return false
	return ammo <= 0


func start_reload() -> bool:
	if not uses_magazines() or is_reloading:
		return false
	if mag_ammo >= mag_size:
		return false
	if magazines_left == 0:
		return false
	# Discard remaining rounds in the partial magazine (§24.1).
	mag_ammo = 0
	if magazines_left > 0:
		magazines_left -= 1
	is_reloading = true
	reload_timer = AVATAR_PERKS.reload_duration(self,weapon_owner)
	if mag_count >= 0:
		ammo = maxi(0, magazines_left) * mag_size
		ammo_changed.emit(ammo, max_ammo)
	mag_changed.emit(mag_ammo, mag_size, magazines_left)
	_play_reload_start_sound()
	reload_started.emit(self, reload_timer)
	return true


func fire(from_pos: Vector2, direction: Vector2) -> bool:
	if is_inside_tree():
		var tick: int = Engine.get_physics_frames()
		if _last_fire_attempt_tick<0 or tick>_last_fire_attempt_tick+1:
			_semi_trigger_consumed=false
		_last_fire_attempt_tick=tick
		if not is_auto and _semi_trigger_consumed:return false

	if not can_fire():
		if is_reloading:return false
		if is_empty():
			if uses_magazines() and magazines_left != 0:
				start_reload()
			else:
				_semi_trigger_consumed=not is_auto
				_play_empty_click_sound()
				weapon_empty.emit(self)
		return false

	if not _spawn_projectiles(from_pos, direction):
		return false
	_semi_trigger_consumed=not is_auto

	cooldown_timer = AVATAR_PERKS.cooldown(self,weapon_owner)

	if uses_magazines():
		mag_ammo = maxi(0, mag_ammo - 1)
		if mag_count >= 0:
			ammo = mag_ammo + maxi(0, magazines_left) * mag_size
			ammo_changed.emit(ammo, max_ammo)
		mag_changed.emit(mag_ammo, mag_size, magazines_left)
		if mag_ammo <= 0 and magazines_left != 0:
			start_reload()
	elif max_ammo != INFINITE_AMMO:
		ammo = maxi(0, ammo - 1)
		ammo_changed.emit(ammo, max_ammo)

	_play_fire_sound()
	_spawn_visual_flash(from_pos,direction)
	_emit_weapon_noise(from_pos)
	weapon_fired.emit(self)
	return true


func _emit_weapon_noise(pos: Vector2) -> void:
	if not is_inside_tree():
		return
	if (is_silent or weapon_id=="crossbow") and game_noise_radius<=0.:
		return
	var scene := get_tree().current_scene
	if scene == null or not scene.has_method("report_noise"):
		return
	var amount := 2.0
	var radius := 450.0
	if weapon_id in ["shotgun", "ithaca_37", "tunnel_rat", "m60"] or pellets > 1:
		amount = 6.0
		radius = 520.0
	elif damage_type == "explosive" or blast_radius > 0.0 or weapon_category == WeaponData.CAT_HEAVY or weapon_id in ["rocket", "railgun", "m79", "m79_thumper", "blooper_m79", "m67", "m67_recoilless", "dynamite", "m26", "grenade", "flamethrower_m2a1"]:
		amount = 12.0
		radius = 650.0
	if game_noise_radius>0.:radius=game_noise_radius;amount=minf(amount,1.)
	scene.report_noise(pos, amount, radius)


func _spawn_visual_flash(pos:Vector2,dir:Vector2)->void:
	if not is_inside_tree() or not get_tree().current_scene or is_silent or external_visual_flash:
		return
	if weapon_id in ["grenade","barrel","mine","fake_wall","claymore","dynamite","m18_smoke","m26","m34_wp","crossbow"]:
		return
	var root:=get_tree().current_scene
	var fx:=MuzzleFlashEffect.new()
	fx.weapon_type="shotgun" if weapon_id in ["shotgun","ithaca_37"] else "uzi" if is_auto else weapon_id
	if weapon_owner is PlayerEntity:fx.follow_actor_visual(weapon_owner,weapon_id,weapon_owner.last_shot_dual_hand)
	root.add_child(fx)
	fx.global_position=pos
	fx.rotation=dir.angle()
	fx.sync_actor_visual()


# Host-only confirmation of successful game shot, using existing SFX.
func network_shot_feedback(pos:Vector2,dir:Vector2,sequence:int,input_seq:int)->Dictionary:
	var cue:="Weapon.%s.Fire.wav"%weapon_id
	const LEGACY={"pistol":"Weapon.Pistol.Fire.wav","uzi":"Weapon.UZI.Fire.wav","m60":"Weapon.UZI.Fire.wav","shotgun":"Weapon.ShotGun.Fire.wav","m79":"Weapon.ShotGun.Fire.wav","rocket":"Weapon.Rocket.Fire.wav","m67":"Weapon.Rocket.Fire.wav","railgun":"Weapon.Railgun.Fire.wav","flamethrower_m2a1":"Weapon.flamethrower_m2a1.Fire.wav","grenade":"CLICK.wav","mine":"Weapon.Mine.Place.wav","barrel":"Object.Barrel.Place.wav","fake_wall":"Object.Barrel.Place.wav"}
	if LEGACY.has(weapon_id):cue=LEGACY[weapon_id]
	elif not ResourceLoader.exists("res://assets/sounds/edited/"+cue):cue="Stratagem.Beacon.wav" if weapon_category==WeaponData.CAT_GRENADE else "Weapon.Pistol.Fire.wav"
	var visual:=not (is_silent or external_visual_flash or weapon_id in ["grenade","barrel","mine","fake_wall","claymore","dynamite","m18_smoke","m26","m34_wp","crossbow"])
	return {"id":weapon_id,"seq":sequence,"input_seq":input_seq,"pos":pos,"dir":dir,"cue":cue,"flash":visual,"style":"shotgun" if weapon_id in ["shotgun","ithaca_37"] else "uzi" if is_auto else weapon_id,"silent":is_silent,"tracer":projectile_scene!=null and projectile_scene.resource_path=="res://weapons/bullet.tscn","range":range_px,"dual_secondary":weapon_owner is PlayerEntity and weapon_owner.last_shot_dual_hand}


static func replay_network_feedback(root:Node,listener:PlayerEntity,actor:PlayerEntity,payload:Dictionary,include_tracer:bool=true)->void:
	if not is_instance_valid(root):return
	var pos:Vector2=payload.get("pos",Vector2.ZERO)
	var dir:=Vector2(payload.get("dir",Vector2.RIGHT)).normalized()
	if is_instance_valid(actor):
		actor.confirmed_shot_pose=.12
		if actor==listener:pos=actor.global_position+pos-Vector2(payload.get("actor_pos",actor.global_position))
	var sm:=root.get_node_or_null("/root/SoundManager")
	var cue:=str(payload.get("cue","Weapon.Pistol.Fire.wav"))
	if sm:
		if actor==listener:sm.play_sound(cue,.45 if bool(payload.get("silent",false)) else .90,.04)
		elif is_instance_valid(listener):sm.play_sound_positional(cue,listener.global_position,pos,800.,.45 if bool(payload.get("silent",false)) else .90)
	if bool(payload.get("flash",false)):
		var fx:=MuzzleFlashEffect.new();fx.weapon_type=str(payload.get("style","pistol"));fx.set_meta("net_shot_slot",int(payload.get("slot",0)))
		if is_instance_valid(actor):fx.follow_actor_visual(actor,str(payload.get("id","")),bool(payload.get("dual_secondary",false)))
		root.add_child(fx);fx.global_position=pos;fx.rotation=dir.angle();fx.sync_actor_visual()
	if include_tracer and bool(payload.get("tracer",false)):
		var container:=root.get_node_or_null("Projectiles")
		if container:
			var b:=load("res://weapons/bullet.tscn").instantiate() as BulletProjectile
			b.set_meta("is_visual_only",true);b.set_meta("net_shot_slot",int(payload.get("slot",0)))
			var visual_pos:=pos
			if is_instance_valid(actor) and is_instance_valid(actor.visual_root) and actor.visual_root.has_method("drawn_weapon_flash_pose"):
				var pose:Dictionary=actor.visual_root.drawn_weapon_flash_pose(str(payload.get("id","")))
				if pose.has("position"):visual_pos=Vector2(pose.position)
			b.global_position=visual_pos;b.direction=dir;b.source_owner=actor;b.collision_layer=0;b.collision_mask=1
			b.max_range=float(payload.get("range",256.));b.projectile_visual_id=str(payload.get("id","pistol"))
			container.add_child(b)


func apply_weapon_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	weapon_id = String(data.get("id", weapon_id))
	weapon_name = String(data.get("name", weapon_name))
	weapon_category = String(data.get("category", weapon_category))
	penetration = int(data.get("penetration", 0))
	ignores_armor = bool(data.get("ignores_armor", false))
	damage = float(data.get("damage", damage))
	damage_type = String(data.get("damage_type", "ballistic"))
	pellets = maxi(1, int(data.get("pellets", 1)))
	var rpm: float = float(data.get("rpm", 120.0))
	cooldown_time = WeaponData.get_cooldown_from_rpm(rpm)
	fire_rate = cooldown_time * LOGIC_FPS
	is_auto = bool(data.get("is_auto", false))
	mag_size = int(data.get("mag_size", 1))
	mag_count = int(data.get("mag_count", -1))
	reload_time = float(data.get("reload_time", 1.5))
	max_ammo = WeaponData.get_total_ammo(data)
	ammo = max_ammo
	if mag_size > 0:
		mag_ammo = mag_size
		magazines_left = -1 if mag_count < 0 else maxi(0, mag_count - 1)
		is_reloading = false
		reload_timer = 0.0
		mag_changed.emit(mag_ammo, mag_size, magazines_left)
	spread_angle = deg_to_rad(float(data.get("spread_deg", 0.0)))
	range_px = float(data.get("range_px", range_px))
	pierce_count = int(data.get("pierce_count", 0))
	blast_radius = float(data.get("blast_radius", 0.0))
	status_effect = String(data.get("status", ""))
	is_silent = bool(data.get("silent", false))
	move_speed_mult = float(data.get("move_speed_mult", 1.0))
	if projectile_scene == null:
		set_game_action_scene("res://weapons/bullet.tscn")
	data_applied = true
	_base_captured = false
	_capture_base_stats()
	ammo_changed.emit(ammo, max_ammo)


# Game scene resources must be resolved at runtime. A cyclic editor
# preload can leave a PackedScene object that cannot instantiate.
func set_game_action_scene(path:String)->void:
	_game_action_scene_path=path
	projectile_scene=load(path) as PackedScene

func _ensure_game_action_scene()->bool:
	if projectile_scene and projectile_scene.can_instantiate():return true
	var path:=projectile_scene.resource_path if projectile_scene and not projectile_scene.resource_path.is_empty() else _game_action_scene_path
	if path.is_empty():return false
	projectile_scene=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	return projectile_scene!=null and projectile_scene.can_instantiate()

func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not _ensure_game_action_scene():return false
	if projectile_scene:
		var count: int = maxi(1, pellets)
		var base_dir: Vector2 = direction.normalized()
		for _i in range(count):
			var proj = projectile_scene.instantiate()
			# Catalog items keep the documented stats and use the existing
			# correct in-game visual/effect class rather than a generic bullet.
			if proj is GrenadeProjectile:
				proj.branch_id=branch_id;proj.branch_snapshot_locked=true
				proj.catalog_id=weapon_id
				proj.configured_radius=blast_radius
				proj.game_effect_time_mult=game_effect_time_mult
				proj.bigger_bang=bigger_bang;proj.cluster_explode=cluster_explode
				if weapon_id=="dynamite":proj.fuse_time=3.0
				elif weapon_id in ["m79_thumper","blooper_m79"]:proj.fuse_time=.75
			elif proj is RocketProjectile:
				proj.configured_radius=blast_radius;proj.bigger_bang=bigger_bang;proj.cluster_explode=cluster_explode
			elif proj is FireballProjectile:
				proj.scorches_vegetation=true
				proj.localized_hits=true
				if weapon_id=="flare_gun":proj.flare_visual=true
			elif proj is ProximityMine:
				if blast_radius>0.0:proj.configured_radius=blast_radius
				proj.catalog_art=weapon_id;proj.bigger_bang=bigger_bang;proj.cluster_explode=cluster_explode
			if proj is ProjectileBase:
				proj.penetration_bonus=penetration_bonus
				if game_pierce_targets>0:proj.game_pierce_targets=game_pierce_targets
				proj.burn_on_hit=proj.burn_on_hit or burn_on_hit
				proj.poison_on_hit=proj.poison_on_hit or poison_on_hit
				proj.knockback_mult=knockback_mult
				if tracer_color.a>.01 and proj.tracer_color.a<=.01:proj.tracer_color=tracer_color
			if "projectile_visual_id" in proj:proj.projectile_visual_id=weapon_id
			if "damage" in proj:
				proj.damage = damage*3.5 if game_slug_mode else damage
			if "penetration" in proj:
				proj.penetration = penetration
			if "damage_type" in proj:
				proj.damage_type = damage_type
			if "status_effect" in proj:
				proj.status_effect = status_effect
			if "direction" in proj:
				var aim_dir: Vector2 = base_dir
				var spread_mult: float = 1.0
				if weapon_owner != null and weapon_owner.has_method("get_spread_multiplier"):
					spread_mult = float(weapon_owner.get_spread_multiplier())
				var eff_spread: float = spread_angle * spread_mult
				if count > 1 or eff_spread > 0.0:
					aim_dir = aim_dir.rotated(randf_range(-eff_spread, eff_spread))
				if weapon_owner != null and "fever_timer" in weapon_owner and float(weapon_owner.fever_timer) > 0.0:
					var extra: float = eff_spread * 0.4 if eff_spread > 0.0 else 0.18
					aim_dir = aim_dir.rotated(randf_range(-extra, extra))
				proj.direction = aim_dir
			if "max_range" in proj and range_px > 0.0:
				proj.max_range = range_px
			proj.global_position=from_pos+direction.normalized()*16.0 if proj is ProximityMine else from_pos
			if "source_owner" in proj:
				proj.source_owner = weapon_owner
			_add_projectile_to_world(proj)
	return true


func _game_effect_payload()->Dictionary:
	var payload:Dictionary={"armor":WeaponData.has_weapon(weapon_id) and damage_type=="explosive","penetration":penetration,"knockback":knockback_mult,"burn":burn_on_hit,"poison":poison_on_hit,"smoke_color":smoke_color}
	if weapon_owner is PlayerEntity:
		# Fictional co-op protection is a property of the paid in-game perk.
		if "blooper_a1" in branch_perk_ids:payload["self_hp_scale"]=0.
		if "blooper_b1" in branch_perk_ids:payload["self_hp_scale"]=.2;payload["ally_hp_scale"]=.2
		if "m79_b2" in branch_perk_ids:payload["ally_hp_scale"]=.25
		if "claymore_a1" in branch_perk_ids:
			payload["ally_hp_scale"]=.15;payload["self_hp_scale"]=.15;payload["ignore_team_trigger"]=true
	return payload

func _add_projectile_to_world(proj: Node2D) -> void:
	if proj is ProjectileBase or proj is ProximityMine or proj is GrenadeProjectile or proj is RocketProjectile:proj.game_effect_context=_game_effect_payload()
	if proj is GrenadeProjectile:
		proj.game_support_perks=branch_perk_ids.duplicate()
		proj.branch_id=branch_id;proj.branch_snapshot_locked=true
		if proj.catalog_id.is_empty() and WeaponData.has_weapon(weapon_id):proj.catalog_id=WeaponData.resolve_id(weapon_id)
		if proj.configured_radius<=0. and blast_radius>0.:proj.configured_radius=blast_radius
	elif proj is RocketProjectile or proj is ProximityMine:
		if proj.configured_radius<=0. and blast_radius>0.:proj.configured_radius=blast_radius
	# Only the throwable visual/game-item scene receives a cursor destination.
	# Other digital projectiles and placed items keep their original behavior.
	if proj is GrenadeProjectile and weapon_owner is PlayerEntity:
		var point:Variant=weapon_owner.local_game_cursor_point()
		if point is Vector2:
			proj.set_game_cursor_destination(point,proj.global_position,range_px)
			proj.game_hand_arc=weapon_owner.operation_grenade==self
	if proj is BulletProjectile and weapon_owner is PlayerEntity and weapon_id!="crossbow":
		# Faster virtual bullet travel, not a change to rate, range or damage.
		proj.speed*=1.5
	if proj is FireballProjectile:proj.game_support_perks=branch_perk_ids.duplicate()
	if proj is ProjectileBase:
		preload("res://scripts/gameplay/conditional_weapon_perks.gd").attach(self,proj)
		if weapon_owner is PlayerEntity and "m1911_b3" in branch_perk_ids:
			var owner_ref:WeakRef=weakref(weapon_owner)
			proj.hit_target.connect(func(target:Node2D,_point:Vector2):
				var owner:=owner_ref.get_ref() as PlayerEntity
				if is_instance_valid(owner) and is_instance_valid(target) and target is CreatureBase and target.is_dead and target.is_in_group("enemies"):
					owner.grant_akimbo_momentum())
		proj.penetration=penetration
		proj.game_impact_tier=LimbImpactBalance.weapon_tier(weapon_id,weapon_category)
	if is_instance_valid(launch_host):proj.set_meta("game_launch_host",weakref(launch_host))
	if is_inside_tree() and get_tree().current_scene:
		var container := get_tree().current_scene.get_node_or_null("Projectiles")
		if container and (proj is Area2D or proj is Line2D):
			container.add_child(proj)
		else:
			var entities_node := get_tree().current_scene.get_node_or_null("Entities")
			if entities_node and not (proj is Area2D or proj is Line2D):
				entities_node.add_child(proj)
			else:
				get_tree().current_scene.add_child(proj)
	elif get_parent():
		get_parent().add_child(proj)
	else:
		add_child(proj)


func _play_fire_sound() -> void:
	# The 24 WeaponData instances are this base class, not the legacy
	# subclasses. Every catalogued game item now has its own existing-SFX mix.
	if not is_inside_tree() or not has_node("/root/SoundManager"):return
	var sm=get_node("/root/SoundManager")
	var cue:="Weapon.%s.Fire.wav"%weapon_id
	if ResourceLoader.exists("res://assets/sounds/edited/"+cue):
		sm.play_sound(cue,.45 if is_silent else .91,.04)
	elif weapon_category==WeaponData.CAT_GRENADE:sm.play_sound("Stratagem.Beacon.wav",.72,.05)
	else:sm.play_sound(sm.SOUND_PISTOL_FIRE,.8,.05)

const SPECIAL_RELOADS := {
	"ithaca_37":"pump", "tunnel_rat":"pump", "shotgun":"pump",
	"sw_model_10":"cylinder", "m60":"belt", "crossbow":"bow",
	"blooper_m79":"break", "m79_thumper":"break", "flare_gun":"break"
}

func _reload_family()->String:
	if SPECIAL_RELOADS.has(weapon_id):
		return SPECIAL_RELOADS[weapon_id]
	# Legacy instances did not set the modern category: use the actual game
	# catalogue where available, then map only the old presentation families.
	var catalog:=WeaponData.get_weapon(weapon_id)
	var category:=str(catalog.get("category",weapon_category))
	if weapon_id in ["rocket","railgun"]:category=WeaponData.CAT_HEAVY
	elif weapon_id in ["grenade","mine","barrel","fake_wall"]:category=WeaponData.CAT_GRENADE
	match category:
		WeaponData.CAT_HEAVY:return "heavy"
		WeaponData.CAT_SECONDARY:return "sidearm"
		WeaponData.CAT_GRENADE:return "throwable"
		_:return "rifle"

static func _reload_cue(family:String,finished:bool,sm:Node)->String:
	var cue:="Weapon.Reload.%s.%s.wav"%[family,"Finish" if finished else "Start"]
	return cue if ResourceLoader.exists("res://assets/sounds/edited/"+cue) else (sm.SOUND_RELOAD_FINISH if finished else sm.SOUND_RELOAD_START)

static func replay_reload_feedback(scene:Node,listener:PlayerEntity,payload:Dictionary)->void:
	if not is_instance_valid(scene) or not is_instance_valid(listener):return
	var family:=str(payload.get("family",""));var pos:Vector2=payload.get("pos",Vector2.ZERO)
	if not pos.is_finite():return
	if family not in ["rifle","sidearm","heavy","throwable"] and not SPECIAL_RELOADS.values().has(family):return
	var sm:=scene.get_node_or_null("/root/SoundManager")
	if not sm:return
	var finished:=bool(payload.get("finished",false))
	sm.play_sound_positional(_reload_cue(family,finished,sm),listener.global_position,pos,310.,.9 if finished else .85)

func _play_reload_feedback(finished:bool)->void:
	if not is_inside_tree():return
	var sm:=get_node_or_null("/root/SoundManager")
	if not sm:return
	var family:=_reload_family()
	var scene:=get_tree().current_scene
	var nm:=get_node_or_null("/root/NetworkManager")
	if weapon_owner is PlayerEntity:
		# Replica weapons only display the authority's ammunition snapshot.
		# Do not invent a local start/finish while the host may reject it.
		if nm and nm.is_client() and weapon_owner.is_network_puppet:return
		var payload:Dictionary={"family":family,"finished":finished,"slot":weapon_owner.player_index,"pos":weapon_owner.global_position}
		var listener:PlayerEntity=scene.call("_get_local_player") if is_instance_valid(scene) and scene.has_method("_get_local_player") else null
		if is_instance_valid(listener):replay_reload_feedback(scene,listener,payload)
		else:sm.play_sound(_reload_cue(family,finished,sm),.9 if finished else .85,.06)
		if nm and nm.is_host() and is_instance_valid(listener):nm.send_world_event("player_reload",payload)
	else:sm.play_sound(_reload_cue(family,finished,sm),.9 if finished else .85,.06)

func _play_reload_start_sound()->void:
	_play_reload_feedback(false)

func _play_reload_finish_sound()->void:
	_play_reload_feedback(true)

func _play_empty_click_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound(sm.SOUND_EMPTY_CLICK, 0.7, 0.08)


func add_ammo(amount: int) -> void:
	if uses_magazines() and mag_count >= 0:
		var add_mags: int = maxi(1, int(ceili(float(amount) / float(mag_size))))
		magazines_left = mini(maxi(0, mag_count - 1), magazines_left + add_mags)
		ammo = mag_ammo + maxi(0, magazines_left) * mag_size
		ammo_changed.emit(ammo, max_ammo)
		mag_changed.emit(mag_ammo, mag_size, magazines_left)
		return
	if max_ammo == INFINITE_AMMO:
		return
	ammo = mini(max_ammo, ammo + amount)
	ammo_changed.emit(ammo, max_ammo)

# Operation supply crate replenishes the complete virtual inventory. Keep
# loaded/reserve counters consistent; even a one-magazine item can refill.
func refill_operation_supply()->int:
	if max_ammo<=0 or max_ammo==INFINITE_AMMO:return 0
	var before:=ammo
	if uses_magazines() and mag_count>=0:
		is_reloading=false;reload_timer=0.
		mag_ammo=mag_size;magazines_left=maxi(0,mag_count-1)
		ammo=mag_ammo+magazines_left*mag_size
		mag_changed.emit(mag_ammo,mag_size,magazines_left)
	else:
		ammo=max_ammo
	ammo_changed.emit(ammo,max_ammo)
	return maxi(0,ammo-before)



func reset_cooldown() -> void:
	cooldown_timer = 0.0
	_last_fire_attempt_tick = -1
	_semi_trigger_consumed=false
