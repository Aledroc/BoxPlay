extends Node2D
func _ready()->void:run.call_deferred()
func run()->void:
	seed(154)
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
	var checked:=0
	var elapsed:=0
	var failures:=0
	for kind in ["zombie","runner_variant","runner","brute","devil","screamer","spitter","swamper","bomber","tank","player"]:
		var path:="res://entities/%s.tscn"%("zombie" if kind in ["brute","runner_variant"] else kind)
		var entity:=load(path).instantiate() as CreatureBase
		add_child(entity);entity.set_physics_process(false)
		var visual:Node2D=entity.visual_root
		visual.set_process(false);entity.is_emerging=false
		entity.set_meta("gait_visual_id",301);entity.set_meta("appearance_biome",2)
		if kind=="brute":entity.apply_variant("brute")
		elif kind=="runner_variant":entity.apply_variant("runner")
		elif kind=="zombie":entity.apply_variant("normal")
		var rig:Node2D=visual._body_rig
		for i in 64:
			var dir:=int(i/3)%8
			var facing:=Vector2.RIGHT.rotated(dir*TAU/8.)
			entity.facing_direction=facing
			entity.velocity=facing*(80. if i%7!=0 else 0.)
			entity.global_position=Vector2(200+float(i),200+float(i%5))
			if i%8==0:
				visual.rotation=.2
				visual.position=Vector2(0,-4)
			elif i%8==1:visual.position=Vector2.ZERO
			if kind not in ["player"] and i==16:entity.apply_limb_mask(12,false)
			if kind not in ["player"] and i==32:entity.apply_limb_mask(0,false)
			visual._attack_anim_timer=.12 if i%7==2 else 0.
			var begin:=Time.get_ticks_usec()
			visual._sync_visuals(.033)
			elapsed+=Time.get_ticks_usec()-begin
			var values:Array=[kind,i,visual.transform,visual.global_transform,visual.char_sprite.transform,visual.char_sprite.modulate,visual.char_sprite.speed_scale,visual.char_sprite.visible,visual.shadow_sprite.transform,visual._ground_shadow.transform,visual._ground_shadow.visible]
			ctx.update(var_to_bytes(values))
			if rig.is_configured():
				for p in rig.ORDER:
					var b:Node2D=rig._bones[p]
					var art:Sprite2D=rig._parts[p]
					var tex:=art.texture as AtlasTexture
					if not tex:
						failures+=1;continue
					var state:Array=[p,b.transform,b.global_transform,b.visible,art.offset,art.scale,art.z_index,art.visible,tex.region,tex.atlas.resource_path]
					if rig._zones.has(p):
						var zone:LimbHitZone=rig._zones[p]
						state.append_array([zone._enabled,zone.shape_node.transform,zone.shape_node.global_transform])
					ctx.update(var_to_bytes(state));checked+=1
		entity.queue_free()
		await get_tree().process_frame
	print("VISUAL_ROOT_EXACT checked=",checked," failures=",failures," digest=",ctx.finish().hex_encode()," sync_us=",elapsed)
	get_tree().quit(0 if failures==0 else 1)
