extends Node
func _ready()->void:run.call_deferred()
func legacy(part:Sprite2D,inv:Transform2D,ground:Vector2,size:Vector2)->PackedVector2Array:
	var outline:PackedVector2Array=GameGroundShadow.footprint(part.texture).contour
	var rect:=part.get_rect()
	var xf:=inv*part.global_transform
	var poly:=PackedVector2Array()
	for q in outline:
		if part.flip_h:q.x=rect.size.x-q.x
		if part.flip_v:q.y=rect.size.y-q.y
		poly.append((xf*(rect.position+q)-ground)/size)
	return poly
var actor_us:=0
func measured(part:Sprite2D,inv:Transform2D,ground:Vector2,size:Vector2)->PackedVector2Array:
	var start:=Time.get_ticks_usec()
	var result:=GameGroundShadow.actor_part_outline(part,inv,ground,size)
	actor_us+=Time.get_ticks_usec()-start
	return result
func run()->void:
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
	var rig:Node=z.visual_root.get("_body_rig")
	var count:=0
	var failures:=0
	for skin in ["runner","zombie","screamer","spitter","swamper","bomber","tank","devil"]:
		if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):
			failures+=1;continue
		rig.reset_life_pose();rig.set_gait_identity(17,"normal",2)
		for direction in range(8):
			var facing:=Vector2.from_angle(direction*PI*.25)
			for i in range(6):
				rig.update_pose(direction,facing,facing*(70. if i>0 else 0.),i==5,false,.033,Color.WHITE)
				var inv:Transform2D=z.visual_root.global_transform.affine_inverse()
				var ground:Vector2=rig.ground_anchor()
				var size:=Vector2(rig.shadow_width(),48.)
				for part in rig.illustration_sprites():
					if not is_instance_valid(part) or not part.texture or not part.is_visible_in_tree():continue
					count+=1
					if measured(part,inv,ground,size)!=legacy(part,inv,ground,size):failures+=1
	# Explicit in-place atlas region mutation and flip coverage.
	var art:=Sprite2D.new()
	add_child(art)
	var source:=Image.create(32,32,false,Image.FORMAT_RGBA8)
	source.fill(Color.TRANSPARENT)
	source.fill_rect(Rect2i(1,1,6,9),Color.WHITE)
	source.fill_rect(Rect2i(19,5,11,6),Color.WHITE)
	var atlas:=AtlasTexture.new()
	atlas.atlas=ImageTexture.create_from_image(source)
	art.texture=atlas
	for region in [Rect2(0,0,16,16),Rect2(16,0,16,16),Rect2(0,0,16,16)]:
		atlas.region=region
		for center in [false,true]:
			art.centered=center
			for offset in [Vector2.ZERO,Vector2(3.125,-5.43),Vector2(-1.81,6.12)]:
				art.offset=offset
				for h in [false,true]:
					for v in [false,true]:
						art.flip_h=h;art.flip_v=v
						for repeat in 5:
							art.position=Vector2(repeat*7.7,repeat*5.2)
							art.rotation=repeat*.13
							var inv:=Transform2D(.17,Vector2(13.45,3.98)).affine_inverse()
							var ground:=Vector2(3.27,8.15)
							var size:=Vector2(44.2,49.87)
							count+=1
							if measured(art,inv,ground,size)!=legacy(art,inv,ground,size):failures+=1
	if count<3000:failures+=1
	print("ACTOR_OUTLINE_EXACT count=",count," failures=",failures," actor_us=",actor_us)
	get_tree().quit(0 if failures==0 else 1)
