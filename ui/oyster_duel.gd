extends Control
signal tap
var shared := false
var started := false
var seat := 0
var goal := 0.
var breath := 0.
var countdown := 4
var marks := []
var _torso_rest:Array[Vector2]=[]
var _opening_banter:=false
var _pressure_banter:=false

func start_round() -> void:
	started = true

func sync(data:Dictionary) -> void:
	elapsed = data.time
	goal = data.balance

func finish(text:String) -> void:
	if not result.is_empty():return
	result = text
	if text=="ПОБЕДА":goal = 1.
	elif text=="ПОРАЖЕНИЕ":goal = -1.
	elif text=="НИЧЬЯ":goal = 0.
	elapsed = maxf(elapsed,0.)
	stage.sound("impact")
	stage.sound("crowd")
	stage.play_banter("duel","tie" if text=="НИЧЬЯ" else "win",1 if text=="ПОРАЖЕНИЕ" else 0)
var skin := "boxhead"
var stage := preload("res://ui/delta9_stage.gd").new()
var elapsed := -3.
var effort := 0.
var balance := 0.
var last := -1.
var result := ""
var label := Label.new()
var skins:Array:
	get:return stage.skins
	set(value):stage.skins = value
var _player_rig:
	get:return stage.actors[0] if stage.actors.size()>0 else null
var _rival_rig:
	get:return stage.actors[1] if stage.actors.size()>1 else null

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(stage)
	stage.setup(skin,null,true)
	for i in 2:
		_torso_rest.append(stage.actors[i]._bones["torso"].position)
		var mark := Line2D.new()
		stage.room.add_child(mark)
		mark.z_index = 902
		mark.width = .23
		mark.default_color = Color("#593122")
		marks.append(mark)
	add_child(label)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",preload("res://assets/fonts/field/Oswald-Bold.ttf"))
	label.add_theme_font_size_override("font_size",24)
	label.modulate = Color("#ffe4aa")
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	stage.scale = Vector2.ONE*minf(size.x/1120.,size.y/640.)
	stage.position = (size-stage.size*stage.scale)*.5
	label.position = Vector2(0,stage.position.y+stage.size.y*stage.scale.y+22)
	label.size = Vector2(size.x,32)

func _input(event:InputEvent) -> void:
	if event.is_action_pressed("game_pause"):
		get_viewport().set_input_as_handled()
		queue_free()
	elif event is InputEventKey and event.keycode==KEY_SPACE and event.pressed:
		get_viewport().set_input_as_handled()
		if not event.echo and elapsed>=0 and result.is_empty():
			if shared:
				if started and seat>=0:tap.emit()
				return
			if elapsed-last<.105:return
			last = elapsed
			effort = minf(1.,effort+.30)

func _process(dt:float) -> void:
	if shared or not result.is_empty():
		balance = lerpf(balance,goal,1.-exp(-dt*17.))
	else:elapsed += dt
	if not shared and result.is_empty() and elapsed>=0:
		effort = move_toward(effort,0.,dt*1.14)
		var opposition := .53+.12*sin(elapsed*2.7)
		var limit := minf(1.,.15+elapsed*.085)
		balance = clampf(balance+(effort-opposition)*dt*.42,-limit,limit)
		if absf(balance)>=1. or elapsed>=24.:
			finish("ПОБЕДА" if balance>0 else "ПОРАЖЕНИЕ")
	if elapsed<0 and ceili(-elapsed)!=countdown:
		countdown = ceili(-elapsed)
		stage.sound("card")
	if elapsed>=0 and result.is_empty():
		if not _opening_banter:
			_opening_banter=true
			stage.play_banter("duel","start",0,true)
		if absf(balance)>.52 and not _pressure_banter:
			_pressure_banter=true
			stage.play_banter("duel","pressure",0 if balance<0. else 1)
		breath -= dt
		if breath<=0:
			stage.sound("strain")
			breath = 1.8-absf(balance)*.7
	var strain := sin(elapsed*24)*.17 if elapsed>0 and result.is_empty() else 0.
	var angle := balance*1.49
	# Tilt remains the original effort animation, now projected along
	# the shared diagonal of the two chair and elbow anchors.
	var sway := sin(angle)*3.3+strain
	var grip := stage.CENTER+Vector2(sway,-.45-5.3*cos(angle)-sway*.35)
	for i in 2:
		var sign_x := -1. if i==0 else 1.
		var elbow:Vector2 = stage.CENTER+stage.DUEL_ELBOWS[i]
		var palm := grip+Vector2(.92*sign_x,0).rotated(angle*.65)
		var rig=stage.actors[i]
		var torso:Bone2D=rig._bones["torso"]
		torso.position=_torso_rest[i]
		torso.rotation=balance*.12+strain*.04
		var limb:String=stage.HANDS[stage.lanes[i]]
		var shoulder:Vector2=rig._bones["upper_arm_"+limb].global_position
		var unit:float=rig._skeleton.global_scale.x
		var reach_length:float=(Vector2(rig._bases["forearm_"+limb]).length()+Vector2(rig._bases["hand_"+limb]).length())*unit
		var wrist:Vector2=palm-Vector2(rig._hands["hand_"+limb])*.60*unit
		# Bend upper body towards the table only as needed; pelvis stays seated.
		var lean:Vector2=(wrist-shoulder).normalized()*clampf(shoulder.distance_to(wrist)-reach_length*.91,0.,5.)
		torso.global_position+=lean
		var contact:=stage.reach_duel(i,elbow,palm)
		stage.reach_duel(i,stage.CENTER+stage.DUEL_SPARE_ELBOWS[i],stage.CENTER+stage.DUEL_SPARE_PALMS[i],true)
		var actual_elbow:Vector2=rig._bones["forearm_"+limb].global_position
		var strain_line:Line2D = marks[i]
		strain_line.points = PackedVector2Array([actual_elbow.lerp(contact,.22),actual_elbow.lerp(contact,.34)+Vector2(.44,0),actual_elbow.lerp(contact,.52),actual_elbow.lerp(contact,.66)+Vector2(.32,0)])
		strain_line.modulate.a = clampf(absf(balance)*.8+absf(strain),0.,.9)

		stage.actors[i].get_part("head").rotation = balance*.14+strain*.06
	label.text = "" if shared and not started else str(ceili(-elapsed)) if elapsed<0 else result
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#090e0b"))
	var action := "Выйти" if seat<0 or not result.is_empty() else "Выйти / сдаться"
	draw_string(ThemeDB.fallback_font,Vector2(16,23),"ESC   "+action,0,-1,14,Color("#cac6a5"))
	var w := size.x*.29
	var p := Vector2(size.x*.5,stage.position.y+stage.size.y*stage.scale.y+14.)
	draw_rect(Rect2(p-Vector2(w*.5,4),Vector2(w,8)),Color("#954d30"))
	draw_rect(Rect2(p-Vector2(w*.5,4),Vector2(w*(balance+1)*.5,8)),Color("#caba70"))
	draw_line(p-Vector2(0,8),p+Vector2(0,8),Color.WHITE,2)
