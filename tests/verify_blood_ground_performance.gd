extends Node2D
# A fixed 16-pool workload without AI, game damage or pathfinding.
var failures:=0
func check(ok:bool,label:String)->void:
	print("BLOOD_GROUND ",label," ok=",ok)
	if not ok:failures+=1
func mass(p:BloodPoolEffect)->float:
	if p._settled:return p._settled_volume
	var sum:=0.
	for value:float in p._depth.values():sum+=value
	return sum
func _ready()->void:run.call_deferred()
func run()->void:
	seed(154)
	var pools:Array[BloodPoolEffect]=[]
	for i in 16:
		var p:=BloodPoolEffect.new()
		p.fed_by_stream=true;add_child(p);p.set_process(false);p.global_position=Vector2(80+(i%4)*200,80+int(i/4)*200)
		pools.append(p)
		for j in 17:p.deposit(p.global_position+Vector2.from_angle(j*2.39)*float(j%6)*3.,2.2)
	var signatures:Array=[]
	var elapsed:=Time.get_ticks_usec()
	for frame in 96:
		for p in pools:
			if p.is_queued_for_deletion():continue
			p._process(.05)
		if frame in [8,24,48,64,95]:
			var sample:Array=[]
			for p in pools:
				sample.append([p._depth.duplicate(),p._stain.duplicate(),p._heights.duplicate(),p._bounds,p._fresh.duplicate(),p._steps_left,p._settled,p._settled_volume,p._settled_cells])
			signatures.append(sample)
	var cpu_ms:=float(Time.get_ticks_usec()-elapsed)/1000.
	var wet:=0
	for p in pools:
		check(absf(mass(p)-37.4)<.02,"volume conserved")
		wet+=p._settled_cells if p._settled else p._depth.size()
	print("BLOOD_PROFILE ms=",cpu_ms," cells=",wet," pools=",pools.size())
	print("BLOOD_EXACT snapshots=",signatures.size()," digest=",var_to_bytes(signatures).hex_encode().sha256_text())
	var spot:=BloodSpotDecal.new();add_child(spot);spot.global_position=Vector2(450,450)
	check(pools[0].z_index<-5 and spot.z_index<-5,"ground marks below far boot layer")
	# Clean up before a separate merge so only the test pair can connect.
	for p in pools:p.queue_free()
	await get_tree().process_frame
	var a:=BloodPoolEffect.new();a.fed_by_stream=true;add_child(a);a.set_process(false);a.global_position=Vector2(90,90);a.deposit(a.global_position,4.);a._render()
	var b:=BloodPoolEffect.new();b.fed_by_stream=true;add_child(b);b.set_process(false);b.global_position=Vector2(93,90);b.deposit(b.global_position,4.);b._render()
	var old:=b._layer
	a._join_neighbors()
	check(is_instance_valid(old) and not old.is_queued_for_deletion(),"old visual survives until merged texture is available")
	a._render()
	check(old.is_queued_for_deletion() and is_equal_approx(mass(a),8.),"atomic visual replacement and conserved merge")
	print("BLOOD_GROUND_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
