extends Node
# Deterministic serialized actual pose and layer state for exact comparison.
func _ready()->void:run.call_deferred()
func snapshot(rig:Node,out:Array)->void:
	var data:Array=[str(rig.ground_anchor()),str(rig.shadow_width())]
	for name in rig.ORDER:
		var art:Sprite2D=rig.get_part(name)
		var bone:Node2D=rig._bones[name]
		var tex:=art.texture as AtlasTexture
		var zone:Node2D=rig._zones.get(name)
		var hit:Array=[]
		if is_instance_valid(zone):
			var col:CollisionShape2D=zone.shape_node
			hit=[str(zone.global_transform),str(col.global_transform),zone.collision_layer,str(col.shape.get_rect())]
		data.append([name,str(bone.transform),str(art.global_transform),art.z_index,art.visible,bone.visible,str(art.get_rect()),tex.atlas.resource_path if tex else "",str(tex.region) if tex else "",hit])
	out.append(data)
func run()->void:
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
	var rig:Node=z.visual_root.get("_body_rig")
	var out:Array=[]
	var failures:=0
	var plain:=OS.get_cmdline_user_args().has("--candidate")
	if plain and rig._skeleton is Skeleton2D:failures+=1
	for skin in ["runner","zombie","screamer","spitter","swamper","bomber","tank","devil"]:
		if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):
			push_error("Rig configure failed");get_tree().quit(1);return
		rig.reset_life_pose();rig.set_gait_identity(17,"normal",2)
		for direction in range(8):
			var facing:=Vector2.from_angle(direction*PI*.25)
			for i in range(12):
				var speed:=0. if i<2 or i>9 else (70. if i<6 else 125.)
				rig.update_pose(direction,facing,facing*speed,i==8 or i==9,false,.033,Color.WHITE)
				snapshot(rig,out)
			rig.set_crawling(true)
			for i in 4:
				rig.update_pose(direction,facing,facing*28.,false,false,.05,Color.WHITE)
				snapshot(rig,out)
			rig.set_crawling(false)
			for i in 5:rig.update_pose(direction,facing,facing*70.,false,false,.05,Color.WHITE)
		rig.update_death_pose(.25,Vector2.RIGHT)
		snapshot(rig,out)
	if not rig.configure("gijoe",z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):failures+=1
	else:
		rig.reset_life_pose()
		rig.update_pose(2,Vector2.DOWN,Vector2.ZERO,false,false,.033,Color.WHITE)
		snapshot(rig,out)
		if rig._hidden_parts.is_empty():failures+=1
	var digest:=JSON.stringify(out).sha256_text()
	print("POSE_EXACT frames=",out.size()," digest=",digest," failures=",failures," plain=",not rig._skeleton is Skeleton2D)
	get_tree().quit(0 if failures==0 else 1)
