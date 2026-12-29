class_name SupplyPickup
extends Area2D

## Collectible supply crate matching AS2 Thing.Object.CThing_Object_Pickup.
## Respawns after 30.0s in Single/Coop or 10.0s in DeathMatch, unless
## configured as a temporary drop (delete_on_pickup = true).

signal picked_up(pickup: SupplyPickup, player: PlayerEntity, result: Dictionary)
signal respawned(pickup: SupplyPickup)

@export var respawn_time_coop: float = 30.0
@export var respawn_time_deathmatch: float = 10.0
@export var delete_on_pickup: bool = false
@export var temporary_lifetime: float = 0.0
@export var prefer_primary_inventory:=false

var is_available: bool = true
var respawn_timer: float = 0.0
var delete_timer: float = -1.0
var is_network_puppet: bool = false

# Shared operation delivery: a bounded stock of abstract game supply portions.
var shared_total:=0
var shared_stock:=0
var shared_reserved:=0
var shared_claimed:=0
var shared_hold:=0.
var shared_share_radius:=96.
var shared_medical:=false
const SHARED_ART=preload("res://assets/stratagems/visuals/supply_crate.svg")

func configure_shared_supply(total:int,slots:int,mods:Dictionary={}) -> void:
	shared_total=clampi(total,1,8);shared_stock=shared_total;shared_reserved=slots&15
	shared_claimed=0;shared_hold=25.;shared_medical=bool(mods.get("branch_perk_id","")=="resupply_a1")
	shared_share_radius=140. if str(mods.get("branch_perk_id",""))=="resupply_b1" else 96.
	prefer_primary_inventory=true;delete_on_pickup=true;set_delete_counter(120.)

func apply_shared_art()->void:
	if not is_in_group("shared_supply_depots"):add_to_group("shared_supply_depots")
	var art:=get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	if not is_instance_valid(art) or art.texture==SHARED_ART:return
	art.texture=SHARED_ART;art.region_enabled=false;art.scale=Vector2.ONE*.20;art.position.y=-20.
	if is_instance_valid(visual_root):GameGroundShadow.clear(visual_root);GameGroundShadow.attach(visual_root,art,"supplies",-2)

func shared_unclaimed(live:int)->int:
	return (shared_reserved&live&~shared_claimed&15) if shared_hold>0. else 0

func shared_can_take(slot:int,live:int)->bool:
	if shared_stock<=0 or not is_available or slot<1 or slot>4:return false
	var remaining:=shared_unclaimed(live);var bit:=1<<(slot-1);var count:=0
	for i in 4:count+=int(bool(remaining&(1<<i)))
	return bool(remaining&bit) or shared_stock>count

func shared_needs(p:PlayerEntity)->bool:
	return is_instance_valid(p) and not p.is_dead and (p.field_supply_available() or p.health<p.max_health-.01 or (shared_medical and (p.is_burning() or p.is_poisoned())))

func claim_shared(p:PlayerEntity,live:int)->bool:
	if is_network_puppet or not is_instance_valid(p) or p.is_dead or not shared_can_take(p.player_index,live) or not shared_needs(p):return false
	var nm:=get_node_or_null("/root/NetworkManager")
	if nm and nm.is_network_active() and nm.is_client():return false
	var result:Dictionary=p.apply_pickup(true)
	var before:=p.medkits;p.refill_medkits()
	var medical_changed:=false
	if shared_medical:
		if p.health<p.max_health-.01:p.health=p.max_health;p.health_changed.emit(p.health,p.max_health);medical_changed=true
		if p.is_burning():p.clear_status(DamageSystem.STATUS_BURN);medical_changed=true
		if p.is_poisoned():p.clear_status(DamageSystem.STATUS_POISON);medical_changed=true
	if not bool(result.get("applied",false)) and before==p.medkits and not medical_changed:return false
	shared_stock-=1;shared_claimed|=1<<(p.player_index-1)
	result["applied"]=true;result["medkits"]=p.medkits-before
	_play_pickup_sound()
	if nm and nm.is_network_active() and nm.is_host():nm.send_world_event("pickup_confirmed",{"slot":p.player_index})
	picked_up.emit(self,p,result)
	if shared_stock==0:is_available=false;visible=false;queue_free()
	return true

@onready var visual_root: Node2D = get_node_or_null("VisualRoot")
@onready var sprite: Sprite2D = get_node_or_null("VisualRoot/Sprite2D")
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")


func _init() -> void:
	add_to_group("pickups")


func _ready() -> void:
	add_to_group("pickups")
	monitorable = false
	var art:=get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	if art and visual_root:GameGroundShadow.attach(visual_root,art,"supplies",-2)
	if temporary_lifetime > 0.0 and delete_timer < 0.0:
		delete_timer = temporary_lifetime
	if shared_total>0:apply_shared_art();monitoring=false
	body_entered.connect(_on_body_entered)
	_update_process_state()


func _update_process_state() -> void:
	set_physics_process(not is_network_puppet and ((delete_on_pickup and delete_timer > 0.0) or not is_available))


func set_delete_counter(duration_sec: float) -> void:
	delete_on_pickup = true
	temporary_lifetime = maxf(duration_sec, 0.0)
	delete_timer = temporary_lifetime
	_update_process_state()


func _physics_process(delta: float) -> void:
	if is_network_puppet:
		return

	if shared_total>0:shared_hold=maxf(0.,shared_hold-delta)
	if delete_on_pickup and delete_timer > 0.0:
		delete_timer -= delta
		if delete_timer <= 0.0:
			is_available = false
			visible = false
			queue_free()
			return
		# AS2 CThing_Object_Pickup.as: fade out linearly during the final 1.0 second
		if delete_timer < 1.0:
			modulate.a = clampf(delete_timer, 0.0, 1.0)

	if not is_available:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			_set_available(true)
			respawned.emit(self)
			_check_overlapping_players()
		return


func _check_overlapping_players() -> void:
	if not is_available or is_network_puppet or shared_total>0:
		return
	for body in get_overlapping_bodies():
		if body is PlayerEntity and not (body as PlayerEntity).is_dead:
			_collect_by(body as PlayerEntity)
			if not is_available:return


func _on_body_entered(body: Node2D) -> void:
	if not is_available or is_network_puppet or shared_total>0:
		return
	if body is PlayerEntity and not (body as PlayerEntity).is_dead:
		_collect_by(body as PlayerEntity)


func _collect_by(player: PlayerEntity) -> void:
	if not is_available or is_network_puppet or shared_total>0 or not is_instance_valid(player) or player.is_dead:
		return
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.is_network_active() and nm.is_client():
		return

	var result: Dictionary = {}
	var field_cache:=bool(get_meta("field_cache",false))
	if field_cache:
		result=player.apply_field_supply()
		# A stocked operative may use a finite cache to refill the tier-three
		# repair pack once. No double receipt alongside ordinary supplies.
		if not bool(result.get("applied",false)):
			var mission:Node=player
			while is_instance_valid(mission) and not mission is MissionWorld:mission=mission.get_parent()
			if is_instance_valid(mission) and is_instance_valid(mission.field_packs) and mission.field_packs.try_refill_repair(player):result={"applied":true,"repair":1,"message":"Клёпка +1"}
		# A stocked operative must not waste a finite shared find.
		if not bool(result.get("applied",false)):return
	is_available = false
	if field_cache:pass
	elif has_meta("weapon_id"):
		var wid := str(get_meta("weapon_id"))
		var wep := MissionWorld._make_weapon(wid)
		if wep != null and player.has_method("equip_weapon"):
			if player.operation_slots_enabled:
				var equip_id:=str(get_meta("equipment_id",""))
				if str(StratagemData.get_stratagem(equip_id).get("weapon",""))!=wid or not player.equip_operation_support(wep):
					wep.queue_free()
					is_available = true
					return
			else:player.equip_weapon(wep)
			result = {
				"applied": true,
				"type": "weapon",
				"weapon_id": wid,
				"weapon_name": wep.weapon_name,
				"message": "Weapon: %s" % wep.weapon_name
			}
	elif player.has_method("apply_pickup"):
		result=player.apply_pickup(prefer_primary_inventory)
	if not field_cache and player.has_method("refill_medkits"):
		var before_medkits:=player.medkits
		player.refill_medkits()
		# Only ordinary operation crates require a real benefit. Weapon
		# pickups, field caches and the legacy arcade keep their own rules.
		if player.operation_slots_enabled and not has_meta("weapon_id"):
			var medkits_added:=player.medkits-before_medkits
			if medkits_added>0:
				if not bool(result.get("applied",false)):
					result={"applied":true,"type":"medkits","message":"Аптечки пополнены"}
				result["medkits"]=medkits_added
			if not bool(result.get("applied",false)):
				is_available=true
				return

	_play_pickup_sound()
	if nm and nm.is_network_active() and nm.is_host():
		nm.send_world_event("pickup_confirmed",{"slot":player.player_index})
	picked_up.emit(self, player, result)

	if delete_on_pickup:
		is_available = false
		visible = false
		queue_free()
		return

	_set_available(false)
	respawn_timer = respawn_time_deathmatch if _is_deathmatch_mode() else respawn_time_coop


func _set_available(avail: bool) -> void:
	is_available = avail
	visible = avail
	modulate.a = 1.0
	if avail:
		respawn_timer = 0.0
	_update_process_state()


func _is_deathmatch_mode() -> bool:
	var node: Node = get_parent()
	while node != null:
		if "is_deathmatch" in node:
			return bool(node.is_deathmatch)
		node = node.get_parent()
	if is_inside_tree() and get_tree() and get_tree().current_scene:
		var scene := get_tree().current_scene
		if "is_deathmatch" in scene:
			return bool(scene.is_deathmatch)
	if is_inside_tree() and has_node("/root/GameManager"):
		var gm := get_node("/root/GameManager")
		return gm.game_mode == GameManager.GameMode.DEATHMATCH
	return false


func _play_pickup_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm := get_node("/root/SoundManager")
		sm.play_sound(sm.SOUND_PICKUP, 1.0)
