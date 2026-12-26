extends SubViewportContainer
## Private cinematic set. No lobby actors, physics or camera are moved.
const ROOM = preload("res://world/rooms/delta9_room.gd")
const HERO = preload("res://assets/characters/hero_reference_rig.gd")
const CENTER := Vector2(-107,68.5)
var room := ROOM.new()
var camera := Camera2D.new()
var actors := []
var skins := []
var lanes := []
const SEATS := [Vector2(-22,11),Vector2(-22,-11),Vector2(22,-11),Vector2(22,11)]
const DIRECTIONS := [7,1,3,5]
const HANDS := ["right","right","left","left"]
# Local player is in the near-left foreground, seen from behind.
# The opposing seat faces the same table from the far-right diagonal.
const DUEL_SEATS := [Vector2(-15,7.5),Vector2(15,-7.5)]
const DUEL_DIRECTIONS := [7,3]
const DUEL_ELBOWS := [Vector2(-6,3),Vector2(6,-3)]
const DUEL_SPARE_ELBOWS := [Vector2(-11.5,2.4),Vector2(11.5,-2.4)]
const DUEL_SPARE_PALMS := [Vector2(-9,3.8),Vector2(9,-3.8)]

func _seat(i:int, duel:bool) -> void:
	var lane:int = lanes[i]
	var d:int = DUEL_DIRECTIONS[i] if duel else DIRECTIONS[lane]
	var foot:Vector2 = CENTER+Vector2(0,20)+(DUEL_SEATS[i] if duel else SEATS[lane])
	var x := foot.y+foot.x*.5
	var y := foot.y-foot.x*.5
	room._add_player_chair("Place%d"%i,d,x,y)
	var guest := BlueOysterRoom.DecorativeNPC.new()
	room.add_child(guest)
	guest.position = foot
	var visual := Node2D.new()
	guest.add_child(visual)
	var hero = BlueOysterRoom.RIG.new() if skins[i]=="oyster_counter" else HERO.new()
	visual.add_child(hero)
	if skins[i]=="oyster_counter":
		hero.configure_social("oyster_counter")
	elif not hero.configure(skins[i],Vector2.ONE,Vector2.ZERO):
		hero.configure("boxhead",Vector2.ONE,Vector2.ZERO)
	hero.update_pose(d,Vector2.from_angle(d*PI/4.),Vector2.ZERO,false,false,.035,Color(.99,.96,.89))
	room._align_seated_pose(hero,guest,d)
	room.add_seated_sole_contacts(guest,room.seat_measurements.back())
	room.draw_anchors.append({"node":guest,"depth":foot.y})
	actors.append(hero)

var shots:Tween
var reveal:Sprite2D
var caption:Label
var typing:Tween
var intro := true
var deal := []
var rows := []
var _row_pool:Array[Sprite2D]=[]
signal ready_to_play

func setup(skin:String, back:Texture2D, duel:=false) -> void:
	size = Vector2(1120,480)
	scale = Vector2.ONE*800./1120.
	position.y = 56
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.size = Vector2i(1120,480)
	view.world_2d = World2D.new()
	add_child(view)
	room.duel = duel
	view.add_child(room)
	var shade := ColorRect.new()
	shade.size = size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var effect := ShaderMaterial.new()
	effect.shader = Shader.new()
	effect.shader.code = """shader_type canvas_item;
void fragment(){
	vec2 p = (UV - vec2(.5))*vec2(1.38,1.);
	COLOR = vec4(.06,.035,.015,.59*smoothstep(.15,.83,length(p)));
}"""
	shade.material = effect
	add_child(shade)
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	if skins.is_empty():skins = [skin,"oyster_counter"]
	lanes = [0,2] if skins.size()==2 else [0,1,2,3]
	for i in skins.size():_seat(i,duel)
	for anchor in room.draw_anchors:
		anchor.depth = anchor.node.position.y
		if anchor.node.name == "CardTable":anchor.depth = CENTER.y+(18.5 if duel else 20.)
	room.update_depth([])
	var table := room.get_node("CardTable")
	if duel:room._item(table,"hurricane_lamp",55,142,18,.64,2)
	if duel or back==null:
		view.add_child(camera)
		camera.position = CENTER+Vector2(0,3)
		camera.zoom = Vector2.ONE*(8.5 if duel else 6.2)
		if duel:
			# Short establishing shot into a tighter over-the-shoulder view.
			shots = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			shots.tween_property(camera,"position",CENTER+Vector2(-3,1),1.2)
			shots.tween_property(camera,"zoom",Vector2.ONE*10.4,1.2)
		intro = false
		return
	for i in 4:
		_prop(back,Vector2(6,2.5-i*.22))
	reveal = _prop(back,Vector2(0,0))
	# Slightly enlarge the real discard in the isometric table plane.
	var discard_pose:=reveal.transform
	reveal.transform=Transform2D(discard_pose.x*1.16,discard_pose.y*1.16,discard_pose.origin)
	for i in actors.size()*7:
		var card := _prop(back,Vector2(6,2.5))
		card.scale *= .66
		card.visible = false
		deal.append(card)
	view.add_child(camera)
	camera.position = CENTER+Vector2(-20,8)
	camera.zoom = Vector2.ONE*6.2
	caption = Label.new()
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.position.y = 410
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font",preload("res://assets/fonts/field/Oswald-Bold.ttf"))
	caption.add_theme_font_size_override("font_size",32)
	caption.add_theme_color_override("font_color",Color("#ffe6b4"))
	caption.add_theme_color_override("font_outline_color",Color.BLACK)
	caption.add_theme_constant_override("outline_size",8)
	shots = create_tween()
	_line("СЧЁТЧИК   /   По семь каждому. Тузов в Дельте нет.")
	shots.tween_method(func(t:float):
		camera.position = CENTER+Vector2(-20*cos(PI*t),8-15*sin(PI*t))
		camera.zoom = Vector2.ONE*(7.+2.*sin(PI*t))
		camera.rotation = .045*sin(TAU*t)
	,0.,1.,1.6).set_trans(Tween.TRANS_SINE)
	shots.tween_callback(func():camera.rotation=0.)
	_move(CENTER,21.,.55)
	for i in actors.size()*7:
		shots.tween_callback(_give.bind(i))
		shots.tween_interval(1.3/deal.size())
	shots.tween_interval(.24)
	_move(CENTER+Vector2(0,3),6.2,.7)
	shots.tween_callback(begin)

func _prop(tex:Texture2D, offset:Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	room.add_child(s)
	s.position = CENTER+offset
	s.texture = tex
	s.z_index = room.get_node("CardTable").z_index+3
	s.transform = Transform2D(Vector2(.013,.0065),Vector2(-.013,.0065),s.position)
	return s

func display_hands(hands:Array, back:Texture2D) -> void:
	# Reuse at most nine cosmetic card backs per seat. A turn, colour
	# choice or UNO declaration must not destroy/rebuild all table sprites.
	# The visible rows array still contains only current cards for place().
	rows.clear()
	var cursor:=0
	for i in hands.size():
		var count := mini(9,hands[i].size())
		for j in count:
			var u := (j-(count-1)*.5)*minf(4.,13./maxi(1,count-1))
			var point:=_row_point(i,u)
			var sprite:Sprite2D
			if cursor<_row_pool.size():
				sprite=_row_pool[cursor]
				sprite.position=CENTER+point
				sprite.texture=back
			else:
				sprite=_prop(back,point)
				sprite.scale *= .66
				_row_pool.append(sprite)
			sprite.show()
			sprite.set_meta("owner_index",i)
			rows.append(sprite)
			cursor+=1
	for j in range(cursor,_row_pool.size()):_row_pool[j].hide()

func _row_point(i:int,u:float) -> Vector2:
	var lane:int = lanes[i]
	var v := 10. if lane in [0,3] else -10.
	return Vector2(u-v,(u+v)*.5) if lane in [0,2] else Vector2(u+v,(v-u)*.5)

func _give(i:int) -> void:
	var c:Sprite2D = deal[i]
	c.show()
	if i%2==0:sound("deal")
	c.create_tween().tween_property(c,"position",CENTER+_row_point(i%actors.size(),(floori(float(i)/actors.size())-3)*2.16),.18)

func _move(point:Vector2, magnification:float, duration:float) -> void:
	shots.tween_property(camera,"position",point,duration).set_trans(Tween.TRANS_SINE)
	shots.parallel().tween_property(camera,"zoom",Vector2.ONE*magnification,duration).set_trans(Tween.TRANS_SINE)

func _line(value:String) -> void:
	caption.text = value
	caption.visible_ratio = 0
	if typing:typing.kill()
	typing = caption.create_tween()
	typing.tween_property(caption,"visible_ratio",1.,.88)

func begin() -> void:
	if not intro:return
	intro = false
	shots.kill()
	camera.rotation = 0.
	if typing:typing.kill()
	caption.text = ""
	for c in deal:c.hide()
	camera.position = CENTER+Vector2(0,3)
	camera.zoom = Vector2.ONE*6.2
	ready_to_play.emit()

func focus_actor(who:int, final:bool) -> void:
	shots.kill()
	shots = create_tween()
	var head:Sprite2D = actors[who].get_part("head")
	if final:sound("crowd")
	_move(head.global_position+Vector2(0,1),14.,.46)
	shots.parallel().tween_property(head,"rotation",.10 if who else -.10,.32)
	shots.tween_property(head,"rotation",0.,.26)
	if final:
		_line("Победа за вами" if who==0 else "Победитель  ·  "+str(skins[who]).to_upper())
	else:
		_move(CENTER+Vector2(0,3),6.2,.4)

# Fit the two original sleeve sprites between shared joints in world space.
func reach(who:int, elbow:Vector2, palm:Vector2, spare:=false) -> void:
	var rig = actors[who]
	var side:String = HANDS[lanes[who]]
	if spare:side = "left" if side=="right" else "right"
	position_arm(rig,side,elbow,palm,890 if spare else 900,spare and who==0)

# Cinematic-only seated limb constraints. Choose the physically reachable
# elbow nearest the table contact instead of stretching the painted limb.
func reach_duel(who:int,elbow_hint:Vector2,palm:Vector2,spare:=false)->Vector2:
	var rig=actors[who]
	var side:String=HANDS[lanes[who]]
	if spare:side="left" if side=="right" else "right"
	var shoulder:Vector2=rig._bones["upper_arm_"+side].global_position
	var unit:float=rig._skeleton.global_scale.x
	var upper_len:float=Vector2(rig._bases["forearm_"+side]).length()*unit
	var fore_len:float=Vector2(rig._bases["hand_"+side]).length()*unit
	var palm_offset:Vector2=Vector2(rig._hands["hand_"+side])*.60*unit
	var wrist:=palm-palm_offset
	var axis:=wrist-shoulder
	var reach_max:=upper_len+fore_len-.05
	if axis.length()>reach_max:
		axis=axis.normalized()*reach_max
		wrist=shoulder+axis
		palm=wrist+palm_offset
	var distance:=maxf(.05,axis.length())
	var direction:=axis/distance
	var projection:float=clampf((upper_len*upper_len-fore_len*fore_len+distance*distance)/(2.*distance),-upper_len,upper_len)
	var height:=sqrt(maxf(0.,upper_len*upper_len-projection*projection))
	var mid:=shoulder+direction*projection
	var a:=mid+direction.orthogonal()*height
	var b:=mid-direction.orthogonal()*height
	var elbow:=a if a.distance_squared_to(elbow_hint)<b.distance_squared_to(elbow_hint) else b
	position_arm(rig,side,elbow,palm,890 if spare else 900,spare and who==0)
	return palm

func position_arm(rig:Node2D,side:String,elbow:Vector2,palm:Vector2,layer:int,behind:=false) -> void:
	var upper:Bone2D = rig._bones["upper_arm_"+side]
	var fore:Bone2D = rig._bones["forearm_"+side]
	var hand:Bone2D = rig._bones["hand_"+side]
	var unit:float = rig._skeleton.global_scale.x
	for key in ["upper_arm_","forearm_","hand_"]:
		var art:Sprite2D = rig.get_part(key+side)
		art.z_as_relative = false
		art.z_index = layer+int(key=="hand_")
		if behind and key=="upper_arm_":art.z_index = 22
	var wrist := palm-Vector2(rig._hands["hand_"+side])*.60*unit
	for pair in [[upper,fore,elbow],[fore,hand,wrist]]:
		var bone:Bone2D = pair[0]
		var child:Bone2D = pair[1]
		var axis:Vector2 = pair[2]-bone.global_position
		var base:Vector2 = rig._bases[("forearm_" if bone==upper else "hand_")+side]
		bone.global_transform = Transform2D(axis.angle()-PI*.5,Vector2(unit,axis.length()/base.length()),0.,bone.global_position)*Transform2D(PI*.5-base.angle(),Vector2.ZERO)
		child.global_position = pair[2]
	hand.global_transform = Transform2D(0.,Vector2.ONE*unit,0.,wrist)

func place(who:int, face:Texture2D) -> void:
	var side:String = HANDS[lanes[who]]
	var rig = actors[who]
	var poses := {}
	for key in ["upper_arm_","forearm_","hand_"]:
		var joint:Bone2D = rig._bones[key+side]
		var art:Sprite2D = rig.get_part(key+side)
		poses[joint] = [joint.transform,art,art.z_index,art.z_as_relative]
	var rest:Vector2 = rig._palm_world(side)
	var pivot:Vector2 = rig._bones["forearm_"+side].global_position
	var sign_x := -1. if lanes[who]<2 else 1.
	var contact := CENTER+Vector2(sign_x*3.,0)
	var card := _prop(face,rest-CENTER-Vector2(sign_x*3,0))
	card.hide()
	card.z_index = 899
	for row in rows:
		if row.get_meta("owner_index")==who:
			row.hide()
			break
	if shots.is_running():shots.kill()
	var move := create_tween().set_trans(Tween.TRANS_SINE)
	move.tween_property(camera,"zoom",Vector2.ONE*14,.32)
	move.parallel().tween_property(camera,"position",CENTER+Vector2(sign_x*6,1),.32)
	var stroke := func(t:float):
		var p := rest.lerp(contact,t)-Vector2(0,5*sin(PI*t))
		reach(who,pivot.lerp(CENTER+Vector2(sign_x*11,6 if lanes[who] in [0,3] else -4),t),p)
		if card.visible:card.position = p-Vector2(sign_x*3,0)
	move.tween_callback(card.show)
	move.tween_method(stroke,0.,1.,.52)
	move.tween_callback(func():
		sound("card")
		reveal.texture = face
		card.hide())
	move.tween_interval(.12)
	move.tween_method(stroke,1.,0.,.42)
	move.parallel().tween_property(camera,"zoom",Vector2.ONE*6.2,.42)
	move.parallel().tween_property(camera,"position",CENTER+Vector2(0,3),.42)
	await move.finished
	card.queue_free()
	for joint in poses:
		var old:Array = poses[joint]
		joint.transform = old[0]
		old[1].z_index = old[2]
		old[1].z_as_relative = old[3]

# Original short foley buffers. No external samples or music.
static var effects := {}
func sound(kind:String) -> void:
	if not effects.has(kind):
		var rng := RandomNumberGenerator.new()
		rng.seed = kind.hash()
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = 22050
		var bytes := PackedByteArray()
		var duration:float = {"impact":.36,"card":.18,"deal":.06,"crowd":.77,"strain":.24,"pour":1.05}[kind]
		var count := int(duration*wav.mix_rate)
		bytes.resize(count*2)
		var noise := 0.
		for i in count:
			var t := float(i)/wav.mix_rate
			var x := t/duration
			var raw := rng.randf_range(-1.,1.)
			noise = lerpf(noise,raw,.14)
			var sample := raw*.1*exp(-5*x)
			match kind:
				"impact":sample = (.47*sin(TAU*t*(112.-65.*x))+.52*noise)*exp(-6*x)
				"card":sample = raw*.09*sin(PI*x)+.19*noise*exp(-8*x)
				"crowd":sample = noise*sin(PI*x)*(.38+.12*sin(40*t))+.09*raw*pow(maxf(0.,sin(67*t)),14)*sin(PI*x)
				"pour":
					var ripple := sin(t*58.)+sin(t*79.)
					sample = (.37*noise+.04*raw+.038*sin(1300*t+5*ripple+420*t*t))*minf(1.,12.*minf(x,1.-x))
				"strain":sample = sin(TAU*t*(92.+13.*sin(18*t)))*(.06+noise*.1)*sin(PI*x)
			bytes.encode_s16(i*2,int(clampf(sample,-1,1)*32767))
		wav.data = bytes
		effects[kind] = wav
	var player := AudioStreamPlayer.new()
	add_child(player)
	if AudioServer.get_bus_index("SFX")>=0:player.bus="SFX"
	player.stream = effects[kind]
	player.finished.connect(player.queue_free)
	player.play()
