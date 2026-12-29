extends Node2D
func _ready()->void:run.call_deferred()
func run()->void:
	seed(154)
	var ctx:=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var checked:=0
	var elapsed:=0
	var failures:=0
	# Two independent actors ensure the shared cache is reused without
	# inheriting the first actor's chosen atlas, gait, damage or pose.
	for round_index in 2:
		var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
		add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
		z.global_position=Vector2(200+round_index*30,200)
		z.is_emerging=false
		var rig:Node2D=z.visual_root._body_rig
		for skin in ["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]:
			if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):
				failures+=1;continue
			rig.set_gait_identity(301+round_index,"normal",round_index+1)
			z.is_dead=false;z.apply_limb_mask(0,false);rig.reset_life_pose()
			for i in 64:
				if i==16:z.apply_limb_mask(12,false)
				elif i==32:z.apply_limb_mask(0,false)
				elif i==48:z.is_dead=true;rig.disable_hit_zones()
				var dir:=i%8
				var facing:=Vector2.RIGHT.rotated(dir*TAU/8.)
				var motion:=facing*(80. if i%4!=0 else 0.)
				var begin:=Time.get_ticks_usec()
				if z.is_dead:
					rig._set_direction(dir)
					rig.update_death_pose(.033,facing)
				else:rig.update_pose(dir,facing,motion,i%7==2,false,.033,Color.WHITE)
				elapsed+=Time.get_ticks_usec()-begin
				for p in rig.ORDER:
					var b:Node2D=rig._bones[p]
					var art:Sprite2D=rig._parts[p]
					var tex:=art.texture as AtlasTexture
					var zone:LimbHitZone=rig._zones[p]
					var shape:=zone.shape_node.shape
					if not tex or not shape:
						failures+=1;continue
					var geometry:Variant=shape.points if shape is ConvexPolygonShape2D else shape.size
					var values:Array=[skin,p,b.transform,b.global_transform,b.visible,art.offset,art.scale,art.z_index,art.visible,
						tex.region,tex.margin,tex.atlas.resource_path,tex.get_size(),rig._contact_points[p],rig._bases[p],rig._bone_lengths[p],rig._hands[p],
						zone._enabled,zone.shape_node.transform,zone.shape_node.global_transform,geometry]
					ctx.update(var_to_bytes(values))
					checked+=1
		z.queue_free()
		await get_tree().process_frame
	var digest:=ctx.finish().hex_encode()
	print("DIRECTION_CACHE_EXACT checked=",checked," failures=",failures," digest=",digest," pose_us=",elapsed)
	get_tree().quit(0 if failures==0 else 1)
