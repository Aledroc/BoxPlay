extends Node

## Regression guard for the smaller assets: old sound IDs and world footprints stay intact.
const LEGACY_SOUND_IDS := [
	"539_Creature.HitFloor.wav",
	"540_Creature.Player.Scream.1.wav",
	"541_Creature.Player.Scream.2.wav",
	"542_Creature.Zombie.Ambience.1.wav",
	"543_Creature.Zombie.Ambience.2.wav",
	"544_Creature.Zombie.Ambience.3.wav",
	"545_Creature.Zombie.Ambience.4.wav",
	"546_Creature.Zombie.Attack.wav",
	"547_Creature.Zombie.Hit.wav",
	"548_Effect.Explosion.wav",
	"549_Object.Barrel.Place.wav",
	"550_Object.Mine.Detonate.wav",
	"551_Object.Pickup.wav",
	"552_Shot.Grenade.Bounce.wav",
	"553_Shot.HitWall.1.wav",
	"554_Shot.HitWall.2.wav",
	"555_Shot.HitWall.3.wav",
	"556_Shot.Rocket.Fire.wav",
	"557_Weapon.Mine.Place.wav",
	"558_Weapon.Pistol.Fire.wav",
	"559_Weapon.Railgun.Fire.wav",
	"560_Weapon.Rocket.Fire.wav",
	"561_Weapon.ShotGun.Fire.wav",
	"562_Weapon.UZI.Fire.wav",
	"563_World.End.wav",
	"564_CLICK.wav"
]
var errors: Array[String] = []

func _check(condition: bool, message: String) -> void:
	if not condition:
		errors.append(message)

func _ready() -> void:
	for legacy in LEGACY_SOUND_IDS:
		var canonical: String = legacy.substr(4)
		var original := SoundManager.get_sound_stream(canonical)
		_check(original != null, "Canonical audio unavailable: " + canonical)
		_check(SoundManager.get_sound_stream(legacy) == original, "Legacy alias differs: " + legacy)
		_check(SoundManager.get_sound_stream(legacy.trim_suffix(".wav")) == original, "Legacy extensionless alias differs: " + legacy)
	for texture in [MissionWorld.TEX_HELICOPTER, MissionWorld.TEX_JEEP, MissionWorld.TEX_FLAG, MissionWorld.TEX_SAMPLES]:
		_check(texture.get_width() == 1024 and texture.get_height() == 1024, "Mission prop is oversized")
		_check(is_equal_approx(texture.get_width() * MissionWorld.PROP_SCALE, 153.6), "World footprint changed")
	_check(is_equal_approx(MissionWorld.TEX_HELICOPTER.get_width() * MissionWorld.HELI_SCALE, 153.6), "Helicopter footprint changed")
	for id in ["barrel", "grenade", "mine", "pistol", "railgun", "rocket", "shotgun", "uzi"]:
		var tex := load("res://assets/ui/weapons/%s.png" % id) as Texture2D
		_check(tex != null and tex.get_width() == 512 and tex.get_height() == 512, "Icon missing or oversized: " + id)
	for error in errors:
		push_error(error)
	if errors.is_empty():
		print("PASS: 26 canonical and legacy sound IDs, four unchanged mission prop footprints, eight menu icons")
	get_tree().quit(0 if errors.is_empty() else 1)
