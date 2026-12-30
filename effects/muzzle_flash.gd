class_name MuzzleFlashEffect
extends Node2D

const FLAME_JET_SCRIPT := preload("res://effects/flame_jet.gd")
const FLASH_TEXTURES := {
	"pistol": preload("res://assets/effects/muzzle_flash_pistol.png"),
	"shotgun": preload("res://assets/effects/muzzle_flash_shotgun.png"),
	"uzi": preload("res://assets/effects/muzzle_flash_uzi.png"),
	"railgun": preload("res://assets/effects/muzzle_flash_railgun.png"),
}

@export var weapon_type: String = "pistol"
@export var duration: float = 0.06
@export var mount_aligned:bool=false
@export var tint: Color = Color.TRANSPARENT
var _elapsed: float = 0.0
var _sprite: Sprite2D = null
var _light:LocalLight
var _light_tail:=.26
var _core_finished:=false
var _actor_aligned:=false
var _actor_tip_valid:=false
var _actor_core_drawn:=false
var _actor_ref:WeakRef
var _actor_weapon_id:=""
var _actor_secondary:=false
var _weapon_type_lower: String = "pistol"
var _is_heavy: bool = false
var _outer_poly: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _mid_poly: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _core_poly: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

func follow_actor_visual(actor:PlayerEntity,wid:String,secondary:bool=false)->void:
	mount_aligned=true
	_actor_aligned=true
	_actor_ref=weakref(actor)
	_actor_weapon_id=wid
	_actor_secondary=secondary
	if wid=="flamethrower_m2a1":duration=.13
	# The held sprite deliberately has interpolation disabled. Match its
	# presentation mode and update after its pose controller.
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority=100

func sync_actor_visual()->void:
	if not _actor_aligned or _core_finished:return
	var actor:=_actor_ref.get_ref() as PlayerEntity if _actor_ref else null
	_actor_tip_valid=false
	if not is_instance_valid(actor) or not is_instance_valid(actor.visual_root) or not actor.visual_root.has_method("drawn_weapon_flash_pose"):return
	var pose:Dictionary=actor.visual_root.drawn_weapon_flash_pose(_actor_weapon_id,_actor_secondary)
	if pose.is_empty():return
	_actor_tip_valid=true
	global_position=pose.position
	global_rotation=float(pose.angle)



func set_tint(c: Color) -> void:
	tint = c
	var has_tint := tint.a > 0.01
	var dim := clampf(tint.a, 0.15, 1.0)
	if is_instance_valid(_sprite) and has_tint:
		_sprite.modulate = Color(tint.r, tint.g, tint.b, dim)
	if is_instance_valid(_light) and has_tint:
		_light.color = Color(tint.r, tint.g, tint.b, 1.0)
	if mount_aligned:
		queue_redraw()


const MAX_ACTIVE_FLASHES := 12

func _ready() -> void:
	add_to_group("active_muzzle_flashes")
	var active := get_tree().get_nodes_in_group("active_muzzle_flashes")
	if active.size() > MAX_ACTIVE_FLASHES:
		for old in active:
			if old != self and not old.is_queued_for_deletion():
				old.queue_free()
				break
	top_level = not mount_aligned or _actor_aligned
	z_as_relative = mount_aligned and not _actor_aligned
	z_index = 0 if mount_aligned and not _actor_aligned else 8
	_weapon_type_lower = weapon_type.to_lower()
	_is_heavy = _weapon_type_lower == "shotgun"
	# Keep the visual core brief; illuminate the surroundings after it has vanished.
	_light_tail=.36 if _is_heavy else .24 if _weapon_type_lower=="uzi" else .30
	var warm:=Color(.50,.73,1.0) if _weapon_type_lower=="railgun" else Color(1,.73,.35)
	if tint.a > 0.01:
		warm = Color(tint.r, tint.g, tint.b, 1.0)
	_light=LocalLight.attach(self,warm,125.0 if _is_heavy else 95.0,1.0)
	# A mech's attached effect is an animated local-space shape, not a
	# detached decal. Its parent is the moving visual output socket.
	if mount_aligned:
		sync_actor_visual()
		queue_redraw()
		return
	_sprite = Sprite2D.new()
	_sprite.texture = FLASH_TEXTURES.get(_weapon_type_lower, FLASH_TEXTURES["pistol"])
	_sprite.centered = false
	# SWF bounds: x=[-30, 45.9], y=[-29.9, 30.1] (+blur)
	_sprite.offset = Vector2(-35.0, -35.0)
	_sprite.scale = Vector2(0.55, 0.55)
	if tint.a > 0.01:
		_sprite.modulate = Color(tint.r, tint.g, tint.b, clampf(tint.a, 0.15, 1.0))
	add_child(_sprite)


func _draw() -> void:
	if not mount_aligned or _core_finished or (_actor_aligned and not _actor_tip_valid):return
	var t:=clampf(_elapsed/maxf(duration,.001),0.,1.)
	if _actor_aligned and not _actor_core_drawn:
		# Even on a slow rendering frame show one short real attached core.
		t=minf(t,.62);_actor_core_drawn=true
	if _actor_weapon_id=="flamethrower_m2a1":
		var actor:=_actor_ref.get_ref() as PlayerEntity
		var blue:=is_instance_valid(actor) and is_instance_valid(actor.active_weapon) and actor.active_weapon.branch_id=="b"
		FLAME_JET_SCRIPT.draw_jet(self,Vector2.ZERO,49.,Time.get_ticks_msec()*.001,blue,1.-smoothstep(.66,1.,t))
		return
	var heavy:=_is_heavy
	var length:=lerpf(29.0 if heavy else 20.0,8.0,t)
	var width:=lerpf(10.0 if heavy else 4.8,1.8,t)
	var a:=pow(1.-t,.75)
	var c_outer := Color(1.,.51,.12,a*.86)
	var c_mid := Color(1.,.89,.52,a)
	var c_core := Color(1.,.99,.86,a)
	var c_spark := Color(1.,.76,.36,(.7-t)*.9)
	if tint.a > 0.01:
		var dim := clampf(tint.a, 0.15, 1.0)
		var mid_rgb := tint.lerp(Color.WHITE, 0.45)
		var core_rgb := tint.lerp(Color.WHITE, 0.82)
		c_outer = Color(tint.r, tint.g, tint.b, a * 0.86 * dim)
		c_mid = Color(mid_rgb.r, mid_rgb.g, mid_rgb.b, a * dim)
		c_core = Color(core_rgb.r, core_rgb.g, core_rgb.b, a * dim)
		c_spark = Color(mid_rgb.r, mid_rgb.g, mid_rgb.b, (0.7 - t) * 0.9 * dim)
	# The rear point stays precisely on the local opening. The silhouette
	# grows forward then contracts; no independent world-space sprite.
	_outer_poly[0] = Vector2(-1.0, 0.0)
	_outer_poly[1] = Vector2(length * 0.20, -width * 0.30)
	_outer_poly[2] = Vector2(length * 0.45, -width)
	_outer_poly[3] = Vector2(length * 0.62, -width * 0.42)
	_outer_poly[4] = Vector2(length, 0.0)
	_outer_poly[5] = Vector2(length * 0.60, width * 0.32)
	_outer_poly[6] = Vector2(length * 0.38, width * 0.75)
	_outer_poly[7] = Vector2(length * 0.20, width * 0.26)
	draw_colored_polygon(_outer_poly, c_outer)

	_mid_poly[0] = Vector2(-0.8, 0.0)
	_mid_poly[1] = Vector2(length * 0.28, -width * 0.29)
	_mid_poly[2] = Vector2(length * 0.52, -width * 0.48)
	_mid_poly[3] = Vector2(length * 0.78, 0.0)
	_mid_poly[4] = Vector2(length * 0.46, width * 0.41)
	_mid_poly[5] = Vector2(length * 0.18, width * 0.22)
	draw_colored_polygon(_mid_poly, c_mid)

	_core_poly[0] = Vector2(-0.6, 0.0)
	_core_poly[1] = Vector2(length * 0.27, -width * 0.17)
	_core_poly[2] = Vector2(length * 0.59, 0.0)
	_core_poly[3] = Vector2(length * 0.24, width * 0.15)
	draw_colored_polygon(_core_poly, c_core)
	if heavy and t<.7:
		for side in [-1.,1.]:
			draw_line(Vector2(length*.40,width*.50*side),Vector2(length*.72,width*(.72+t*.7)*side),c_spark,1.2,true)


# Publicly testable local visual envelope. No projectile, damage, or audio changes.
static func light_energy_at(elapsed:float,core:float,tail:float)->float:
	var safe_core:=maxf(.001,core)
	if elapsed<=safe_core:return lerpf(1.,.48,smoothstep(0.,safe_core,elapsed))
	var u:=clampf((elapsed-safe_core)/maxf(.001,tail),0.,1.)
	return .48*pow(1.-u,1.55)


func _process(delta: float) -> void:
	if _actor_aligned and not _core_finished:sync_actor_visual()
	_elapsed += delta
	if _light:_light.energy=light_energy_at(_elapsed,duration,_light_tail)
	if _elapsed>=duration and not _core_finished:
		if _actor_aligned and not _actor_core_drawn and ((_actor_tip_valid and _elapsed<duration+.60) or _elapsed<duration+.25):
			queue_redraw();return
		_core_finished=true
		if _sprite:_sprite.hide()
		if mount_aligned:queue_redraw()
	elif mount_aligned and not _core_finished:queue_redraw()
	# No stale flash decal, no permanent light, and no needless tail when the
	# scene's existing LocalLight budget could not supply an emitter.
	if _elapsed>=duration+(_light_tail if is_instance_valid(_light) else 0.):queue_free()
