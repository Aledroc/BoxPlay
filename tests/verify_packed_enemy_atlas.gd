extends Node2D
var images:Dictionary={}
func _ready()->void:run.call_deferred()
func image_for(tex:Texture2D)->Image:
	var key:=tex.get_instance_id()
	if not images.has(key):
		var img:=tex.get_image()
		if not img or img.is_empty():return null
		if img.is_compressed() and img.decompress()!=OK:return null
		img.convert(Image.FORMAT_RGBA8)
		if img.has_mipmaps():img.clear_mipmaps()
		images[key]=img
	return images[key]
func run()->void:
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
	var rig:Node2D=z.visual_root._body_rig
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
	var checked:=0;var pixels:=0;var failures:=0
	var candidate:=OS.get_cmdline_user_args().has("--packed-atlas")
	for skin in ["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]:
		if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):failures+=1;continue
		var atlases:Dictionary={}
		for biome in 5:
			rig.set_gait_identity(0 if biome==0 else 301,"normal",biome)
			for dir in 8:
				rig._set_direction(dir)
				for part in rig.ORDER:
					var art:Sprite2D=rig._parts[part]
					var tex:=art.texture as AtlasTexture
					if not tex or not tex.atlas:failures+=1;continue
					var image:=image_for(tex.atlas)
					if not image or not Rect2i(Vector2i.ZERO,image.get_size()).encloses(Rect2i(tex.region)):
						failures+=1;continue
					var region:=image.get_region(Rect2i(tex.region))
					var logical:Rect2=tex.get_meta("qa_logical_region",tex.region)
					if candidate and not tex.has_meta("qa_logical_region"):failures+=1
					ctx.update(var_to_bytes([skin,biome,dir,part,logical,tex.margin,tex.filter_clip,art.get_rect(),art.offset,art.scale,region.get_size()]))
					ctx.update(region.get_data())
					atlases[tex.atlas.get_instance_id()]=true
					pixels+=region.get_width()*region.get_height()
					checked+=1
		print("PACK_SKIN skin=",skin," active_atlases=",atlases.size())
		if candidate and atlases.size()!=1:failures+=1
	print("PACK_PIXEL_EXACT checked=",checked," pixels=",pixels," failures=",failures," digest=",ctx.finish().hex_encode())
	get_tree().quit(0 if failures==0 else 1)
