class_name ProximityMine
extends Area2D

const ExplosionHelper = preload("res://weapons/explosion_helper.gd")

signal exploded(mine: ProximityMine, pos: Vector2)
signal armed_changed(is_armed: bool)

# AS2 CThing_Object_Mine.as + CThing_Weapon_Mine.as:
# mDamage = 100, mDetonateCounter = 2 * 25 = 2.0s countdown on trigger
@export var arming_time: float = 0.25
@export var detonation_delay: float = 2.0
@export var damage: float = 100.0
@export var explosion_radius: float = 64.0

var visual_replica:=false
var is_armed: bool = false
var is_triggered: bool = false
var is_exploded: bool = false
var current_arm_timer: float = 0.0
var detonate_timer: float = 0.0
var source_owner: Node2D = null
var bigger_bang: int = 0
var cluster_explode: int = 0

@onready var visual_root: Node2D = get_node_or_null("VisualRoot")
@onready var armed_indicator: Polygon2D = get_node_or_null("VisualRoot/ArmedIndicator")
@onready var mine_sprite: Sprite2D = get_node_or_null("VisualRoot/Sprite2D")
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")


var catalog_art: String=""
var configured_radius:=0.0
var game_effect_context:Dictionary={}

func _ready() -> void:
	if catalog_art=="claymore":
		var tex:=load("res://assets/weapons/held_hd/claymore.png") as Texture2D
		var spr:=get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
		if tex and spr:spr.texture=tex;spr.scale=Vector2.ONE*.12
	explosion_radius=configured_radius if configured_radius>0 else ExplosionHelper.compute_radius(damage)
	if mine_sprite and visual_root:
		var w:=mine_sprite.get_rect().size.x*absf(mine_sprite.scale.x)*.75
		GameGroundShadow.contact_only(visual_root,Vector2(0,3.),w,maxf(3.,w*.26))
	add_to_group("mines")
	add_to_group("objects")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if visual_replica:
		# This is only the existing blinking animation, never a local action.
		if is_triggered:detonate_timer=maxf(0.,detonate_timer-delta)
		if mine_sprite:mine_sprite.modulate=Color(1.5,.3,.3,1.) if is_triggered and int(detonate_timer*15.)%2==0 else Color.WHITE
		return
	if is_exploded:
		return

	if is_triggered:
		detonate_timer -= delta
		if mine_sprite:
			mine_sprite.modulate = Color(1.5, 0.3, 0.3, 1.0) if int(detonate_timer * 15.0) % 2 == 0 else Color.WHITE
		if detonate_timer <= 0.0:
			explode()
		return

	if not is_armed:
		current_arm_timer += delta
		if current_arm_timer >= arming_time:
			# Wait until the placer steps off the mine before arming (friendly fire is always on).
			if _is_owner_overlapping():
				return
			is_armed = true
			armed_changed.emit(true)
			if armed_indicator:
				armed_indicator.color = Color(1.0, 0.1, 0.1, 1.0)
			if mine_sprite and catalog_art not in ["claymore", "mission"]:
				var armed_tex = load("res://assets/sprites/objects/mine_armed.png")
				if armed_tex:
					mine_sprite.texture = armed_tex

			for body in get_overlapping_bodies():
				if _is_valid_trigger(body):
					_trigger_detonation()
					return


func _on_body_entered(body: Node2D) -> void:
	if visual_replica or is_exploded or is_triggered or not is_armed:
		return

	if _is_valid_trigger(body):
		_trigger_detonation()


func _on_area_entered(area: Area2D) -> void:
	if visual_replica or is_exploded:
		return
	var parent:=area.get_parent()
	if bool(game_effect_context.get("ignore_team_trigger",false)) and parent is PlayerEntity and (parent==source_owner or not _is_deathmatch_mode()):return
	if area.has_method("take_damage") or (parent and parent.has_method("take_damage")):
		explode()


func _is_deathmatch_mode() -> bool:
	if is_inside_tree() and get_tree() and get_tree().current_scene:
		var scene := get_tree().current_scene
		if "is_deathmatch" in scene:
			return bool(scene.is_deathmatch)
	return false


func _is_owner_overlapping() -> bool:
	if not is_instance_valid(source_owner):
		return false
	for body in get_overlapping_bodies():
		if body == source_owner:
			return true
	return false


func _is_valid_trigger(body: Node2D) -> bool:
	if body == self:
		return false
	if body is CreatureBase:
		if (body as CreatureBase).is_dead:
			return false
		# AS2 CThing_Object_Mine.as: mTestFlags = mCollide_Creature | (DeathMatch ? mCollide_Player : 0)
		if body.is_in_group("enemies") or body.is_in_group("zombies") or body.is_in_group("devils"):
			return true
		if body.is_in_group("players"):
			if bool(game_effect_context.get("ignore_team_trigger",false)) and (body==source_owner or not _is_deathmatch_mode()):return false
			return true
		return true
	return false


func _trigger_detonation() -> void:
	if visual_replica or is_triggered or is_exploded:
		return
	is_triggered = true
	detonate_timer = detonation_delay
	_play_detonate_sound()


func take_damage(_amount: float, attacker: Node = null, _knockback: Vector2 = Vector2.ZERO) -> void:
	if visual_replica or is_exploded:
		return
	if attacker is Node2D and source_owner == null:
		source_owner = attacker
	explode()


func explode() -> void:
	if visual_replica or is_exploded:
		return
	is_exploded = true

	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	_sync_object_upgrades()
	explosion_radius=configured_radius if configured_radius>0 else ExplosionHelper.compute_radius(damage)
	exploded.emit(self, global_position)

	ExplosionHelper.detonate(
		self,
		global_position,
		damage,
		explosion_radius,
		source_owner,
		bigger_bang,
		cluster_explode,
		true,
		game_effect_context
	)

	queue_free()


func _sync_object_upgrades() -> void:
	if not is_inside_tree() or not get_tree() or not get_tree().current_scene:
		return
	var scene := get_tree().current_scene
	if "upgrade_manager" in scene and scene.upgrade_manager and is_instance_valid(scene.upgrade_manager):
		var props: Dictionary = scene.upgrade_manager.get_object_upgrades("mine")
		if props.get("BiggerBang", false):
			bigger_bang = maxi(bigger_bang, 2)
		elif props.get("BigBang", false):
			bigger_bang = maxi(bigger_bang, 1)
		if props.get("ClusterExplode", false):
			cluster_explode = maxi(cluster_explode, 1)


func _play_detonate_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Object.Mine.Detonate.wav", 1.0)


func apply_network_presentation(state:PackedInt32Array)->void:
	if not visual_replica or state.size()!=3:return
	var flags:=state[0]
	var armed:=bool(flags&1);var triggered:=bool(flags&2)
	if mine_sprite and (armed!=is_armed or catalog_art=="mission"):
		if catalog_art=="mission":
			mine_sprite.texture=preload("res://assets/missions/mine.svg");mine_sprite.scale=Vector2.ONE*.16
		elif catalog_art!="claymore":
			mine_sprite.texture=preload("res://assets/sprites/objects/mine_armed.png") if armed else preload("res://assets/sprites/objects/mine.png")
	if triggered and not is_triggered:_play_detonate_sound()
	is_armed=armed;is_triggered=triggered;detonate_timer=maxf(0.,float(state[2])*.001)
