class_name EnvironmentFire
extends Node2D
var burn_duration:=10.0
var fire_size:=18.0
var age:=0.0
var campfire:=false
var visual_replica:=false
var target_sprite:Sprite2D
var firelight:LocalLight
var flame:Sprite2D
var _frames:Array[Texture2D]=[]
var _sound:AudioStreamPlayer2D

func _ready()->void:
	z_index=18
	if campfire:
		var logs:=Sprite2D.new()
		logs.texture=load("res://assets/effects/campfire_logs.svg") as Texture2D
		logs.scale=Vector2.ONE*(fire_size*2.7/140.0)
		logs.position=Vector2(0,2)
		add_child(logs)
		var clip:=load("res://assets/sounds/ambient/campfire.ogg") as AudioStreamOggVorbis
		if clip:
			clip=clip.duplicate() as AudioStreamOggVorbis
			clip.loop=true
			_sound=AudioStreamPlayer2D.new()
			_sound.stream=clip
			_sound.bus="SFX" if AudioServer.get_bus_index("SFX")>=0 else "Master"
			_sound.max_distance=220
			_sound.volume_db=-20
			add_child(_sound)
			_sound.play()
	for i in range(5):
		var tex:=load("res://assets/effects/flames/%d.svg"%i) as Texture2D
		if tex:
			_frames.append(tex)
	flame=Sprite2D.new()
	flame.centered=false
	flame.texture=_frames[0] if not _frames.is_empty() else null
	flame.scale=Vector2.ONE*(fire_size*2.2/110.0)
	flame.offset=Vector2(-55,-96)
	add_child(flame)
	firelight=LocalLight.attach(self,Color(1.0,.57,.24),fire_size*7.5,.75)
	if campfire and is_instance_valid(firelight):firelight.add_to_group(GameGroundShadow.ART_LIGHTS)
	var smoke:=CPUParticles2D.new()
	smoke.texture=load("res://assets/effects/smoke_cloud.png") as Texture2D
	smoke.amount=5
	smoke.lifetime=2.2
	smoke.gravity=Vector2(3,-11)
	smoke.direction=Vector2(.2,-1)
	smoke.spread=18
	smoke.initial_velocity_min=6
	smoke.initial_velocity_max=15
	smoke.scale_amount_min=.16
	smoke.scale_amount_max=.32
	smoke.color=Color(.44,.40,.34,.21)
	smoke.position=Vector2(0,-fire_size)
	add_child(smoke)
func _process(delta:float)->void:
	age+=delta
	if not _frames.is_empty():
		flame.texture=_frames[int(age*10)%_frames.size()]
		flame.rotation=sin(age*9)*.025
	if firelight:
		firelight.energy=.75+sin(age*17)*.12+sin(age*5.4)*.08
	if _sound:
		var sm=get_node_or_null("/root/SoundManager")
		_sound.volume_db=linear_to_db(maxf(.0001,.34*float(sm.sfx_volume) if sm and sm.sound_active else .0001))
	if is_instance_valid(target_sprite):
		var dark:=clampf(age/burn_duration,0,1)
		target_sprite.modulate=Color(1-.68*dark,1-.75*dark,1-.78*dark,target_sprite.modulate.a)
	if not campfire and age>=burn_duration:
		if not visual_replica:queue_free()
		else:
			visible=false
			if firelight:firelight.energy=0.
	queue_redraw()
func _draw()->void:
	for i in range(5):
		var k:=fposmod(age*.6+i*.20,1.0)
		draw_circle(Vector2(sin(k*5+i)*fire_size*.30,-fire_size*(1+k*2)),1.3*(1-k),Color(1,.70,.32,1-k))


func network_visual_state()->PackedFloat32Array:
	return PackedFloat32Array([burn_duration,fire_size,age])

func apply_network_presentation(state:PackedFloat32Array)->void:
	if not visual_replica or state.size()!=3:return
	age=maxf(0.,state[2]);visible=age<burn_duration
