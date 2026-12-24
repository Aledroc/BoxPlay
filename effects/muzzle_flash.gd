class_name MuzzleFlashEffect
extends Node2D

const FLASH_TEXTURES := {
	"pistol": preload("res://assets/effects/muzzle_flash_pistol.png"),
	"shotgun": preload("res://assets/effects/muzzle_flash_shotgun.png"),
	"uzi": preload("res://assets/effects/muzzle_flash_uzi.png"),
	"railgun": preload("res://assets/effects/muzzle_flash_railgun.png"),
}

@export var weapon_type: String = "pistol"
@export var duration: float = 0.06
@export var mount_aligned:bool=false
var _elapsed: float = 0.0
var _sprite: Sprite2D = null
var _light:LocalLight
var _light_tail:=.26
var _core_finished:=false


func _ready() -> void:
	top_level = not mount_aligned
	z_as_relative = mount_aligned
	z_index = 0 if mount_aligned else 8
	# Keep the visual core brief; illuminate the surroundings after it has vanished.
	_light_tail=.36 if weapon_type.to_lower()=="shotgun" else .24 if weapon_type.to_lower()=="uzi" else .30
	var warm:=Color(.50,.73,1.0) if weapon_type.to_lower()=="railgun" else Color(1,.73,.35)
	_light=LocalLight.attach(self,warm,125.0 if weapon_type.to_lower()=="shotgun" else 95.0,1.0)
	# A mech's attached effect is an animated local-space shape, not a
	# detached decal. Its parent is the moving visual output socket.
	if mount_aligned:
		queue_redraw()
		return
	_sprite = Sprite2D.new()
	_sprite.texture = FLASH_TEXTURES.get(weapon_type.to_lower(), FLASH_TEXTURES["pistol"])
	_sprite.centered = false
	# SWF bounds: x=[-30, 45.9], y=[-29.9, 30.1] (+blur)
	_sprite.offset = Vector2(-35.0, -35.0)
	_sprite.scale = Vector2(0.55, 0.55)
	add_child(_sprite)


func _draw() -> void:
	if not mount_aligned or _core_finished:return
	var t:=clampf(_elapsed/maxf(duration,.001),0.,1.)
	var heavy:=weapon_type.to_lower()=="shotgun"
	var length:=lerpf(29.0 if heavy else 20.0,8.0,t)
	var width:=lerpf(10.0 if heavy else 4.8,1.8,t)
	var a:=pow(1.-t,.75)
	# The rear point stays precisely on the local opening. The silhouette
	# grows forward then contracts; no independent world-space sprite.
	draw_colored_polygon(PackedVector2Array([Vector2(-1,0),Vector2(length*.20,-width*.30),Vector2(length*.45,-width),Vector2(length*.62,-width*.42),Vector2(length,0),Vector2(length*.60,width*.32),Vector2(length*.38,width*.75),Vector2(length*.20,width*.26)]),Color(1.,.51,.12,a*.86))
	draw_colored_polygon(PackedVector2Array([Vector2(-.8,0),Vector2(length*.28,-width*.29),Vector2(length*.52,-width*.48),Vector2(length*.78,0),Vector2(length*.46,width*.41),Vector2(length*.18,width*.22)]),Color(1.,.89,.52,a))
	draw_colored_polygon(PackedVector2Array([Vector2(-.6,0),Vector2(length*.27,-width*.17),Vector2(length*.59,0),Vector2(length*.24,width*.15)]),Color(1.,.99,.86,a))
	if heavy and t<.7:
		for side in [-1.,1.]:
			draw_line(Vector2(length*.40,width*.50*side),Vector2(length*.72,width*(.72+t*.7)*side),Color(1.,.76,.36,(.7-t)*.9),1.2,true)


# Publicly testable local visual envelope. No projectile, damage, or audio changes.
static func light_energy_at(elapsed:float,core:float,tail:float)->float:
	var safe_core:=maxf(.001,core)
	if elapsed<=safe_core:return lerpf(1.,.48,smoothstep(0.,safe_core,elapsed))
	var u:=clampf((elapsed-safe_core)/maxf(.001,tail),0.,1.)
	return .48*pow(1.-u,1.55)


func _process(delta: float) -> void:
	_elapsed += delta
	if _light:_light.energy=light_energy_at(_elapsed,duration,_light_tail)
	if _elapsed>=duration and not _core_finished:
		_core_finished=true
		if _sprite:_sprite.hide()
		if mount_aligned:queue_redraw()
	elif mount_aligned and not _core_finished:queue_redraw()
	# No stale flash decal, no permanent light, and no needless tail when the
	# scene's existing LocalLight budget could not supply an emitter.
	if _elapsed>=duration+(_light_tail if is_instance_valid(_light) else 0.):queue_free()
