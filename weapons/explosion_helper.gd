extends RefCounted

const CELL_SIZE_PX: float = 32.0
const DAMAGE_GROUPS: Array[String] = ["players", "enemies", "zombies", "devils", "barrels", "objects", "fake_walls"]
static var _explosion_fx_scene: PackedScene = null
static var _grenade_scene: PackedScene = null
static var _shape_query: PhysicsShapeQueryParameters2D = null
static var _circle_shape: CircleShape2D = null


static func compute_radius(damage: float) -> float:
	# AS2 CThing_Effect_Explosion.as: mRange = 2 + max(mDamage - 100, 0) * 0.005 cells
	return (2.0 + maxf(damage - 100.0, 0.0) * 0.005) * CELL_SIZE_PX


static func detonate(
	origin_node: Node2D,
	pos: Vector2,
	damage: float,
	radius: float,
	source_owner: Node2D = null,
	bigger_bang: int = 0,
	cluster_explode: int = 0,
	play_sound: bool = true,
	game_effect:Dictionary={}
) -> void:
	if not origin_node or not is_instance_valid(origin_node) or not origin_node.is_inside_tree():
		return

	var tree := origin_node.get_tree()
	var world_2d := origin_node.get_world_2d()
	var parent_node := _find_fx_parent(origin_node)

	if play_sound and origin_node.has_node("/root/SoundManager"):
		var sm = origin_node.get_node("/root/SoundManager")
		sm.play_sound("Effect.Explosion.wav", 1.0)

	var nm:=origin_node.get_node_or_null("/root/NetworkManager")
	var is_lan_client: bool = nm != null and nm.is_client()
	if not is_lan_client:
		_apply_damage(tree, world_2d, origin_node, pos, damage, radius, source_owner,game_effect)
	var tint:Color=game_effect.get("smoke_color",Color.TRANSPARENT)
	var fx:=_spawn_explosion_fx(tree, parent_node, pos, radius,tint)
	# Replicate the actual impact art of the mech's game projectile, never
	# its damage calculation or a second local simulated explosion.
	var launch_ref:Variant=origin_node.get_meta("game_launch_host") if origin_node.has_meta("game_launch_host") else null
	var mech_impact:=origin_node is FurryMech or (launch_ref is WeakRef and launch_ref.get_ref() is FurryMech)
	if nm and nm.is_host() and tree != null and is_instance_valid(tree.current_scene) and tree.current_scene is WorldScene:
		# Generic snapshot sprites were not the actual game effect. Reuse the
		# bounded confirmed visual journal for all existing digital impacts.
		if is_instance_valid(fx):fx.set_meta("network_fx_replicated",true)
		tree.current_scene.broadcast_mech_visual("mech_impact_visual" if mech_impact else "object_impact_visual",{"pos":pos,"radius":radius,"sound":play_sound,"smoke_color":tint})

	# AS2 CThing_Effect_Explosion.as: mClusterExplode spawns 4 cluster shells
	if not is_lan_client and cluster_explode > 0 and tree:
		_spawn_cluster_shells(tree, parent_node, pos, damage, source_owner,game_effect)

	# AS2 CThing_Effect_Explosion.as: mBiggerBang spawns delayed sub-explosions offset by 1 cell (32 px)
	if not is_lan_client and bigger_bang > 0 and tree:
		_spawn_bigger_bang(tree, parent_node, pos, damage, radius, source_owner, bigger_bang,game_effect)


static func _find_fx_parent(origin_node: Node2D) -> Node:
	if origin_node.is_inside_tree() and origin_node.get_tree() and origin_node.get_tree().current_scene:
		var proj := origin_node.get_tree().current_scene.get_node_or_null("Projectiles")
		if proj:
			return proj
		return origin_node.get_tree().current_scene
	return origin_node.get_parent()


static func _apply_damage(
	tree: SceneTree,
	world_2d: World2D,
	excluded_node: Node2D,
	pos: Vector2,
	damage: float,
	radius: float,
	source_owner: Node2D,
	game_effect:Dictionary={}
) -> void:
	var handled_targets: Dictionary = {}

	if world_2d and world_2d.direct_space_state:
		var space_state := world_2d.direct_space_state
		if _shape_query == null:
			_circle_shape = CircleShape2D.new()
			_shape_query = PhysicsShapeQueryParameters2D.new()
			_shape_query.shape = _circle_shape
			_shape_query.collision_mask = 7 # Walls/Objects + Players + Enemies
		_circle_shape.radius = radius
		_shape_query.transform = Transform2D(0.0, pos)

		var results := space_state.intersect_shape(_shape_query, 64)
		for item in results:
			var collider = item.get("collider")
			if collider is Node2D and collider != excluded_node and is_instance_valid(collider) and not handled_targets.has(collider):
				_affect_target(collider as Node2D, pos, damage, radius, source_owner,game_effect)
				handled_targets[collider] = true

	if tree:
		var radius_sq := radius * radius
		for grp in DAMAGE_GROUPS:
			for node in tree.get_nodes_in_group(grp):
				if node is Node2D and node != excluded_node and is_instance_valid(node) and not handled_targets.has(node):
					if pos.distance_squared_to((node as Node2D).global_position) <= radius_sq:
						_affect_target(node as Node2D, pos, damage, radius, source_owner,game_effect)
						handled_targets[node] = true


static func _affect_target(
	target: Node2D,
	pos: Vector2,
	damage: float,
	radius: float,
	source_owner: Node2D,
	game_effect:Dictionary={}
) -> void:
	if not is_instance_valid(target) or not target.has_method("take_damage"):
		return
	if bool(target.get_meta("network_visual_puppet", false)):
		return
	var dist_sq := pos.distance_squared_to(target.global_position)
	if dist_sq > radius * radius:
		return
	var dist := sqrt(dist_sq)

	# AS2 CThing_Affect_Explosion.as:
	# ratio > 0.5 ? (ratio > 0.75 ? dmg * 0.5 : dmg * 0.75) : dmg
	var ratio := dist / maxf(radius, 1.0)
	var final_dmg := damage
	if ratio > 0.75:
		final_dmg = damage * 0.5
	elif ratio > 0.5:
		final_dmg = damage * 0.75

	var dir := (target.global_position - pos).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	# AS2 State_ExplosionHit: knockback clamped up to 0.3 cells/tick = 240 px/s
	var knockback := dir * (240.0 * (1.0 - ratio * 0.5))*clampf(float(game_effect.get("knockback",1.)),0.,4.)
	var safe_owner: Node2D = source_owner if is_instance_valid(source_owner) else null
	var protection:float=1.
	if target is PlayerEntity:
		var dm:bool=false
		var scene:=target.get_tree().current_scene if target.is_inside_tree() else null
		if is_instance_valid(scene) and "is_deathmatch" in scene:dm=bool(scene.is_deathmatch)
		if target==safe_owner:protection=clampf(float(game_effect.get("self_hp_scale",1.)),0.,1.)
		elif not dm:protection=clampf(float(game_effect.get("ally_hp_scale",1.)),0.,1.)
		if protection<=0.:return
		final_dmg*=protection;knockback*=protection
	if target is CreatureBase:
		var before:float=target.health
		if bool(game_effect.get("armor",false)):
			target.take_damage_info(DamageSystem.make_hit(final_dmg,int(game_effect.get("penetration",0)),DamageSystem.TYPE_EXPLOSIVE,safe_owner,DamageSystem.ZONE_BODY,dir,knockback,false))
		else:target.take_damage(final_dmg, safe_owner, knockback, "explosion")
		if target.health<before and not target.is_dead and protection>=1.:
			if bool(game_effect.get("burn",false)):target.apply_status(DamageSystem.STATUS_BURN,-1.,safe_owner)
			if bool(game_effect.get("poison",false)):target.apply_status(DamageSystem.STATUS_POISON,-1.,safe_owner)
	else:
		target.take_damage(final_dmg, safe_owner, knockback)


static func _spawn_explosion_fx(tree: SceneTree, parent_node: Node, pos: Vector2, radius: float,tint:Color=Color.TRANSPARENT) -> Node2D:
	if _explosion_fx_scene == null:
		_explosion_fx_scene = load("res://effects/explosion_fx.tscn")
	if not _explosion_fx_scene:return null
	var fx:Node2D = _explosion_fx_scene.instantiate()
	if not fx:return null
	fx.global_position = pos
	fx.set("max_radius", radius)
	if tint.a>0.:fx.set("smoke_tint",tint)
	if parent_node and is_instance_valid(parent_node):parent_node.add_child(fx)
	elif tree and tree.root:tree.root.add_child(fx)
	return fx

static func replay_network_visual(world:WorldScene,pos:Vector2,radius:float,play_sound:bool,tint:Color=Color.TRANSPARENT)->void:
	if not is_instance_valid(world) or not world.is_inside_tree() or world.get_tree() == null or not pos.is_finite() or not is_finite(radius):return
	var fx:=_spawn_explosion_fx(world.get_tree(),world.get_node_or_null("Projectiles"),pos,radius,tint)
	if is_instance_valid(fx):fx.set_meta("network_fx_replicated",true)
	var sm:=world.get_node_or_null("/root/SoundManager")
	var listener:=world._get_local_player()
	if play_sound and sm and is_instance_valid(listener):sm.play_sound_positional("Effect.Explosion.wav",listener.global_position,pos,800.,1.)


static func _spawn_bigger_bang(
	tree: SceneTree,
	parent_node: Node,
	pos: Vector2,
	damage: float,
	radius: float,
	source_owner: Node2D,
	bigger_bang: int,
	game_effect:Dictionary={}
) -> void:
	var parent_ref:WeakRef=weakref(parent_node) if is_instance_valid(parent_node) else null
	var owner_ref:WeakRef=weakref(source_owner) if is_instance_valid(source_owner) else null
	var step := TAU / (float(bigger_bang) * 1.5)
	var ang := 0.0
	while ang < TAU - 0.001:
		var jitter_ang := ang + randf_range(-step * 0.125, step * 0.125)
		var sub_pos := pos + Vector2.from_angle(jitter_ang) * CELL_SIZE_PX
		var delay_sec := float(2 + (randi() % 4)) / 25.0
		var timer := tree.create_timer(delay_sec)
		timer.timeout.connect(func():
			var parent:Node=parent_ref.get_ref() as Node if parent_ref else null
			if not is_instance_valid(parent) or not parent.is_inside_tree():
				return
			var p_tree := parent.get_tree()
			if p_tree == null:
				return
			var w2d := parent.get_viewport().find_world_2d() if parent.get_viewport() else null
			if parent.has_node("/root/SoundManager"):
				parent.get_node("/root/SoundManager").play_sound("Effect.Explosion.wav", 0.85)
			var p_nm:=parent.get_node_or_null("/root/NetworkManager")
			var safe_owner:Node2D=owner_ref.get_ref() as Node2D if owner_ref else null
			if p_nm==null or not p_nm.is_client():
				_apply_damage(p_tree, w2d, null, sub_pos, damage, radius, safe_owner,game_effect)
			var tint:Color=game_effect.get("smoke_color",Color.TRANSPARENT)
			var fx:=_spawn_explosion_fx(p_tree,parent,sub_pos,radius,tint)
			if is_instance_valid(p_tree.current_scene) and p_tree.current_scene is WorldScene and p_tree.current_scene._is_lan_host():
				if is_instance_valid(fx):fx.set_meta("network_fx_replicated",true)
				p_tree.current_scene.broadcast_mech_visual("object_impact_visual",{"pos":sub_pos,"radius":radius,"sound":true,"smoke_color":tint})
		)
		ang += step


static func _spawn_cluster_shells(
	tree: SceneTree,
	parent_node: Node,
	pos: Vector2,
	damage: float,
	source_owner: Node2D,
	game_effect:Dictionary={}
) -> void:
	if _grenade_scene == null:
		_grenade_scene = load("res://weapons/grenade_projectile.tscn")
	if not _grenade_scene:
		return
	var step := TAU / 4.0
	for i in range(4):
		var ang := float(i) * step + randf_range(-step * 0.25, step * 0.25)
		var shell = _grenade_scene.instantiate()
		if not shell:
			continue
		shell.global_position = pos
		if "direction" in shell:
			shell.direction = Vector2.from_angle(ang)
		if "speed" in shell:
			# AS2 CThing_Shot_ClusterShell: (0.05..0.10) cells/tick -> 40..80 px/s
			shell.speed = randf_range(40.0, 80.0)
		if "damage" in shell:
			shell.damage = damage
		if "explosion_radius" in shell:
			shell.explosion_radius = compute_radius(damage)
		if "fuse_time" in shell:
			shell.fuse_time = float(16 + (randi() % 8)) / 25.0
		if "source_owner" in shell:
			shell.source_owner = source_owner
		if "bigger_bang" in shell:
			shell.bigger_bang = 0
		if "cluster_explode" in shell:
			shell.cluster_explode = 0
		if "game_effect_context" in shell:shell.game_effect_context=game_effect.duplicate()
		if parent_node and is_instance_valid(parent_node):
			parent_node.add_child(shell)
		elif tree and tree.root:
			tree.root.add_child(shell)
