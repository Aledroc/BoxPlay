extends Control
const LoreVoice=preload("res://ui/lore_voice.gd")
signal action(mask:int,color:String,version:int)
const FONT = preload("res://assets/fonts/field/Oswald-Bold.ttf")
const Reaction = preload("res://ui/oyster_drink_reaction.gd")
const FLIGHTS := [6, 1, 3, 5, 7, 2, 0, 9, 8, 4]
const FoamRules = preload("res://world/rooms/oyster_party_rules.gd")
var active_keys: Array[int] = []
var _foam_revision := -1
var _foam_fx:ShaderMaterial
var _foam_intensity := 0.
var _foam_target := 0.
var _foam_finished := false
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
var _opening_banter:=false
var _game_over_banter:=false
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
			for i in FoamRules.FOAM_KEY_COUNT:
				var b := Button.new()
				b.text = " ? "
				b.focus_mode = FOCUS_NONE
				b.mouse_filter = Control.MOUSE_FILTER_IGNORE
				VietnamTheme.apply_button(b,28)
				b.custom_minimum_size=Vector2(70,48)
				controls.add_child(b)
			bartender.mug.liquid = OysterLoreData.DRINKS[FLIGHTS[0]].color
			_setup_foam_fx()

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
	var initial_key:="bar_0" if mode=="toast" else ("bar_1" if mode=="foam" else "bar_2")
	if LoreVoice.length_for(initial_key)>0.:
		typing.kill()
		if LoreVoice.say(hint,initial_key,true,"СЧЁТЧИК   /   ".length(),"warm")<=0.:hint.visible_ratio=1.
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
	stage.sound("clink")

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
	if mode=="foam":_send_foam_keys()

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
	if mode!="foam" or i<0:return
	get_viewport().set_input_as_handled()
	if bool(state.get("foam_refill",false)) or _foam_revision<0:return
	_pressed_slots = (_pressed_slots | (1 << i)) if e.pressed else (_pressed_slots & ~(1 << i))
	mask = _pressed_slots
	action.emit(mask,"",_foam_revision)

func _send_foam_keys(force:bool=false)->void:
	if mode!="foam" or _foam_revision<0 or _foam_finished or bool(state.get("foam_refill",false)) or float(state.get("time",-1.))<0.:return
	var current:=0
	if get_window().has_focus():
		for i in active_keys.size():
			if Input.is_physical_key_pressed(active_keys[i]):current|=1<<i
	if current!=mask or force:
		_pressed_slots=current
		mask=current
		action.emit(mask,"",_foam_revision)

func _setup_foam_fx()->void:
	var copy:=BackBufferCopy.new()
	copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var overlay:=ColorRect.new()
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_foam_fx=ShaderMaterial.new()
	_foam_fx.shader=Shader.new()
	_foam_fx.shader.code="""shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float drunkenness=0.0;
void fragment(){
 vec2 uv=SCREEN_UV;
 vec2 p=uv-vec2(.5);
 float wobble=sin(TIME*1.6)*drunkenness*.047;
 mat2 swing=mat2(vec2(cos(wobble),sin(wobble)),vec2(-sin(wobble),cos(wobble)));
 uv=swing*p+vec2(.5)+vec2(sin(TIME*2.7),cos(TIME*1.9))*drunkenness*.018;
 vec3 c=textureLod(screen_tex,clamp(uv,vec2(.002),vec2(.998)),drunkenness*2.5).rgb;
 COLOR=vec4(c,1.0);
}"""
	overlay.material=_foam_fx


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
			hint.text = "Приготовься · три новые клавиши на каждый глоток"
		result.text = "Старт  ·  %d"%ceili(-t)
		return
	hint.visible_ratio = 1.
	if not _opening_banter and mode in ["foam","fate"]:
		_opening_banter=true
		stage.play_banter(mode,"start",0,true)
	if mode=="foam":
		var mugs:int=data.get("foam_mugs",0)
		var sip:int=data.get("foam_sip",0)
		var clock:float=data.get("foam_clock",0.)
		var refill:bool=data.get("foam_refill",false)
		var revision:int=data.get("foam_revision",-1)
		var next_keys:Array=data.get("foam_keys",[])
		if revision!=_foam_revision and next_keys.size()==3:
			_foam_revision=revision
			active_keys.assign(next_keys)
			mask=0
			_pressed_slots=0
			for i in 3:controls.get_child(i).text=_key_label(active_keys[i])
			_send_foam_keys(true)
		_foam_target=clampf(float(mugs)*.19,0.,1.)
		var seconds:=maxi(0,ceili(FoamRules.SIP_SECONDS+(FoamRules.FINAL_GRACE if sip==3 else 0.)-clock))
		hint.text="Держи три клавиши · %d с"%seconds if not refill else "Передышка · новая кружка"
		for i in 3:
			var b:=controls.get_child(i) as Button
			b.visible=not refill
			b.modulate=Color("#95e89b") if (_pressed_slots & (1<<i)) else Color("#ffb856")
		var drink:Dictionary=OysterLoreData.DRINKS[FLIGHTS[mugs%FLIGHTS.size()]]
		if refill and not data.finished:
			bartender.mug.liquid=drink.color
			bartender.present(names.size()+mugs,clampf(clock/FoamRules.POUR_SECONDS,0.,1.))
		elif bartender.visible:bartender.leave()
		var react:=mugs>0 and _reaction_cycle!=mugs
		if react:
			_reaction_cycle=mugs
			if not data.finished:stage.play_banter("foam","pressure",0)
		if not refill and not data.finished and revision!=last_sip and clock>=FoamRules.SIP_SECONDS*.38:
			stage.sound("sip")
			last_sip=revision
		for i in props.size():
			var active:bool = data.alive[(seat+i)%names.size()]
			var mug = props[i]
			mug.liquid = drink.color
			if active and react:_react(i,drink.id)
			mug.level = clampf(clock/FoamRules.POUR_SECONDS,0.,1.) if refill else clampf(1.-.25*(sip+minf(clock/FoamRules.SIP_SECONDS,1.)),0.,1.)
			mug.modulate = Color.WHITE if active else Color("#666666")
			var lift := sin(PI*clampf((clock+.04*i)/FoamRules.SIP_SECONDS,0.,1.)) if active and not refill else 0.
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
		result.text = ("Бармен наливает  ·  " if refill else "Кружка %d  ·  Глоток %d / 4  ·  "%[mugs+1,sip+1])+drink.name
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
		if not _game_over_banter:
			_game_over_banter=true
			stage.play_banter(mode,"win" if int(data.winner)>=0 else "tie",posmod(int(data.winner)-seat,names.size()) if int(data.winner)>=0 else 0)
		if _foam_finished:return
		_foam_finished=true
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
	if mode=="foam":
		_send_foam_keys()
		_foam_intensity=move_toward(_foam_intensity,_foam_target,delta*.22)
		if _foam_fx:_foam_fx.set_shader_parameter("drunkenness",_foam_intensity)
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
		var toast_line:=OysterLoreData.get_bar_toast(toast_drink_id)
		var caption:="СЧЁТЧИК   /   "+toast_line
		if hint.text!=caption:
			hint.text=caption
			var voice_key:=LoreVoice.key_for("counter",toast_line)
			if not voice_key.is_empty():LoreVoice.say(hint,voice_key,true,"СЧЁТЧИК   /   ".length(),"warm")
		result.text="Общий тост  ·  %d"%ceili(-t)
		return
	var lift:=ToastRules.lift(t)
	if not _toast_raised:
		_toast_raised=true
		stage.sound("clink")
		stage.play_banter("foam","start",0)
	var react:=t>=1.58 and not _toast_reacted
	if react:
		_toast_reacted=true
		stage.sound("sip")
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
	LoreVoice.say(hint,"bar_4",true,"СЧЁТЧИК   /   ".length(),"warm")
	stage.sound("crowd")

class Mug extends Node2D:
	var liquid := Color("#e79a31")
	var level := 1.
	func _draw() -> void:
		var ink:=Color("#201b12")
		var t:=Time.get_ticks_msec()*.001
		# Thick glass, a faceted body and an elliptical lip; foam rides the liquid level.
		draw_arc(Vector2(2.4,-3.15),1.85,-PI*.58,PI*.58,18,ink,1.65,true)
		draw_arc(Vector2(2.4,-3.15),1.85,-PI*.58,PI*.58,18,Color("#daba73"),.68,true)
		var outline:=PackedVector2Array([Vector2(-2.85,-6.45),Vector2(2.85,-6.45),Vector2(2.34,.40),Vector2(-2.34,.40),Vector2(-2.85,-6.45)])
		draw_colored_polygon(outline,Color("#78867a"))
		draw_polyline(outline,ink,.68,true)
		draw_colored_polygon(PackedVector2Array([Vector2(-2.23,-5.7),Vector2(2.23,-5.7),Vector2(1.84,.02),Vector2(-1.84,.02)]),Color("#aab6a0"))
		if level>.01:
			var top:=-5.2*level
			var half:=lerpf(1.82,2.18,level)
			var fill:=PackedVector2Array([Vector2(-half,top),Vector2(half,top),Vector2(1.82,-.1),Vector2(-1.82,-.1)])
			draw_colored_polygon(fill,liquid)
			draw_colored_polygon(PackedVector2Array([Vector2(-half,top),Vector2(-half+.72,top),Vector2(-1.12,-.1),Vector2(-1.82,-.1)]),liquid.lightened(.23))
			for i in 7:
				var wave:=sin(t*5.+i*.8)*.16+sin(rotation*5.)*(float(i)-3.)*.075
				draw_circle(Vector2(-half+.28+i*(half*2.-.56)/6.,top+wave-.14),.45+float(i%2)*.14,Color("#f9e3af"))
			for i in 12:
				var x:=sin(i*12.67)*1.45
				var y:=-fmod(t*(.72+float(i%3)*.2)+i*.42,5.2*level)
				draw_circle(Vector2(x,y),.11+float(i%3)*.045,Color("#ffe9ab"))
		draw_line(Vector2(-2.05,-5.4),Vector2(-1.64,-.5),Color("#e4e6cd"),.27,true)
		draw_line(Vector2(2.08,-5.5),Vector2(1.68,-.52),Color("#58675a"),.24,true)
		draw_arc(Vector2(0,-6.36),2.68,0,TAU,24,ink,.38,true)
		draw_line(Vector2(-2.2,-6.2),Vector2(2.2,-6.2),Color("#cfd4b5"),.20,true)
		draw_line(Vector2(-1.8,.1),Vector2(1.8,.1),Color("#eee0ae"),.22,true)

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
