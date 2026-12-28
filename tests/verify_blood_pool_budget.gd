extends Node2D
var failures:=0
var arena:Node2D
func check(ok:bool,label:String)->void:
	print("POOL_BUDGET ",label," ok=",ok)
	if not ok:failures+=1
func make_pool(i:int)->BloodPoolEffect:
	var pool:=BloodPoolEffect.new()
	pool.fed_by_stream=true;arena.add_child(pool)
	pool.global_position=Vector2(50+(i%8)*100,60+int(i/8)*100)
	if not pool.is_queued_for_deletion():
		pool.deposit(pool.global_position,5.)
		pool._render()
		pool.set_process(false)
	return pool
func _ready()->void:run.call_deferred()
func run()->void:
	arena=Node2D.new();add_child(arena)
	var original:Array[BloodPoolEffect]=[]
	for i in 16:original.append(make_pool(i))
	var first:=original[0]
	var before:=first.modulate.a
	var extra:=make_pool(16)
	if OS.get_cmdline_user_args().has("--baseline"):
		check(first.is_queued_for_deletion(),"original visible pool immediately evicted")
		get_tree().quit(0 if failures==0 else 1);return
	check(not first.is_queued_for_deletion() and first._budget_retiring and first._layer.visible and not first.is_processing() and is_equal_approx(first.modulate.a,before),"first field remains visible but stops expensive simulation")
	first._fade.custom_step(.15)
	check(first.modulate.a>0. and first.modulate.a<before and not first.can_receive_deposit(),"retiring field fades and is not woken")
	for i in range(17,20):make_pool(i)
	var denied:=make_pool(20)
	check(denied.is_queued_for_deletion() and get_tree().get_node_count_in_group("spreading_pools")==16 and get_tree().get_node_count_in_group("budget_fading_blood_pools")==4,"16 active plus 4 fading, no further allocation")
	for old in get_tree().get_nodes_in_group("budget_fading_blood_pools"):
		old._fade.custom_step(.5)
	await get_tree().process_frame
	await get_tree().process_frame
	check(get_tree().get_node_count_in_group("budget_fading_blood_pools")==0 and get_tree().get_node_count_in_group("spreading_pools")==16,"fade reserve fully reclaimed")
	var again:=make_pool(21)
	check(not again.is_queued_for_deletion() and again.can_receive_deposit() and extra.can_receive_deposit(),"new pool admitted after reserve clears")
	arena.queue_free()
	await get_tree().process_frame
	check(get_tree().get_node_count_in_group("budget_fading_blood_pools")==0 and get_tree().get_node_count_in_group("spreading_pools")==0,"scene cleanup")
	print("POOL_BUDGET_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
