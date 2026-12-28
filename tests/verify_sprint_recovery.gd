extends Node
## Existing player input, stamina and movement. No combat systems exercised.
var failures:=0
func check(ok:bool,label:String)->void:
	print("SPRINT ",label," ok=",ok)
	if not ok:failures+=1

func _ready()->void:run.call_deferred()

func run()->void:
	var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
	p.player_index=1
	add_child(p)
	p.set_physics_process(false)
	await get_tree().physics_frame
	Input.action_press("p1_move_right")
	Input.action_press("p1_sprint")
	var starts:=0
	var last:=false
	var first_restart:=-1.
	var exhausted:=false
	for i in 600:
		p._update_stamina_and_dive(1./60.)
		if p.is_sprinting and not last:
			starts+=1
			if exhausted and first_restart<0.:first_restart=p.stamina
		if p.stamina<=0.:exhausted=true
		last=p.is_sprinting
	check(exhausted and starts==2 and first_restart>=24.5,"held sprint recovers once before a sustained second run")
	print("SPRINT_RECOVERY starts=",starts," reserve_at_restart=",first_restart)
	Input.action_release("p1_sprint")
	p._update_stamina_and_dive(.1)
	p.stamina=10.
	p.stamina_regen_delay_timer=0.
	Input.action_press("p1_sprint")
	p._update_stamina_and_dive(.1)
	check(not p.is_sprinting and p.stamina>10.,"short reserve recovers rather than flickering")
	Input.action_release("p1_move_right")
	Input.action_release("p1_sprint")
	var replica:=load("res://entities/player.tscn").instantiate() as PlayerEntity
	replica.player_index=2
	replica.is_network_puppet=true
	replica.is_local_network_player=true
	add_child(replica)
	replica.set_physics_process(false)
	replica.stamina=60.
	replica.set_prediction_input(Vector2.RIGHT,Vector2.RIGHT,1,true)
	var starts_run:=replica.is_sprinting
	replica.apply_network_state(Vector2.ZERO,Vector2.ZERO,0.,100.,100.,false,"",0,0,false,{"stamina":5.,"run":false})
	replica.set_prediction_input(Vector2.RIGHT,Vector2.RIGHT,2,true)
	var recovered_not_run:=not replica.is_sprinting
	replica.apply_network_state(Vector2.ZERO,Vector2.ZERO,0.,100.,100.,false,"",0,0,false,{"stamina":25.,"run":false})
	replica.set_prediction_input(Vector2.RIGHT,Vector2.RIGHT,3,true)
	var restarts:=replica.is_sprinting
	replica.set_prediction_input(Vector2.ZERO,Vector2.RIGHT,4,true)
	check(starts_run and recovered_not_run and restarts and not replica.is_sprinting,"LAN local prediction follows host recovery and idle input")
	print("SPRINT_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
