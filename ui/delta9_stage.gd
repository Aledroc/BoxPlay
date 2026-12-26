extends SubViewportContainer
## Private cinematic set. No lobby actors, physics or camera are moved.
const LoreVoice=preload("res://ui/lore_voice.gd")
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
var caption:RichTextLabel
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
	_create_caption()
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

func _create_caption()->void:
	caption=RichTextLabel.new()
	caption.bbcode_enabled=true
	caption.scroll_active=false
	add_child(caption)
	caption.position=Vector2(24,404)
	caption.size=Vector2(1072,66)
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_override("normal_font",VietnamTheme.FONT_DISPLAY)
	caption.add_theme_font_size_override("normal_font_size",29)
	caption.add_theme_color_override("default_color",Color("#ffe6b4"))
	caption.add_theme_color_override("font_outline_color",Color.BLACK)
	caption.add_theme_constant_override("outline_size",7)

var _banter_serial:=0
var _banter_tween:Tween
var _card_moves:=0

func play_banter(game:String,event:String,who:int=0,pair:bool=false)->void:
	if not is_instance_valid(caption) or skins.is_empty() or intro or who<0 or who>=skins.size():return
	_banter_serial+=1
	var serial:=_banter_serial
	if _banter_tween:_banter_tween.kill()
	_banter_tween=create_tween()
	var first:=OysterLoreData.get_banter(str(skins[who]),game,event)
	_show_banter_line(first)
	var hold:=maxf(clampf(str(first.text).length()*.042+1.6,2.4,4.2),LoreVoice.length_for(str(first.voice_key))+.25)
	_banter_tween.tween_interval(hold)
	if pair and skins.size()>1:
		var other:=(who+1)%skins.size()
		var second:=OysterLoreData.get_banter(str(skins[other]),game,event)
		_banter_tween.tween_callback(_show_banter_line.bind(second))
		_banter_tween.tween_interval(maxf(clampf(str(second.text).length()*.042+1.5,2.4,4.),LoreVoice.length_for(str(second.voice_key))+.25))
	_banter_tween.tween_callback(func():
		if serial==_banter_serial:
			LoreVoice.silence(caption)
			caption.text=""
			caption.rotation=0.)

# Finish with an actual exchange: the victor first, then each other seat.
# Each caption owns its complete voice duration, never overlays the next one.
var _result_banter_played:=false
func play_result_banter(game:String,winner:int)->void:
	if not is_instance_valid(caption) or skins.is_empty() or intro or _result_banter_played:return
	_result_banter_played=true
	if winner<0:
		play_banter(game,"tie",0,true);return
	if winner>=skins.size():return
	_banter_serial+=1
	var serial:=_banter_serial
	if _banter_tween:_banter_tween.kill()
	_banter_tween=create_tween()
	_banter_tween.tween_interval(.48)
	for item in result_banter_lines(game,winner):
		var line:Dictionary=item.line
		_banter_tween.tween_callback(_show_result_line.bind(int(item.seat),line))
		_banter_tween.tween_interval(maxf(clampf(str(line.text).length()*.042+1.6,2.4,5.2),LoreVoice.length_for(str(line.voice_key))+.25))
	_banter_tween.tween_callback(func():
		if serial==_banter_serial:
			LoreVoice.silence(caption);caption.text="";caption.rotation=0.)

func result_banter_lines(game:String,winner:int)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if winner<0 or winner>=skins.size():return result
	var order:Array[int]=[winner]
	for i in skins.size():
		if i!=winner:order.append(i)
	for i in order:
		var event:="win" if i==winner else "lose"
		result.append({"seat":i,"event":event,"line":OysterLoreData.get_banter(str(skins[i]),game,event)})
	return result

var _result_camera:Tween
func _show_result_line(seat:int,line:Dictionary)->void:
	_show_banter_line(line)
	if seat<0 or seat>=actors.size() or not is_instance_valid(camera):return
	if _result_camera:_result_camera.kill()
	var part:Sprite2D=actors[seat].get_part("head")
	if not is_instance_valid(part):return
	_result_camera=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_result_camera.tween_property(camera,"position",part.global_position+Vector2(0.,2.),.48)
	_result_camera.parallel().tween_property(camera,"zoom",Vector2.ONE*10.2,.48)

func _show_banter_line(line:Dictionary)->void:
	_line(str(line.speaker)+"  /  "+str(line.text))
	var mood:=str(line.mood)
	var key:=str(line.get("voice_key",""))
	if LoreVoice.length_for(key)>0.:
		if typing:typing.kill()
		var seconds:=LoreVoice.say(caption,key,true,str(line.speaker).length()+5,mood)
		if seconds<=0.:caption.visible_ratio=1.
	caption.modulate=Color("#efc487") if mood=="tense" else Color.WHITE
	if mood=="tense" and not LoreVoice.is_speaking(caption):
		caption.pivot_offset=caption.size*.5
		var wobble:=create_tween()
		wobble.tween_method(func(t:float):caption.rotation=sin(t*22.)*.004*(1.-t),0.,1.,.75)
	else:caption.rotation=0.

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
	LoreVoice.silence(caption)
	caption.text = value
	caption.visible_ratio = 0
	if typing:typing.kill()
	typing = caption.create_tween()
	typing.tween_property(caption,"visible_ratio",1.,.88)
	if value.begins_with("СЧЁТЧИК   /   По семь каждому."):
		if LoreVoice.length_for("bar_6")>0.:
			typing.kill()
			if LoreVoice.say(caption,"bar_6",true,"СЧЁТЧИК   /   ".length(),"amused")<=0.:caption.visible_ratio=1.

func begin() -> void:
	if not intro:return
	intro = false
	shots.kill()
	camera.rotation = 0.
	if typing:typing.kill()
	LoreVoice.silence(caption)
	caption.text = ""
	for c in deal:c.hide()
	camera.position = CENTER+Vector2(0,3)
	camera.zoom = Vector2.ONE*6.2
	ready_to_play.emit()
	play_banter("cards","start",0,true)

func focus_actor(who:int, final:bool) -> void:
	shots.kill()
	shots = create_tween()
	var head:Sprite2D = actors[who].get_part("head")
	if final:sound("crowd")
	_move(head.global_position+Vector2(0,1),14.,.46)
	shots.parallel().tween_property(head,"rotation",.10 if who else -.10,.32)
	shots.tween_property(head,"rotation",0.,.26)
	if final:
		play_result_banter("cards",who)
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
	_card_moves+=1
	if _card_moves%4==0:play_banter("cards","pressure",who)

# Real licensed non-musical foley, routed through the common SFX pool.
# Every client already displays the same authoritative event; no audio RPC.
const BAR_FOLEY:Dictionary={
	"card":["card1","card2"],"deal":["deal1","deal2"],"impact":["impact"],
	"crowd":["crowd"],"strain":["strain"],"pour":["pour"],"sip":["sip1","sip2"],
	"clink":["clink"]
}
var _last_foley:Dictionary={}
func sound(kind:String)->void:
	var variants:Array=BAR_FOLEY.get(kind,[])
	if variants.is_empty():return
	var n:int=0 if variants.size()==1 else (int(_last_foley.get(kind,-1))+1)%variants.size()
	_last_foley[kind]=n
	SoundManager.play_sound("bar/"+str(variants[n])+".ogg",1.,.025)
