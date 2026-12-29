extends Node2D
var legacy_images:Dictionary={}
func _ready()->void:run.call_deferred()
func legacy(world:Vector2,active:Array)->Dictionary:
	if active.is_empty():
		return {"source":Vector2.ZERO,"origin":world,"strength":0.,"light":null}
	var best:=0.;var source:=Vector2.ZERO;var origin:=world
	var chosen:PointLight2D
	var nearby:PointLight2D
	var nearest:=INF
	for candidate in active:
		if not is_instance_valid(candidate):continue
		var light:=candidate as PointLight2D
		var toward:=light.global_position-world
		if toward.length_squared()<64. or toward.length_squared()>420.*420.:continue
		if toward.length_squared()<nearest:nearest=toward.length_squared();nearby=light
		var size:=Vector2(light.texture.get_size())
		var local:=light.to_local(world)
		var uv:=(local-light.offset)/maxf(.01,light.texture_scale)/size+Vector2(.5,.5)
		if uv.x<0. or uv.y<0. or uv.x>=1. or uv.y>=1.:continue
		var k:=GameGroundShadow._key(light.texture)
		if not legacy_images.has(k):legacy_images[k]=light.texture.get_image()
		var img:=legacy_images[k] as Image
		if not img or img.is_empty():continue
		var alpha:=img.get_pixel(clampi(int(uv.x*img.get_width()),0,img.get_width()-1),clampi(int(uv.y*img.get_height()),0,img.get_height()-1)).a
		var amount:=clampf(alpha*light.energy*2.0,0.,1.)
		if amount>best:best=amount;chosen=light
	if not is_instance_valid(chosen):chosen=nearby
	if is_instance_valid(chosen):origin=chosen.global_position;source=(origin-world).normalized()
	return {"source":source,"origin":origin,"strength":best,"light":chosen}

func run()->void:
	var lights:Array[PointLight2D]=[]
	var img:=Image.create(67,49,false,Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x,y,Color(1.,1.,1.,float((x*13+y*7)%93)/92.))
	var tex:=ImageTexture.create_from_image(img)
	var tex2:=ImageTexture.create_from_image(img)
	var atlas:=AtlasTexture.new();atlas.atlas=tex2;atlas.region=Rect2(0,0,32,49)
	for i in 6:
		var l:=PointLight2D.new();l.texture=tex if i%2==0 else GameGroundShadow.BEAM_ART
		if i==5:l.texture=atlas
		l.position=Vector2(70*i-150,80*(i%3)-80)
		l.rotation=i*.32;l.texture_scale=.85+i*.13;l.energy=.3+i*.09
		l.offset=Vector2(4*i,-2*i)
		add_child(l);l.add_to_group(GameGroundShadow.ART_LIGHTS);lights.append(l)
	var mat:=GameGroundShadow.illustration_material()
	var count:=0;var failures:=0
	var old_us:=0;var new_us:=0
	for phase in 10:
		if phase==5:atlas.region=Rect2(32,0,32,49)
		if phase==6:lights[2].texture=tex2
		if phase==7:lights[0].hide()
		if phase==8:lights[0].show()
		await get_tree().process_frame
		var active:Array=[]
		for l in lights:
			if l.enabled and l.is_visible_in_tree() and l.energy>.01 and l.texture:active.append(l)
		for sample in 450:
			if sample%37==0:
				# Same-frame movement/rotation/energy and offset changes must
				# invalidate cached values without a stale-light frame.
				var l:=lights[(sample/37)%lights.size()]
				l.position+=Vector2(2.2,-1.7)
				l.rotation+=.053;l.energy=.33+float(phase)*.021
				l.offset+=Vector2(.6,-.3)
			var world:=Vector2(float((sample*71+phase*17)%700)-350.,float((sample*31+phase*43)%600)-300.)
			var begin:=Time.get_ticks_usec()
			var expected:=legacy(world,active)
			old_us+=Time.get_ticks_usec()-begin
			begin=Time.get_ticks_usec()
			var actual:=GameGroundShadow.sample_art_light(get_tree(),world)
			new_us+=Time.get_ticks_usec()-begin
			if actual!=expected:failures+=1
			GameGroundShadow.set_beam_mask(mat,actual)
			var chosen:=actual.light as PointLight2D
			if is_instance_valid(chosen):
				var inv:=chosen.global_transform.affine_inverse()
				var size:=Vector2(chosen.texture.get_size())*maxf(.01,chosen.texture_scale)
				var ux:=Vector3(inv.x.x/size.x,inv.y.x/size.x,(inv.origin.x-chosen.offset.x)/size.x+.5)
				var uy:=Vector3(inv.x.y/size.y,inv.y.y/size.y,(inv.origin.y-chosen.offset.y)/size.y+.5)
				if mat.get_shader_parameter("beam_uv_x")!=ux or mat.get_shader_parameter("beam_uv_y")!=uy:failures+=1
			else:
				if float(mat.get_shader_parameter("beam_energy"))!=0.:failures+=1
			count+=1
	for l in lights:l.hide()
	await get_tree().process_frame
	if GameGroundShadow.sample_art_light(get_tree(),Vector2(7,9))!=legacy(Vector2(7,9),[]):failures+=1
	count+=1
	print("LIGHT_SAMPLE_EXACT count=",count," failures=",failures," legacy_us=",old_us," actual_us=",new_us)
	failures+=verify_burn_budget()
	get_tree().quit(0 if failures==0 else 1)
func old_budget(candidates:Array,center:Vector2,limit:int)->Array:
	candidates.sort_custom(func(a,b):return a.global_position.distance_squared_to(center)<b.global_position.distance_squared_to(center))
	return candidates.slice(0,mini(limit,candidates.size()))
func verify_burn_budget()->int:
	var budget:=load("res://effects/actor_burn.gd").new() as Node
	var candidates:Array=[]
	var rng:=RandomNumberGenerator.new();rng.seed=212
	for i in 200:
		var n:=Node2D.new();add_child(n);candidates.append(n)
	var failures:=0
	var old_us:=0;var actual_us:=0
	for frame in 240:
		var center:=Vector2(rng.randf_range(-220.,220.),rng.randf_range(-220.,220.))
		for i in candidates.size():
			var n:Node2D=candidates[i]
			n.position=Vector2(rng.randf_range(-750.,750.),rng.randf_range(-750.,750.))
			if frame%17==0 and i<20:n.position=center+Vector2(1.,0.)
		var limit:=8 if frame%29!=0 else 3
		var copy:Array=candidates.duplicate()
		var begin:=Time.get_ticks_usec()
		var expected:=old_budget(copy,center,limit)
		old_us+=Time.get_ticks_usec()-begin
		copy=candidates.duplicate()
		begin=Time.get_ticks_usec()
		var actual:Array=budget.call("_nearest_full_burns",copy,center,limit) if budget.has_method("_nearest_full_burns") else old_budget(copy,center,limit)
		actual_us+=Time.get_ticks_usec()-begin
		if expected!=actual:failures+=1
	budget.free()
	print("BURN_BUDGET_EXACT cases=240 failures=",failures," legacy_us=",old_us," actual_us=",actual_us)
	return failures

