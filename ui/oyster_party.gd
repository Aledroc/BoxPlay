extends Control
signal action(mask:int,color:String,version:int)
const FONT = preload("res://assets/fonts/field/Oswald-Bold.ttf")
const SAFE_KEY_POOL: Array[int] = [
	KEY_A, KEY_B, KEY_C, KEY_D, KEY_E, KEY_F, KEY_G, KEY_H, KEY_I, KEY_J, KEY_K, KEY_L, KEY_M,
	KEY_N, KEY_O, KEY_P, KEY_Q, KEY_R, KEY_S, KEY_T, KEY_U, KEY_V, KEY_W, KEY_X, KEY_Y, KEY_Z,
	KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9
]
var active_keys: Array[int] = [KEY_A, KEY_S, KEY_D, KEY_F]
var _pressed_slots := 0
var _key_grace_timer := 0.0
var _last_cycle_idx := -1
var _last_pour_cycle := -1
var _key_flash_timer := 0.0
var _drunk_level := 0.0
var _fx_time := 0.0
var _drunk_rect: ColorRect
var _drunk_mat: ShaderMaterial
var _swap_banner: Label
var _bartender_node: Node2D
var _bartender_home := Vector2.ZERO
var _bartender_rig
var _pitcher: Pitcher
var _pour_tween: Tween
var skin := ""
var mode := ""
var names := []
var stage := preload("res://ui/delta9_stage.gd").new()
var seat := 0
var state := {}
var started := false
var mask := 0
var toggle := false
var props := []
var controls := HBoxContainer.new()
var hint := Label.new()
var result := Label.new()
var seen_move := 0
var presenting := false
var last_sip := -1
var skipped := false
var typing:Tween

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
	if mode=="foam":
		_serve()
		hint.text = "СЧЁТЧИК   /   Держи пену в кружке. Следи за клавишами!"
		for i in names.size():
			var mug := Mug.new()
			stage.room.add_child(mug)
			mug.position = stage.CENTER+Vector2(0,-11)
			mug.hide()
			mug.scale.x = signf(stage.SEATS[stage.lanes[i]].x)
			mug.z_index = 901
			props.append(mug)
			var pos:Vector2 = stage.CENTER+stage.SEATS[stage.lanes[i]]*.52
			var slide := mug.create_tween().set_trans(Tween.TRANS_SINE)
			slide.tween_interval(.55+.27*i)
			slide.tween_callback(mug.show)
			slide.tween_property(mug,"position",pos,.55)
		for i in 4:
			var b := Button.new()
			b.text = "  "+_key_label(active_keys[i])+"  "
			b.focus_mode = FOCUS_NONE
			b.pressed.connect(_switch.bind(i))
			controls.add_child(b)
		_randomize_keys(false)
		_build_drunk_fx()
		var alt := Button.new()
		alt.text = "Режим удержания"
		alt.focus_mode = FOCUS_NONE
		alt.pressed.connect(func():
			toggle = not toggle
			alt.text = "Режим фиксации" if toggle else "Режим удержания")
		controls.add_child(alt)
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

func _serve() -> void:
	var room = stage.room
	room._add_npc("Server","oyster_counter",2,22,129,false)
	var server: Node2D = room.get_node("Server")
	server.z_index = 20
	_bartender_node = server
	_bartender_home = server.position
	_bartender_rig = room.npc_rigs.back()
	_pitcher = Pitcher.new()
	_pitcher.position = Vector2(5, -7)
	_pitcher.z_index = 25
	server.add_child(_pitcher)
	var head = _bartender_rig.get_part("head")
	var serve := create_tween().set_trans(Tween.TRANS_SINE)
	stage.camera.position = stage.CENTER+Vector2(0,-18)
	stage.camera.zoom = Vector2.ONE*11
	serve.tween_property(head,"rotation",.13,.28)
	serve.tween_property(head,"rotation",0.,.24)
	serve.tween_callback(stage.sound.bind("impact"))
	serve.tween_property(stage.camera,"position",stage.CENTER+Vector2(0,3),.9)
	serve.parallel().tween_property(stage.camera,"zoom",Vector2.ONE*6.2,.9)
	serve.tween_callback(_animate_bartender_pour.bind(0.22))

func _build_drunk_fx() -> void:
	_drunk_rect = ColorRect.new()
	_drunk_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_drunk_rect.mouse_filter = MOUSE_FILTER_IGNORE
	_drunk_rect.z_index = 30
	_drunk_mat = ShaderMaterial.new()
	_drunk_mat.shader = preload("res://effects/oyster_drink_fx.gdshader")
	_drunk_rect.material = _drunk_mat
	add_child(_drunk_rect)
	_swap_banner = Label.new()
	_swap_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_swap_banner.add_theme_font_override("font", FONT)
	_swap_banner.add_theme_font_size_override("font_size", 26)
	_swap_banner.modulate = Color("#ffd966")
	_swap_banner.z_index = 35
	_swap_banner.anchor_left = 0.0
	_swap_banner.anchor_right = 1.0
	_swap_banner.anchor_top = 0.14
	_swap_banner.offset_bottom = 44
	_swap_banner.text = "СМЕНА КЛАВИШ!"
	_swap_banner.visible = false
	add_child(_swap_banner)

func _key_label(k: int) -> String:
	var s := OS.get_keycode_string(k)
	return s if s != "" else "?"

func _randomize_keys(with_grace: bool) -> void:
	var pool := SAFE_KEY_POOL.duplicate()
	var prev := active_keys.duplicate()
	var next_keys: Array[int] = []
	for i in 4:
		var tries := 0
		var pick: int = pool[randi() % pool.size()]
		while (next_keys.has(pick) or (i < prev.size() and pick == prev[i])) and tries < 24:
			pick = pool[randi() % pool.size()]
			tries += 1
		next_keys.append(pick)
	active_keys = next_keys
	_pressed_slots = 0
	for i in mini(4, controls.get_child_count()):
		var b := controls.get_child(i) as Button
		if b:
			b.text = "  " + _key_label(active_keys[i]) + "  "
	if with_grace:
		_key_grace_timer = 1.85
		_key_flash_timer = 1.35
		if is_instance_valid(_swap_banner):
			_swap_banner.visible = true
			_swap_banner.modulate.a = 1.0

func _animate_bartender_pour(per_mug := 0.20) -> void:
	if not is_instance_valid(_bartender_node) or not is_instance_valid(_pitcher):
		return
	if _pour_tween and _pour_tween.is_valid():
		_pour_tween.kill()
	_pour_tween = create_tween().set_trans(Tween.TRANS_SINE)
	var head = _bartender_rig.get_part("head") if _bartender_rig else null
	for i in props.size():
		var mug = props[i]
		if not is_instance_valid(mug):
			continue
		var target_pos: Vector2 = stage.CENTER + stage.SEATS[stage.lanes[i]] * 0.48 + Vector2(0, -10)
		_pour_tween.tween_property(_bartender_node, "position", target_pos, per_mug)
		_pour_tween.tween_callback(func():
			_pitcher.pouring = true
			_pitcher.rotation = -0.65
			stage.sound("deal")
		)
		if head:
			_pour_tween.parallel().tween_property(head, "rotation", 0.14, per_mug * 0.45)
		_pour_tween.tween_property(mug, "level", 1.0, per_mug * 0.9)
		_pour_tween.tween_callback(func():
			_pitcher.pouring = false
			_pitcher.rotation = 0.0
		)
		if head:
			_pour_tween.parallel().tween_property(head, "rotation", 0.0, per_mug * 0.35)
	_pour_tween.tween_property(_bartender_node, "position", _bartender_home, 0.26)

func _process(delta: float) -> void:
	if mode != "foam":
		return
	_fx_time += delta
	if _key_grace_timer > 0.0:
		_key_grace_timer = maxf(0.0, _key_grace_timer - delta)
		if _key_grace_timer <= 0.0:
			mask = _pressed_slots
			action.emit(mask, "", 0)
	if _key_flash_timer > 0.0 and is_instance_valid(_swap_banner):
		_key_flash_timer = maxf(0.0, _key_flash_timer - delta)
		_swap_banner.modulate.a = clampf(_key_flash_timer, 0.0, 1.0)
		if _key_flash_timer <= 0.0:
			_swap_banner.visible = false
	if is_instance_valid(_drunk_mat):
		_drunk_mat.set_shader_parameter("time_sec", _fx_time)
		_drunk_mat.set_shader_parameter("intensity", _drunk_level)
		_drunk_mat.set_shader_parameter("sway_amp", 0.45 + _drunk_level * 0.55)
		_drunk_mat.set_shader_parameter("double_vision", 0.25 + _drunk_level * 0.72)
		_drunk_mat.set_shader_parameter("chroma", 0.20 + _drunk_level * 0.65)
		_drunk_mat.set_shader_parameter("tint_color", Vector3(0.95, 0.72, 0.28))
		_drunk_mat.set_shader_parameter("tint_strength", 0.22)
		_drunk_mat.set_shader_parameter("vignette", 0.35 + _drunk_level * 0.55)
	if is_instance_valid(stage) and is_instance_valid(stage.camera) and _drunk_level > 0.05 and started:
		stage.camera.rotation = sin(_fx_time * 1.45) * 0.025 * _drunk_level
		stage.camera.offset = Vector2(cos(_fx_time * 1.2) * 3.0, sin(_fx_time * 1.7) * 2.0) * _drunk_level
	if is_instance_valid(_pitcher) and _pitcher.pouring:
		_pitcher.queue_redraw()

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

func _switch(i:int) -> void:
	mask ^= 1<<i
	action.emit(mask,"",0)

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
	if i == 0 and e.pressed and not skipped and (state.is_empty() or state.time < -1.):
		skipped = true
		typing.kill()
		hint.visible_ratio = 1.
		return
	if toggle:
		if e.pressed:
			_pressed_slots ^= 1 << i
			_switch(i)
	else:
		_pressed_slots = (_pressed_slots | (1 << i)) if e.pressed else (_pressed_slots & ~(1 << i))
		if _key_grace_timer > 0.0:
			mask |= _pressed_slots
		else:
			mask = _pressed_slots
		action.emit(mask, "", 0)

func sync(data:Dictionary) -> void:
	state = data
	var t:float = data.time
	if t<0:
		if mode=="foam" and t> -1.:
			hint.text = "Зажми ПРОБЕЛ к началу раунда"
		result.text = "Старт  ·  %d"%ceili(-t)
		return
	hint.visible_ratio = 1.
	if mode=="foam":
		var cycle_idx := floori(t / 5.0)
		_drunk_level = clampf(0.14 + float(cycle_idx) * 0.16 + maxf(0.0, t) * 0.012, 0.0, 1.0)
		if cycle_idx != _last_cycle_idx:
			_last_cycle_idx = cycle_idx
			if cycle_idx > 0:
				_randomize_keys(true)
		hint.text = "Держи подсвеченные клавиши! · Опьянение %d%%" % int(round(_drunk_level * 100.0))
		var n := mini(4,1+floori(t/10.))
		for i in 4:
			var b := controls.get_child(i) as Button
			b.modulate = Color("#95e89b") if (_pressed_slots & (1<<i)) else (Color("#ffb856") if i<n else Color("#646859"))
		var cycle := fmod(t,5.)
		var sip := mini(4,int(cycle))
		if sip == 4 and _last_pour_cycle != cycle_idx:
			_last_pour_cycle = cycle_idx
			_animate_bartender_pour(0.18)
		if sip!=last_sip:
			stage.sound("card" if sip else "deal")
			last_sip = sip
		for i in props.size():
			var active:bool = data.alive[(seat+i)%names.size()]
			var mug = props[i]
			mug.level = cycle-4. if cycle>=4. else 1.-.25*sip
			mug.modulate = Color.WHITE if active else Color("#666666")
			var lift := sin(PI*fmod(t+.04*i,1.)) if active and sip<4 else 0.
			var anchor:Vector2 = stage.SEATS[stage.lanes[i]]
			var side := signf(anchor.x)
			var near := anchor.y>0
			var start:Vector2 = stage.CENTER+anchor*.52
			var lip:Vector2 = stage.CENTER+Vector2(side*(13 if near else 16),anchor.y-6)
			mug.position = start.lerp(lip,lift)
			mug.rotation = lift*.30*side
			var elbow := stage.CENTER+Vector2(side*(13 if near else 17),anchor.y*.66+2-lift*1.6)
			var handle:Vector2 = mug.position+Vector2(side*3,-3).rotated(mug.rotation)
			stage.reach(i,elbow,handle)
			stage.actors[i].get_part("head").rotation = -.12*side*lift
			mug.queue_redraw()
		result.text = ("Бармен доливает пиво! · %d%%" if sip==4 else "Равновесие  ·  %d / 4  ·  Опьянение %d%%") % ([int(round(_drunk_level * 100.0))] if sip==4 else [sip+1, int(round(_drunk_level * 100.0))])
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

class Mug extends Node2D:
	var level := 1.
	func _draw() -> void:
		var ink := Color("#201b12")
		draw_arc(Vector2(2,-3),1.8,-PI*.55,PI*.55,12,ink,1.6)
		draw_arc(Vector2(2,-3),1.8,-PI*.55,PI*.55,12,Color("#daba73"),.65)
		draw_rect(Rect2(-2.6,-6,5.2,6.6),ink)
		draw_rect(Rect2(-2.15,-5.7,4.3,5.7),Color("#8e9984"))
		draw_rect(Rect2(-2,-5*level,4,5*level),Color("#e79a31"))
		for i in 6:
			draw_circle(Vector2(-1.7+i*.65,-5*level-.4),.76 if i%2 else .59,Color("#fff0bb"))
			draw_circle(Vector2(sin(i*12.)*1.6,-level*fmod(Time.get_ticks_msec()*.003+i,5.)),.17,Color("#ffed9f"))
		draw_line(Vector2(-1.6,-4),Vector2(-1.6,-.6),Color.WHITE,.23)

class Pitcher extends Node2D:
	var pouring := false
	func _draw() -> void:
		var ink := Color("#201b12")
		draw_rect(Rect2(-2.2, -4.5, 4.4, 5.2), ink)
		draw_rect(Rect2(-1.8, -4.1, 3.6, 4.4), Color("#7a4f28"))
		draw_line(Vector2(-2.0, -2.6), Vector2(2.0, -2.6), Color("#daba73"), 0.7)
		draw_arc(Vector2(2.1, -2.0), 1.4, -PI * 0.5, PI * 0.5, 8, Color("#daba73"), 0.7)
		if pouring:
			var sway := sin(Time.get_ticks_msec() * 0.03) * 0.4
			draw_line(Vector2(-2.0, -3.6), Vector2(-3.2 + sway, 8.5), Color("#f2b63d"), 1.6)
			draw_line(Vector2(-2.0, -3.6), Vector2(-3.2 + sway, 8.5), Color("#fff1b8"), 0.6)
			for i in 4:
				var y := 6.0 + fmod(Time.get_ticks_msec() * 0.02 + i * 1.4, 4.5)
				draw_circle(Vector2(-3.0 + sin(i * 5.0) * 1.5, y), 0.55, Color("#fff3c4"))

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
