extends Control
signal action(mask:int,color:String,version:int)
const FONT = preload("res://assets/fonts/field/Oswald-Bold.ttf")
const Reaction = preload("res://ui/oyster_drink_reaction.gd")
const FLIGHTS := [6, 1, 3, 5, 7, 2, 0, 9, 8, 4]
var active_keys: Array[int] = [KEY_SPACE]
var _pressed_slots := 0
var _reaction_cycle := -1
var skin := ""
var mode := ""
var names := []
var stage := preload("res://ui/delta9_stage.gd").new()
var seat := 0
var state := {}
var started := false
var mask := 0
var props := []
var controls := HBoxContainer.new()
var hint := Label.new()
var result := Label.new()
var seen_move := 0
var presenting := false
var last_sip := -1
var skipped := false
var typing:Tween
const Service = preload("res://ui/oyster_service.gd")
var bartender
var service_done := false
const ToastRules=preload("res://world/rooms/oyster_toast_rules.gd")
var toast_drink_id:=""
var _toast_clock:=0.
var _toast_final:=false
var _toast_reacted:=false
var _toast_raised:=false
var _toast_restored:=false
var _toast_rest_poses:Array=[]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(stage)
	stage.setup(skin,null)
	for label in [hint,result]:
		add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font",FONT)
		label.add_theme_font_size_override("font_size",18 if label==hint else 23)
		label.modulate = Color("#f3deaa")
	add_child(controls)
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	var exit := Button.new()
	add_child(exit)
	exit.text = " ESC   Выйти "
	exit.position = Vector2(8,6)
	exit.focus_mode = FOCUS_NONE
	exit.pressed.connect(queue_free)
	if mode in ["foam","toast"]:
		bartender = Service.new()
		bartender.setup(stage,Mug.new())
		controls.hide()
		hint.text = "СЧЁТЧИК   /   По кружке каждому. За тех, кто вернулся!" if mode=="toast" else "СЧЁТЧИК   /   По кружке солёного лагера каждому!"
		for i in names.size():
			var mug := Mug.new()
			stage.room.add_child(mug)
			mug.position = stage.CENTER+Vector2(0,-11)
			mug.hide()
			mug.scale.x = signf(stage.SEATS[stage.lanes[i]].x)
			mug.z_index = 901
			props.append(mug)
			mug.position = stage.CENTER+stage.SEATS[stage.lanes[i]]*.52
		if mode=="toast":
			var drink:=OysterLoreData.get_drink(toast_drink_id)
			bartender.mug.liquid=drink.color
			_toast_clock=ToastRules.start_time(names.size())
			for mug in props:mug.liquid=drink.color
			_capture_toast_rest()
		else:
			var pool := range(KEY_A,KEY_Z+1)
			pool.shuffle()
			for i in 3:
				active_keys.append(pool[i])
			for i in 4:
				var b := Button.new()
				b.text = "  "+_key_label(active_keys[i])+"  "
				b.focus_mode = FOCUS_NONE
				b.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.visible = i==0
				controls.add_child(b)
			bartender.mug.liquid = OysterLoreData.DRINKS[FLIGHTS[0]].color

	else:
		hint.text = "СЧЁТЧИК   /   Девять знаков. Чёрная печать оставляет тебя зрителем."
		var pick := Button.new()
		pick.text = "  ПРОБЕЛ   /   Сделать ход  "
		pick.focus_mode = FOCUS_NONE
		pick.pressed.connect(_pick)
		controls.add_child(pick)
	hint.visible_ratio = 0.
	typing = create_tween()
	typing.tween_property(hint,"visible_ratio",1.,1.45)
	resized.connect(_fit)
	_fit()

func _service_time(t:float) -> void:
	if service_done:return
	var progress := clampf(names.size()+(t+3.)/Service.POUR,0.,names.size())
	if progress<names.size():
		var i := floori(progress)
		bartender.present(i,progress-i)
		result.text = "Подача  ·  %d / %d"%[i+1,names.size()]
		return
	service_done = true
	bartender.leave()
	controls.show()
	for mug in props:
		mug.show()
		mug.create_tween().set_trans(Tween.TRANS_SINE).tween_property(mug,"position",mug.position,.52).from(stage.CENTER+Vector2(0,-10))
	stage.sound("impact")

func _key_label(k:int) -> String:
	return "ПРОБЕЛ" if k == KEY_SPACE else OS.get_keycode_string(k)

func _react(i:int,id:String) -> void:
	var head = stage.actors[i].get_part("head")
	var fx := Reaction.new(id)
	stage.room.add_child(fx)
	fx.global_position = head.to_global(head.get_rect().get_center())
	fx.position += Vector2(signf(stage.SEATS[stage.lanes[i]].x)*11,6)
	fx.scale = Vector2.ONE*.125
	fx.z_index = 950

func _fit() -> void:
	stage.scale = Vector2.ONE*minf(size.x/1120.,size.y/720.)
	stage.position = (size-stage.size*stage.scale)*.5
	hint.position = Vector2(0,stage.position.y-34.)
	result.position = Vector2(0,size.y-stage.position.y+2.)
	controls.position = result.position+Vector2(0,39)
	for c in [hint,result,controls]:c.size.x = size.x
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101410"))

func start_round() -> void:
	started = true
	if mode=="foam":action.emit(mask,"",0)

func _pick() -> void:
	if not state.is_empty() and state.turn==seat and state.time>=state.delay:
		action.emit(0,"",state.step)

func _input(e:InputEvent) -> void:
	if e.is_action_pressed("game_pause"):
		get_viewport().set_input_as_handled()
		queue_free()
		return
	if not e is InputEventKey or e.echo:return
	var code: int = e.physical_keycode if e.physical_keycode else e.keycode
	if mode=="toast":
		if e.pressed and code==KEY_SPACE:
			if typing:typing.kill()
			hint.visible_ratio=1.
			get_viewport().set_input_as_handled()
		return
	if mode == "fate":
		if e.pressed and code == KEY_SPACE:
			get_viewport().set_input_as_handled()
			if not skipped and (state.is_empty() or state.time < -1.):
				skipped = true
				typing.kill()
				hint.visible_ratio = 1.
			else:
				_pick()
		return
	var i := active_keys.find(code)
	if i < 0:return
	get_viewport().set_input_as_handled()
	if i == 0 and e.pressed and not skipped and not service_done:
		skipped = true
		typing.kill()
		hint.visible_ratio = 1.
	# Hidden keys cannot be banked before the next prompt. A previously
	# accepted key always sends its release to the authority.
	var visible_count:int = int(state.get("keys",1))
	if e.pressed and i>=visible_count:return
	_pressed_slots = (_pressed_slots | (1 << i)) if e.pressed else (_pressed_slots & ~(1 << i))
	mask = _pressed_slots
	action.emit(mask,"",0)

func sync(data:Dictionary) -> void:
	state = data
	var t:float = data.time
	if mode=="toast":
		if absf(_toast_clock-t)>.16:_toast_clock=t
		_sync_toast(_toast_clock)
		return
	if mode=="foam":
		_service_time(t)
		if not service_done:return
	if t<0:
		if mode=="foam":
			hint.text = "Зажми ПРОБЕЛ к началу раунда"
		result.text = "Старт  ·  %d"%ceili(-t)
		return
	hint.visible_ratio = 1.
	if mode=="foam":
		var cycle_idx := floori(t / 5.0)
		var drink:Dictionary = OysterLoreData.DRINKS[FLIGHTS[cycle_idx % FLIGHTS.size()]]
		var n:int = int(data.get("keys",1))
		var seconds := maxi(0,ceili(n*10.-t))
		hint.text = "Не отпускай клавиши · %d с на новую"%seconds if seconds>0 else "Не отпускай клавиши"
		for i in 4:
			var b := controls.get_child(i) as Button
			b.visible=i<n
			b.modulate = Color("#95e89b") if (_pressed_slots & (1<<i)) else (Color("#ffb856") if i<n else Color("#646859"))
		var cycle := fmod(t,5.)
		var sip := mini(4,int(cycle))
		if sip == 4 and not data.finished:
			drink = OysterLoreData.DRINKS[FLIGHTS[(cycle_idx+1)%FLIGHTS.size()]]
			bartender.mug.liquid = drink.color
			bartender.present(names.size()+cycle_idx,cycle-4.)
		elif bartender.visible:
			bartender.leave()
		var react := cycle >= .48 and cycle < 1. and _reaction_cycle != cycle_idx
		if react:_reaction_cycle = cycle_idx
		if sip!=last_sip:
			stage.sound("card" if sip else "deal")
			last_sip = sip
		for i in props.size():
			var active:bool = data.alive[(seat+i)%names.size()]
			var mug = props[i]
			mug.liquid = drink.color
			if active and react:_react(i,drink.id)
			mug.level = cycle-4. if cycle>=4. else 1.-.25*sip
			mug.modulate = Color.WHITE if active else Color("#666666")
			var lift := sin(PI*fmod(t+.04*i,1.)) if active and sip<4 else 0.
			var anchor:Vector2 = stage.SEATS[stage.lanes[i]]
			var side := signf(anchor.x)
			var near := anchor.y>0
			var start:Vector2 = stage.CENTER+anchor*.52
			var head:Sprite2D = stage.actors[i].get_part("head")
			var lip:Vector2 = head.to_global(head.get_rect().get_center())+Vector2(-side*6,8)
			mug.position = start.lerp(lip,lift)
			mug.rotation = lift*.30*side
			var elbow := stage.CENTER+Vector2(side*(13 if near else 17),anchor.y*.66+2-lift*1.6)
			var handle:Vector2 = mug.position+Vector2(side*3,-3).rotated(mug.rotation)
			stage.reach(i,elbow,handle)
			stage.actors[i].get_part("head").rotation = -.12*side*lift
			mug.queue_redraw()
		result.text = ("Бармен наливает  ·  " if sip==4 else "Глоток %d / 4  ·  "%[sip+1])+drink.name
	else:
		hint.text = "РУЛЕТКА СУДЬБЫ   /   Печать выводит из раунда"
		if data.move_id>seen_move:
			seen_move = data.move_id
			_present_turn(data)
		if presenting:return
		var who := posmod(data.turn-seat,names.size())
		result.text = ("Ваш ход" if who==0 else "Ход  ·  "+str(names[who]))+"     /     %d из 9"%(data.step+1)
		controls.get_child(0).disabled = who!=0 or t<data.delay
	for i in names.size():
		if not data.alive[(seat+i)%names.size()]:
			stage.actors[i].get_part("head").rotation = .23
	if not data.alive[seat]:result.text = "Вы наблюдаете"
	if data.finished:
		if data.winner>=0:
			var head = stage.actors[posmod(data.winner-seat,names.size())].get_part("head")
			var push := create_tween().set_trans(Tween.TRANS_SINE)
			push.tween_property(stage.camera,"position",head.global_position,.58)
			push.parallel().tween_property(stage.camera,"zoom",Vector2.ONE*12,.58)
		controls.hide()
		result.text = "Ничья" if data.winner<0 else "Победа  ·  "+str(names[posmod(data.winner-seat,names.size())])
		stage.sound("crowd")

# Shared toast: reuse the existing bartender, mug and native seated rig.
# Only the host grants the effect; this clock is presentation-only.
func _process(delta:float)->void:
	if mode=="toast" and started and not _toast_final:
		_toast_clock=minf(ToastRules.FINISH_TIME,_toast_clock+delta)
		_sync_toast(_toast_clock)

func _capture_toast_rest()->void:
	for i in names.size():
		var rig=stage.actors[i]
		var side:String=stage.HANDS[stage.lanes[i]]
		for part in ["upper_arm_","forearm_","hand_"]:
			var joint:Bone2D=rig._bones[part+side]
			var art:Sprite2D=rig.get_part(part+side)
			_toast_rest_poses.append([joint,joint.transform,art,art.z_index,art.z_as_relative])
		var head:Sprite2D=rig.get_part("head")
		_toast_rest_poses.append([head,head.transform,head,head.z_index,head.z_as_relative])

func _restore_toast_rest()->void:
	if _toast_restored:return
	_toast_restored=true
	for entry in _toast_rest_poses:
		entry[0].transform=entry[1]
		entry[2].z_index=entry[3]
		entry[2].z_as_relative=entry[4]

func _sync_toast(t:float)->void:
	if _toast_final:return
	_service_time(t)
	if not service_done:return
	var drink:=OysterLoreData.get_drink(toast_drink_id)
	hint.visible_ratio=1.
	if t<0.:
		hint.text="СЧЁТЧИК   /   За тех, кто вернулся!"
		result.text="Общий тост  ·  %d"%ceili(-t)
		return
	var lift:=ToastRules.lift(t)
	if not _toast_raised:
		_toast_raised=true
		stage.sound("impact")
	var react:=t>=1.58 and not _toast_reacted
	if react:
		_toast_reacted=true
		stage.sound("card")
	for i in props.size():
		var mug=props[i]
		var anchor:Vector2=stage.SEATS[stage.lanes[i]]
		var side:=signf(anchor.x)
		var near:=anchor.y>0.
		var rest:Vector2=stage.CENTER+anchor*.52
		var head:Sprite2D=stage.actors[i].get_part("head")
		var lip:Vector2=head.to_global(head.get_rect().get_center())+Vector2(-side*6,8)
		mug.position=rest.lerp(lip,lift)
		mug.rotation=lift*.30*side
		mug.level=ToastRules.level(t)
		mug.queue_redraw()
		if t<2.4:
			var elbow:=stage.CENTER+Vector2(side*(13 if near else 17),anchor.y*.66+2-lift*1.6)
			var handle:Vector2=mug.position+Vector2(side*3,-3).rotated(mug.rotation)
			stage.reach(i,elbow,handle)
			head.rotation=-.12*side*lift
		if react:_react(i,drink.id)
	if t>=2.4:_restore_toast_rest()
	result.text="За возвращение!  ·  "+str(drink.name) if t<1.6 else "Тост завершён · ожидаем подтверждение"

func finish_toast(text:String)->void:
	if _toast_final:return
	_sync_toast(ToastRules.FINISH_TIME)
	_toast_final=true
	result.text=text
	hint.text="СЧЁТЧИК   /   До следующего вечера."
	stage.sound("crowd")

class Mug extends Node2D:
	var liquid := Color("#e79a31")
	var level := 1.
	func _draw() -> void:
		var ink := Color("#201b12")
		draw_arc(Vector2(2,-3),1.8,-PI*.55,PI*.55,12,ink,1.6)
		draw_arc(Vector2(2,-3),1.8,-PI*.55,PI*.55,12,Color("#daba73"),.65)
		draw_rect(Rect2(-2.6,-6,5.2,6.6),ink)
		draw_rect(Rect2(-2.15,-5.7,4.3,5.7),Color("#8e9984"))
		draw_rect(Rect2(-2,-5*level,4,5*level),liquid)
		if level<.01:return
		for i in 6:
			draw_circle(Vector2(-1.7+i*.65,-5*level-.4),.76 if i%2 else .59,Color("#fff0bb"))
			draw_circle(Vector2(sin(i*12.)*1.6,-level*fmod(Time.get_ticks_msec()*.003+i,5.)),.17,Color("#ffed9f"))
		draw_line(Vector2(-1.6,-4),Vector2(-1.6,-.6),Color.WHITE,.23)

# Only confirmed turns get a cutaway. The prop never uses combat logic.
func _present_turn(data:Dictionary) -> void:
	presenting = true
	controls.hide()
	var who := posmod(data.actor-seat,names.size())
	result.text = names[who]
	var rig = stage.actors[who]
	var head:Sprite2D = rig.get_part("head")
	var center := head.to_global(head.get_rect().get_center())
	var side := 1. if stage.lanes[who]<2 else -1.
	var limb:String = stage.HANDS[stage.lanes[who]]
	var rest:Vector2 = rig._palm_world(limb)
	var elbow:Vector2 = rig._bones["forearm_"+limb].global_position
	var saved := []
	for key in ["upper_arm_","forearm_","hand_"]:
		var joint:Bone2D = rig._bones[key+limb]
		var art:Sprite2D = rig.get_part(key+limb)
		saved.append([joint,joint.transform,art,art.z_index,art.z_as_relative])
	var prop := Sprite2D.new()
	prop.texture = preload("res://assets/weapons/held_hd/sw_model_10.png")
	prop.centered = false
	prop.offset = Vector2(-60,-74)
	prop.scale = Vector2(-side,.999)*.065
	prop.z_index = 900
	stage.room.add_child(prop)
	var target := center+Vector2(side*14,4)
	var pose := func(t:float):
		var palm := rest.lerp(target,t)+Vector2(side*4*sin(PI*t),0)
		stage.reach(who,elbow.lerp(center+Vector2(side*9,13),t),palm)
		prop.position = palm
		prop.rotation = side*lerpf(1.3,.16,t)
		prop.modulate.a = minf(1.,t*5)
	pose.call(0.)
	var shot := create_tween().set_trans(Tween.TRANS_SINE)
	shot.tween_property(stage.camera,"position",center+Vector2(side*4,4),.35)
	shot.parallel().tween_property(stage.camera,"zoom",Vector2.ONE*15,.35)
	shot.parallel().tween_method(pose,0.,1.,.51)
	shot.tween_interval(.25)
	shot.tween_callback(func():
		stage.sound("card")
		result.text = "Чёрная печать  ·  Выбывает "+str(names[who]) if data.out>=0 else "Ход переходит дальше")
	shot.tween_interval(.18)
	shot.tween_method(pose,1.,0.,.42)
	shot.parallel().tween_property(stage.camera,"position",stage.CENTER+Vector2(0,3),.42)
	shot.parallel().tween_property(stage.camera,"zoom",Vector2.ONE*6.2,.42)
	await shot.finished
	prop.queue_free()
	for entry in saved:
		entry[0].transform = entry[1]
		entry[2].z_index = entry[3]
		entry[2].z_as_relative = entry[4]
	presenting = false
	controls.show()
	sync(state)
