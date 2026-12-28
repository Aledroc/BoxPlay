extends Node2D
var failures:=0
var arena:Node2D
var pools:Array[BloodPoolEffect]=[]
var before:Image
var after:Image
func check(ok:bool,label:String)->void:
	print("STATIC_BLOOD ",label," ok=",ok)
	if not ok:failures+=1
func _ready()->void:run.call_deferred()
func make_pool(pos:Vector2)->BloodPoolEffect:
	var p:=BloodPoolEffect.new()
	p.fed_by_stream=true;p.persist_duration=60.;arena.add_child(p)
	p.global_position=pos
	p.set_process(false)
	for i in 12:p.deposit(pos+Vector2.from_angle(i*2.39)*float(i%5)*4.,5.)
	p.set_process(false)
	for i in 32:p._step()
	p._render()
	p._layer.set_instance_shader_parameter("blend_step",1.)
	p._layer.set_instance_shader_parameter("moving_surface",false)
	return p
func sample_frames()->Array[float]:
	var samples:Array[float]=[]
	var last:=Time.get_ticks_usec()
	for i in 80:
		await get_tree().process_frame
		var now:=Time.get_ticks_usec()
		if i>=10:samples.append(float(now-last)/1000.)
		last=now
	samples.sort()
	return [samples[samples.size()/2],samples[int(samples.size()*.95)]]
func run()->void:
	arena=Node2D.new();add_child(arena)
	var gl:=DisplayServer.get_name()!="headless"
	for i in BloodPoolEffect.LIMIT:
		pools.append(make_pool(Vector2(70+(i%4)*190,60+int(i/4)*125)))
	var pre_stats:Array[float]=[]
	if gl:
		pre_stats=await sample_frames()
		await RenderingServer.frame_post_draw
		before=get_viewport().get_texture().get_image()
		before.save_png("/tmp/bl-static-blood-before.png")
	for p in pools:p._settle_field()
	var frozen:=get_tree().get_nodes_in_group("settled_blood_pools").size()
	check(frozen==16 and get_tree().get_node_count_in_group("spreading_pools")==0,"16 old fields no longer count against wet limit")
	for p in pools:
		check(p._depth.is_empty() and p._settled_volume>0. and not p.is_processing() and not p.can_receive_deposit(),"solver released, no old field is writable")
	if gl:
		for i in 30:await get_tree().process_frame
		var baked:=0
		for p in pools:
			if p._layer.material==null and is_instance_valid(p._baked_view) and p._baked_view.render_target_update_mode==SubViewport.UPDATE_DISABLED:baked+=1
		check(baked==16,"render cache generated once, ordinary sprite thereafter")
		var post_stats:=await sample_frames()
		await RenderingServer.frame_post_draw
		after=get_viewport().get_texture().get_image()
		after.save_png("/tmp/bl-static-blood-after.png")
		var count:=0;var total:=0.;var severe:=0
		for y in range(0,before.get_height(),2):
			for x in range(0,before.get_width(),2):
				var a:=before.get_pixel(x,y);var b:=after.get_pixel(x,y)
				if a.r<.10 and b.r<.10:continue
				count+=1
				var diff:=absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
				total+=diff
				if diff>.19:severe+=1
		print("STATIC_BLOOD_PROFILE before=",pre_stats," after=",post_stats," pixels=",count," mean_abs_rgb=",total/maxi(1,count)," severe=",severe)
		check(count>100 and total/maxi(1,count)<.055 and float(severe)/maxi(1,count)<.08,"baked image matches rendered old shader")
	for i in 16:
		var old:=pools[i]
		var new_pool:=BloodPoolEffect.new()
		new_pool.fed_by_stream=true;arena.add_child(new_pool);new_pool.global_position=old.global_position
		new_pool.deposit(new_pool.global_position,3.)
		new_pool._join_neighbors()
		new_pool.set_process(false)
		check(new_pool.can_receive_deposit() and is_equal_approx(new_pool._depth.values()[0],3.) and not old.can_receive_deposit(),"new blood at old spot is independent")
	check(get_tree().get_node_count_in_group("spreading_pools")==16 and get_tree().get_node_count_in_group("settled_blood_pools")==16 and get_tree().get_node_count_in_group("budget_fading_blood_pools")==0,"all 16 fresh simulations admitted without evicting old marks")
	arena.queue_free()
	await get_tree().process_frame
	check(get_tree().get_node_count_in_group("settled_blood_pools")==0 and get_tree().get_node_count_in_group("spreading_pools")==0,"scene teardown clears caches")
	print("STATIC_BLOOD_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
