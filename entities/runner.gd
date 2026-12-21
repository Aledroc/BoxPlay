class_name RunnerEntity
extends ZombieEntity

## Runner (Бегун) — fast, fragile zombie unlocked at difficulty 3 (СЕРЖАНТ).
## Speed is x1.8 of base zombie (38.88 px/s), lower HP (60), lighter knockback mass.

func _init() -> void:
	super._init()
	monster_id = "runner"
	zombie_variant = "runner"
	armor_class = 0
	head_armor_class = 0
	add_to_group("runners")


func _ready() -> void:
	zombie_variant = "runner"
	monster_id = "runner"
	super._ready()
	add_to_group("runners")
