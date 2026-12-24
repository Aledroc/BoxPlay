extends Node2D
var errors:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:errors.append(msg)
func _ready()->void:
	for data in [["pistol",.06,.30],["uzi",.095,.24],["shotgun",.15,.36],["railgun",.06,.30]]:
		var typ:String=data[0];var core:float=data[1];var tail:float=data[2]
		check(is_equal_approx(MuzzleFlashEffect.light_energy_at(0.,core,tail),1.),"Intense initial flash")
		var previous:=1.
		for i in range(31):
			var time:=(core+tail)*float(i)/30.
			var energy:=MuzzleFlashEffect.light_energy_at(time,core,tail)
			check(energy<=previous+.001 and energy>=0.,"Monotonic afterglow "+typ);previous=energy
		check(MuzzleFlashEffect.light_energy_at(core+.07,core,tail)>.20,"Afterglow remains visible after flash core "+typ)
		check(MuzzleFlashEffect.light_energy_at(core+tail,core,tail)<.001,"Light fully disappears "+typ)
		var fx:=MuzzleFlashEffect.new();fx.weapon_type=typ;fx.duration=core;add_child(fx);fx.set_process(false)
		fx._process(core+.015)
		check(fx._core_finished and not fx._sprite.visible,"Original visual flash is off, light tail stays "+typ)
		check(is_instance_valid(fx._light) and fx._light.energy>.20 and not fx.is_queued_for_deletion(),"Real point light survives beyond visual flash "+typ)
		fx._process(tail)
		check(fx.is_queued_for_deletion(),"Light node self-cleans "+typ)
		await get_tree().process_frame
	var mount:=Marker2D.new();add_child(mount);var fx:=MuzzleFlashEffect.new();fx.mount_aligned=true;fx.weapon_type="uzi";mount.add_child(fx);fx.set_process(false);fx._process(.09);mount.position=Vector2(70.,-20.)
	check(fx._core_finished and fx.global_position==mount.global_position and fx._light.energy>.20,"Mech afterglow stays attached to its own game socket")
	fx._process(.40);await get_tree().process_frame
	for e in errors:push_error(e)
	if errors.is_empty():print("PASS visual afterglow: four styles, monotonically decaying actual point light after core, attached mech tail, cleanup")
	get_tree().quit(0 if errors.is_empty() else 1)
