extends Node2D

const LIMIT:=24
static var ink:ShaderMaterial
var _center:Vector2
var _radius:Vector2
var _source:Node2D


static func texture_of(art:Node2D)->Texture2D:
	if art is Sprite2D:return art.texture
	if art is AnimatedSprite2D and art.sprite_frames and art.sprite_frames.has_animation(art.animation):
		return art.sprite_frames.get_frame_texture(art.animation,art.frame)
	return null

static func bounds(art:Node2D,tex:Texture2D)->Rect2:
	if art is Sprite2D:return art.get_rect()
	var size:=tex.get_size()
	return Rect2(art.offset-size*.5 if art.centered else art.offset,size)

static func place(art:Node2D,point:Vector2,direction:Vector2,radius:float)->void:
	if not art.is_visible_in_tree() or art.has_meta("no_blood"):return
	var tex:=texture_of(art)
	if not tex:return
	var rect:=bounds(art,tex)
	if not rect.has_area():return
	var p:=art.to_local(point)
	var size:=Vector2(radius,radius)/art.global_transform.get_scale().abs().max(Vector2.ONE*.001)
	if not rect.grow_individual(size.x,size.y,size.x,size.y).has_point(p):return
	var old:=art.get_node_or_null("BloodA")
	if old and art.has_node("BloodB"):
		old.name="FadedBlood"+str(old.get_instance_id())
		old.queue_free()
		art.get_node("BloodB").name="BloodA"
	var layer=new()
	layer.name="BloodB" if art.has_node("BloodA") else "BloodA"
	layer._center=(p-rect.position)/rect.size
	layer._radius=size/rect.size
	layer._source=art
	if not ink:
		ink=ShaderMaterial.new()
		ink.shader=preload("res://effects/blood_print.gdshader")
	layer.material=ink
	art.add_child(layer)
	layer.set_instance_shader_parameter("pattern",randf_range(1.,8192.))
	layer.set_instance_shader_parameter("spin",(art.to_local(point+direction)-p).angle())
	layer.add_to_group("wet_blood_prints")
	var list:=art.get_tree().get_nodes_in_group("wet_blood_prints")
	var excess:=list.size()-LIMIT
	for i in list.size():
		if excess<=0:break
		var old_print:Node=list[i]
		if old_print!=layer and is_instance_valid(old_print) and not old_print.is_queued_for_deletion():
			old_print.queue_free()
			excess-=1
	var tween:Tween=layer.create_tween()
	tween.tween_interval(15.)
	tween.tween_property(layer,"modulate:a",0.,3.)
	tween.tween_callback(layer.queue_free)

func _ready()->void:
	if _source is Sprite2D:_source.texture_changed.connect(queue_redraw)
	else:_source.animation_changed.connect(queue_redraw)
	if _source is AnimatedSprite2D:_source.frame_changed.connect(queue_redraw)
	if _source is Sprite2D:_source.frame_changed.connect(queue_redraw)
	_source.item_rect_changed.connect(queue_redraw)

func _draw()->void:
	var tex:=texture_of(_source)
	if not tex:return
	var r:=bounds(_source,tex)
	var point:=r.position+_center*r.size
	var size:=_radius*r.size
	set_instance_shader_parameter("stamp",Vector4(point.x,point.y,size.x,size.y))
	var src:=Rect2(Vector2.ZERO,tex.get_size())
	if _source is Sprite2D:
		if _source.region_enabled:src=_source.region_rect
		src.size/=Vector2(_source.hframes,_source.vframes)
		src.position+=Vector2(_source.frame_coords)*src.size
	if _source.flip_h:r.size.x*=-1.
	if _source.flip_v:r.size.y*=-1.
	draw_texture_rect_region(tex,r,src)
