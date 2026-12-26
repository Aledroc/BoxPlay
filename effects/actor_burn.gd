extends Node2D
## Tree fire scaled to the torso. No ground scorch, vegetation or damage ticks.
const FLAME := preload("res://effects/stylized_flame.gdshader")
const SMOKE := preload("res://effects/volumetric_smoke.gdshader")
var replica_left := 0.
var age := 0.
var seed_offset := 0.
var _fire: ShaderMaterial
var _smoke: ShaderMaterial
var _cloth: Array[Sprite2D]=[]
var _preview: Sprite2D

func _overlay(parent:Node2D, sleeve:bool, flat:bool) -> Sprite2D:
	var overlay:=Sprite2D.new()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://effects/cloth_burn.gdshader")
	mat.set_shader_parameter("full_frame",flat)
	mat.set_shader_parameter("sleeve",sleeve)
	mat.set_shader_parameter("seed",seed_offset+_cloth.size()*1.7)
	overlay.material=mat
	overlay.centered=flat
	parent.add_child(overlay)
	_cloth.append(overlay)
	return overlay

func _sync_texture(layer:Sprite2D, tex:Texture2D) -> void:
	if layer.texture==tex:return
	layer.texture=tex
	var uv:=Vector4(0,0,1,1)
	if tex is AtlasTexture:
		var region:Rect2=tex.region
		var dims:Vector2=tex.atlas.get_size()
		uv=Vector4(region.position.x/dims.x,region.position.y/dims.y,region.size.x/dims.x,region.size.y/dims.y)
	(layer.material as ShaderMaterial).set_shader_parameter("region",uv)

func preview_frame(tex:Texture2D, height:float) -> void:
	if not _preview:_preview=_overlay(self,false,true)
	_sync_texture(_preview,tex)
	_preview.scale=Vector2.ONE*height/tex.get_size().x
	_preview.position=Vector2(-6,4-height*.31)

func _exit_tree() -> void:
	for layer in _cloth:
		if is_instance_valid(layer) and layer!=_preview:layer.queue_free()


static func attach(actor:Node2D, replica_duration:=0.) -> void:
	var fire = actor.get_node_or_null("ActorBurn")
	if not fire:
		fire=new()
		fire.name="ActorBurn"
		fire.z_index=2
		fire.seed_offset=float(actor.get_instance_id()%97)*.37
		actor.add_child(fire)
	fire.replica_left=replica_duration

func _layer(shader:Shader, dims:Vector2, base_y:float, shift:=0.) -> ShaderMaterial:
	var rect:=ColorRect.new()
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.size=dims
	rect.position=Vector2(shift-dims.x*.5,base_y-dims.y)
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	rect.material=mat
	add_child(rect)
	return mat

func _ready() -> void:
	_smoke=_layer(SMOKE,Vector2(25,41),-14.)
	_smoke.set_shader_parameter("smoke_seed",seed_offset)
	_smoke.set_shader_parameter("warm_glow",.75)
	_fire=_layer(FLAME,Vector2(15,21),-10.,4. if sin(seed_offset)>0 else -5.)
	_fire.set_shader_parameter("fire_seed",seed_offset)
	_fire.set_shader_parameter("aspect_shape",.89)
	_fire.set_shader_parameter("turbulence",1.14)
	_fire.set_shader_parameter("asymmetry",sin(seed_offset)*.16)
	var rig:=get_parent().get_node_or_null("VisualRoot/BodyParts")
	if rig:
		for key in ["torso","upper_arm_left","upper_arm_right"]:
			var part:=rig.get("_parts")[key] as Sprite2D
			if part:_overlay(part,key!="torso",false)
	show_moment(0.)

func _process(delta:float) -> void:
	var actor=get_parent()
	replica_left=maxf(0.,replica_left-delta)
	if actor.is_dead or (replica_left<=0. and not actor.is_burning()):
		name="ExpiredBurn"
		queue_free()
		return
	show_moment(age+delta)

func show_moment(t:float) -> void:
	age=t
	visible=t>=0.
	if not visible:return
	for layer in _cloth:
		if layer!=_preview:
			var art:=layer.get_parent() as Sprite2D
			_sync_texture(layer,art.texture)
			layer.offset=art.offset
		(layer.material as ShaderMaterial).set_shader_parameter("age",age)
	var wind:=.12+.09*sin(t*2.+seed_offset)
	_fire.set_shader_parameter("flame_time",t)
	_fire.set_shader_parameter("flame_intensity",.73*smoothstep(0.,.18,t))
	_fire.set_shader_parameter("wind_lean",wind)
	_smoke.set_shader_parameter("smoke_time",t)
	_smoke.set_shader_parameter("smoke_density",.43*smoothstep(0.,.4,t))
	_smoke.set_shader_parameter("wind_lean",wind)
	queue_redraw()

func _draw() -> void:
	for i in 2:
		var u:=fposmod(age*.97+i*.38+seed_offset,1.)
		var p:=Vector2(sin(age*4.+i*2.)*5.+u*4.,-14.-u*21.)
		var alpha:float=sin(PI*u)*smoothstep(0.,.25,age)
		draw_circle(p,1.6,Color(1.,.34,.06,alpha*.3))
		draw_circle(p,.78,Color(1.,.8,.24,alpha))
