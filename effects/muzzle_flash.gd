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
var _elapsed: float = 0.0
var _sprite: Sprite2D = null
var _light:LocalLight


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 8
	_sprite = Sprite2D.new()
	_sprite.texture = FLASH_TEXTURES.get(weapon_type.to_lower(), FLASH_TEXTURES["pistol"])
	_sprite.centered = false
	# SWF bounds: x=[-30, 45.9], y=[-29.9, 30.1] (+blur)
	_sprite.offset = Vector2(-35.0, -35.0)
	_sprite.scale = Vector2(0.55, 0.55)
	add_child(_sprite)
	var warm:=Color(.50,.73,1.0) if weapon_type.to_lower()=="railgun" else Color(1,.73,.35)
	_light=LocalLight.attach(self,warm,125.0 if weapon_type.to_lower()=="shotgun" else 95.0,1.0)


func _process(delta: float) -> void:
	_elapsed += delta
	if _light:
		_light.energy=1.0-clampf(_elapsed/duration,0,1)
	if _elapsed >= duration:
		queue_free()
