extends Node2D
func pool(x:float)->BloodPoolEffect:
	var p:=BloodPoolEffect.new()
	p.fed_by_stream=true
	add_child(p)
	p.global_position=Vector2(x,90)
	p.deposit(p.global_position,4.)
	return p

func sum(p:BloodPoolEffect)->float:
	if p._settled:return p._settled_volume
	var mass:=0.
	for value in p._depth.values():mass+=value
	return mass

func _ready()->void:
	var a:=pool(90)
	var b:=pool(96)
	var far:=pool(360)
	a._join_neighbors()
	b._join_neighbors()
	assert(get_tree().get_nodes_in_group("spreading_pools").size()==3)
	var bridge:=pool(93)
	bridge._join_neighbors()
	assert(get_tree().get_nodes_in_group("spreading_pools").size()==2)
	assert(is_equal_approx(sum(bridge),12.))
	a.deposit(a.global_position,5.)
	assert(is_equal_approx(sum(bridge),17.))
	for i in 65:bridge._process(.05)
	assert(is_equal_approx(sum(bridge),17.))
	assert(bridge._settled_cells>3 and bridge._depth.is_empty() and not bridge.is_processing())
	assert(not bridge.can_receive_deposit() and not bridge.is_in_group("spreading_pools"))
	var fresh:=pool(96)
	fresh._join_neighbors()
	assert(is_equal_approx(sum(fresh),4.))
	fresh.deposit(fresh.global_position,2.)
	assert(is_equal_approx(sum(fresh),6.))
	assert(is_equal_approx(sum(bridge),17.))
	assert(is_equal_approx(sum(far),4.))
	print("PASS: wet merge conserves volume, settled image never wakes, new liquid remains independent")
	get_tree().quit()
