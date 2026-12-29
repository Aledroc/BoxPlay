class_name StratagemPreview
extends Control

const FieldArt = preload("res://assets/stratagems/visuals/field_art.gd")
## A small, silent, local presentation loop. No mission nodes, input, network,
## gameplay, weapon instances, damage or timers are created by this catalogue.
const LOOP_SECONDS:=4.8
const FIELD_DROP_SECONDS:=1.45
const FIELD_ACTION_PREVIEWS:Array[String]=["pack_supply","pack_medical","pack_repair","pack_survey","pack_screen","field_lotus","field_stasis","field_stretcher","transport_evacuator"]
const NATIVE_PACK_IDS:Array[String]=["pack_supply","pack_medical","pack_repair","pack_survey","pack_screen"]
const PACK_RIG=preload("res://assets/characters/hero_reference_rig.gd")
const PACK_WEAR=preload("res://assets/stratagems/supply_flight/back_carry.gd")
var _native_stage:Node2D
var _native_owner:Node2D
var _native_partner:Node2D
var _native_wear:Sprite2D
var _native_item:=""
const MEDICAL_OCCUPIED:=preload("res://assets/vehicles/medical_delivery_patient.svg")

const GROUND:=preload("res://assets/missions/vn_lobby_style/lobby_jungle_ground.jpg")
const PLANT:=preload("res://assets/missions/foliage/approved_palm.png")
const CRATE:=preload("res://assets/stratagems/visuals/supply_crate.svg")
const BASE:=preload("res://assets/stratagems/visuals/turret_base.svg")
const WALL:=preload("res://assets/stratagems/visuals/sandbag_wall.svg")
const SMOKE:=preload("res://assets/effects/smoke_cloud.png")
const HERO_FRAMES:=preload("res://assets/characters/boxhead_frames.tres")
const INFECTED_FRAMES:=preload("res://assets/enemies/runner_frames.tres")
var item_id:=""
var elapsed:=0.0
var cue:=Color("#dfc37f")
var category:=""
var _head:Texture2D
var _asset_id:=""
var _redraw_timer: float = 0.0
var _field_light: TextureRect
var _ground: TextureRect
const BurnVisual := preload("res://effects/actor_burn.gd")
var _burns: Array[BurnVisual]=[]
var _napalm: ColorRect
var _mist: ColorRect
const FIELD_LIGHT_PATH := "res://ui/field_light_preview.gd"
var _frames:Array[Texture2D]=[]

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	_ground=TextureRect.new()
	_ground.texture=GROUND
	_ground.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_ground.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_ground.show_behind_parent=true
	_ground.modulate=Color(.87,.9,.76)
	add_child(_ground)
	_ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ground.offset_bottom=-28.
	clip_contents=true
	custom_minimum_size=Vector2(300,170)
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	visibility_changed.connect(_refresh_activity)
	_refresh_activity()

func select_item(id:String)->void:
	item_id=id
	elapsed=0.0
	_redraw_timer=0.0
	category=str(StratagemData.get_stratagem(id).get("category",""))
	cue=StratagemData.category_color(id)
	_asset_id=""
	_refresh_activity()
	queue_redraw()

func _refresh_activity()->void:
	var active:=is_visible_in_tree() and not item_id.is_empty()
	set_process(active)
	_refresh_native_pack(active)
	if active and item_id=="agent_orange":
		if not _mist:_mist=FieldArt.mist_layer(self,3.2)
		_mist.hide()
	elif _mist:
		_mist.hide()
		_mist.queue_free()
		_mist=null
	if active and item_id=="napalm_f4":
		if not _napalm:
			_napalm=ColorRect.new()
			_napalm.show_behind_parent=true
			_napalm.mouse_filter=Control.MOUSE_FILTER_IGNORE
			var mat:=ShaderMaterial.new()
			mat.shader=preload("res://entities/strikes/napalm_fire.gdshader")
			_napalm.material=mat
			add_child(_napalm)
		_napalm.hide()
	elif _napalm:
		_napalm.hide()
		_napalm.queue_free()
		_napalm=null
	for burn in _burns:
		burn.hide()
		burn.queue_free()
	_burns.clear()
	if active and item_id in ["napalm_f4","turret_flamer"]:
		for i in (4 if item_id=="napalm_f4" else 3):
			var burn:=BurnVisual.new()
			burn.seed_offset=2.37*i
			burn.process_mode=Node.PROCESS_MODE_DISABLED
			add_child(burn)
			burn.hide()
			_burns.append(burn)
	if active and item_id=="flare":
		if _field_light==null:
			# Load the plates only when the catalogue actually needs this card.
			var miniature:=load(FIELD_LIGHT_PATH) as Script
			_field_light=miniature.new() as TextureRect
			add_child(_field_light)
			_field_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_field_light.offset_bottom=-28.
		_field_light.call("show_moment",elapsed)
	elif _field_light!=null:
		_field_light.hide()
		_field_light.queue_free()
		_field_light=null
	if not active:
		_head=null;_frames.clear();_asset_id=""
		return
	if _asset_id==item_id:return
	_asset_id=item_id
	if item_id=="flare":
		_head=null;_frames.clear()
		return
	_head=null;_frames.clear()
	if FieldArt.HEADS.has(item_id):
		_head=FieldArt.HEADS[item_id]
	elif item_id in ["furry_mech","jeep_m151"]:
		_head=FieldArt.cargo_texture(item_id)
	elif item_id=="flak_m69":
		_head=load("res://assets/stratagems/vest_study/vest_views.gd").get_view(2,0,false)
	elif item_id in ["pack_supply","pack_medical","pack_repair","pack_survey","pack_courier","pack_screen","field_lantern","field_lure","field_lotus","field_stasis","field_stretcher","field_relay","field_crossing","support_smoke","transport_evacuator"]:
		_head=StratagemData.load_field_art(item_id)
	elif item_id=="prc25":
		_head=load("res://assets/stratagems/visuals/radio.svg")
	elif category=="equipment":
		var key:String={"m79":"m79_thumper","m67":"m67_recoilless"}.get(item_id,item_id)
		_head=load("res://assets/weapons/held_hd/"+key+".png")
	if category=="strike" or item_id in ["turret_mortar","turret_rocket"]:
		_frames.assign(FieldArt.explosion_frames())

func _process(delta:float)->void:
	elapsed=fposmod(elapsed+delta,LOOP_SECONDS)
	_redraw_timer += delta
	if _redraw_timer >= 0.033:
		_redraw_timer = 0.0
		if _field_light!=null:_field_light.call("show_moment",elapsed)
		_update_native_pack_pose(.033)
		queue_redraw()

# The catalogue uses actual live hero body parts and the same two-layer
# eight-direction backpack atlas as the game, not a floating icon.
func _refresh_native_pack(active:bool)->void:
	if not active or item_id not in NATIVE_PACK_IDS:
		if is_instance_valid(_native_stage):_native_stage.hide()
		return
	if not is_instance_valid(_native_stage):
		_native_stage=Node2D.new();_native_stage.name="NativeFieldActors";_native_stage.z_index=12;add_child(_native_stage)
		_native_owner=PACK_RIG.new();_native_owner.name="Owner";_native_stage.add_child(_native_owner)
		_native_partner=PACK_RIG.new();_native_partner.name="Partner";_native_stage.add_child(_native_partner)
		_native_owner.configure("gijoe",Vector2.ONE,Vector2.ZERO)
		_native_partner.configure("boxhead",Vector2.ONE,Vector2.ZERO)
		_native_owner.set_reference_item_mode(false);_native_partner.set_reference_item_mode(false)
		_native_wear=PACK_WEAR.new();_native_wear.attach(_native_owner)
	if _native_item!=item_id:
		_native_item=item_id;_native_wear.equip(item_id,7)
	_native_stage.show();_update_native_pack_pose(.033)

func _update_native_pack_pose(delta:float)->void:
	if not is_instance_valid(_native_stage) or not _native_stage.visible or item_id not in NATIVE_PACK_IDS:return
	var h:=maxf(90.,size.y-28.)
	var moment:=smoothstep(2.55,4.35,elapsed)
	var pos:=_field_positions(h)
	var own_at:=pos[0]
	var ally_at:=pos[1]
	var pair_close:=item_id in ["pack_supply","pack_medical"]
	var rig_scale:=minf(1.72,h/108.)
	_native_owner.position=own_at;_native_owner.scale=Vector2.ONE*rig_scale
	_native_partner.position=ally_at;_native_partner.scale=Vector2.ONE*rig_scale
	var f:=own_at.direction_to(ally_at) if pair_close and elapsed>=2.0 else Vector2(1,-1).normalized()
	_native_owner.update_pose(7,f,f*70. if elapsed>FIELD_DROP_SECONDS and elapsed<2.55 else Vector2.ZERO,false,false,delta,Color.WHITE)
	if elapsed>2.55 and item_id in ["pack_supply","pack_medical","pack_repair"]:_native_owner.apply_field_aid_pose(f,moment)
	_native_wear.face(7);_native_wear.visible=elapsed>=2.05
	_native_partner.update_pose(3,-f,Vector2.ZERO,false,false,delta,Color.WHITE)
	_native_partner.visible=item_id!="pack_repair"

func _icon(tex:Texture2D,center:Vector2,extent:Vector2,tint:=Color.WHITE)->void:
	if not tex:return
	var dims:=tex.get_size()
	if dims.x<=0 or dims.y<=0:return
	var fitted:=dims*minf(extent.x/dims.x,extent.y/dims.y)
	draw_texture_rect(tex,Rect2(center-fitted*.5,fitted),false,tint)

func _actor(frames:SpriteFrames,animation:String,point:Vector2,height:float,grounded:=true,frame_rate:=8.0)->void:
	if not frames.has_animation(animation):return
	var n:=frames.get_frame_count(animation)
	if n<=0:return
	var frame:=frames.get_frame_texture(animation,int(elapsed*frame_rate)%n)
	if grounded:
		_icon(GameGroundShadow.CONTACT,point,Vector2(height*.44,height*.17))
	_icon(frame,point-Vector2(0,height*.31),Vector2(height,height))

func _ring(point:Vector2,radius:float,color:Color)->void:
	draw_set_transform(point,0,Vector2(1.,.60))
	draw_arc(Vector2.ZERO,radius,0,TAU,48,color,2.,true)
	draw_set_transform(Vector2.ZERO)

func _smoke(point:Vector2,phase:float,tint:Color,extent:=44.0)->void:
	var p:=clampf(phase,0.,1.)
	_icon(SMOKE,point-Vector2(0,p*28.),Vector2.ONE*extent*(.8+p*.55),Color(tint.r,tint.g,tint.b,(1.-p)*.75))

func _effect(point:Vector2,phase:float,extent:float)->void:
	if phase<0 or phase>1 or _frames.is_empty():return
	_icon(_frames[mini(int(phase*_frames.size()),_frames.size()-1)],point-Vector2(0,extent*.2),Vector2.ONE*extent)

func _draw()->void:
	if item_id.is_empty():return
	if item_id=="flare" and _field_light!=null:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#172422"))
		draw_rect(Rect2(0,size.y-28.,size.x,28.),Color("#202b28"))
		var legend:=str(_field_light.call("moment_label",elapsed))
		draw_string(VietnamTheme.FONT_REGULAR,Vector2(9,size.y-10),legend,HORIZONTAL_ALIGNMENT_LEFT,size.x-18,12,Color("#eee1be"))
		draw_rect(Rect2(0,size.y-2.,size.x*elapsed/LOOP_SECONDS,2),cue)
		return
	var h := size.y-28.
	var focus := Vector2(size.x*.53,h*.69)
	var t := elapsed
	var bamboo := preload("res://assets/missions/foliage/approved_bamboo.png")
	var fern := preload("res://assets/missions/foliage/approved_fern.png")
	var grass := preload("res://assets/missions/foliage/grass_tuft.png")
	for i in 12:
		var x := fposmod(.21+i*.618,1.)
		var y := .09+.78*float(i%2)+.07*sin(i*5.)
		_icon(grass,Vector2(x*size.x,y*h),Vector2(20,18))
	_icon(PLANT,Vector2(23,38),Vector2(77,102))
	_icon(bamboo,Vector2(size.x-18,29),Vector2(68,96))
	_icon(fern,Vector2(12,h-14),Vector2(54,48))
	_icon(fern,Vector2(size.x-20,h-11),Vector2(73,52))
	var hero := Vector2(size.x*.16,h*.8)
	if item_id not in FIELD_ACTION_PREVIEWS and item_id!="resupply":_actor(HERO_FRAMES,"handgun_stand_2",hero,110.)
	var label := ""
	if item_id in FIELD_ACTION_PREVIEWS:
		label = _field_delivery_preview(h) if t<FIELD_DROP_SECONDS else _field_action_preview(h)
	elif category=="strike":
		label = _strike(focus)
	elif category=="turret" and item_id!="barricade_sandbags":
		label = _defense(Vector2(size.x*.36,h*.57))
	elif item_id=="extraction":
		_ring(focus,48.,Color("ddd5aa"))
		_smoke(focus,fposmod(t,1.),Color("ffb74e"),65.)
		_icon(preload("res://assets/missions/op_helicopter.png"),focus-Vector2(0,40+maxf(0,1.9-t)*115),Vector2(204,147))
		label="ЭВАКУАЦИЯ  /  ВЕРТОЛЁТ НА ПОДХОДЕ" if t<1.9 else "ЭВАКУАЦИЯ  /  К БОРТУ"
	else:
		label = _drop(Vector2(focus.x,h*.77))
	draw_rect(Rect2(0,h,size.x,28),Color("202b28"))
	var font_size:=12
	while font_size>9 and VietnamTheme.FONT_REGULAR.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>size.x-18:font_size-=1
	draw_string(VietnamTheme.FONT_REGULAR,Vector2(9,size.y-10),label,HORIZONTAL_ALIGNMENT_LEFT,size.x-18,font_size,Color("#eee1be"))
	draw_rect(Rect2(0,size.y-2.,size.x*t/LOOP_SECONDS,2),cue)

# Local catalogue illustration, never an actual mission or simulated combat.
func _demo_meter(at:Vector2,value:float,color:Color)->void:
	draw_rect(Rect2(at-Vector2(23,0),Vector2(46,6)),Color("#25291e"))
	draw_rect(Rect2(at-Vector2(22,-1),Vector2(44*clampf(value,0.,1.),4)),color)
	draw_rect(Rect2(at-Vector2(23,0),Vector2(46,6)),Color("#a8a17c"),false,1.)

# Same small field, actor scale, parachute and landing smoke as the existing
# delivery previews. New support cards show delivery before their use.
func _field_positions(h:float)->Array[Vector2]:
	var step:=smoothstep(FIELD_DROP_SECONDS,2.55,elapsed)
	var close:=item_id in ["pack_supply","pack_medical"]
	var own_x:=lerpf(.18,.43 if close else .34,step)
	if item_id in NATIVE_PACK_IDS:
		own_x=lerpf(.18,.28,smoothstep(FIELD_DROP_SECONDS,2.05,elapsed)) if elapsed<2.05 else lerpf(.28,.43 if close else .34,smoothstep(2.05,2.55,elapsed))
	return [Vector2(size.x*own_x,h*.80),Vector2(size.x*(.57 if close else .67),h*(.65 if close else .80))]

func _field_delivery_preview(h:float)->String:
	var at:=Vector2(size.x*(.29 if item_id in NATIVE_PACK_IDS else .67 if item_id=="transport_evacuator" else .53),h*.76)
	var u:=1.-clampf(elapsed/FIELD_DROP_SECONDS,0.,1.)
	var heavy:=item_id=="transport_evacuator"
	var w:=104. if heavy else 65.
	var p:=at+Vector2(12.*sin(u*5.),-u*h*.54)
	_icon(GameGroundShadow.CONTACT,at+Vector2(0,10),Vector2(w,19),Color(1,1,1,1.-u*.7))
	FieldArt.rig(self,p-Vector2(0,w*.22),minf(w*1.35,h*.55),u)
	_icon(_head,p,Vector2(132,106) if heavy else Vector2(w,60))
	if item_id not in NATIVE_PACK_IDS:
		_actor(HERO_FRAMES,"handgun_stand_2",Vector2(size.x*.16,h*.8),110.)
	else:
		var positions:=_field_positions(h)
		_icon(GameGroundShadow.CONTACT,positions[0],Vector2(34,12))
		if item_id!="pack_repair":_icon(GameGroundShadow.CONTACT,positions[1],Vector2(34,12))
	return "СБРОС  /  "+str(StratagemData.get_stratagem(item_id).name).to_upper()

func _field_action_preview(h:float)->String:
	var phase:=smoothstep(FIELD_DROP_SECONDS,2.55,elapsed)
	var effect:=smoothstep(2.55,4.35,elapsed)
	var actor_height:=minf(110.,h*.76)
	var pos:=_field_positions(h)
	var a:=pos[0]
	var b:=pos[1]
	var c:=Color("#adbe82")
	var moving:=elapsed<2.55
	var label:=""
	if elapsed<FIELD_DROP_SECONDS+.4:
		_smoke(Vector2(size.x*.53,h*.76),(elapsed-FIELD_DROP_SECONDS)*2.5,Color("d4ba8a"))
	if item_id in NATIVE_PACK_IDS:
		if elapsed<2.05:_icon(_head,Vector2(size.x*.29,h*.76),Vector2(45,42))
		_icon(GameGroundShadow.CONTACT,a,Vector2(34,12))
		if item_id!="pack_repair":_icon(GameGroundShadow.CONTACT,b,Vector2(34,12))
	if item_id=="pack_repair" or item_id=="transport_evacuator":
		var vehicle:=FieldArt.cargo_texture("jeep_m151") if item_id=="pack_repair" else (MEDICAL_OCCUPIED if effect>.55 else _head)
		_icon(vehicle,b-Vector2(0,20),Vector2(132,106))
		if item_id!="pack_repair":_actor(HERO_FRAMES,"walk_2" if moving else "stand_2",a,actor_height)
		if item_id=="pack_repair":
			_demo_meter(b-Vector2(0,h*.53),lerpf(.38,.63,effect),c)
			label="КЛЁПКА / ПОДХОД" if moving else "КЛЁПКА / ВОССТАНОВЛЕНИЕ HP"
		else:
			if effect<=.55:
				var civilian:=preload("res://assets/missions/rescue_walk_atlas.svg")
				var point:=b-Vector2(56.*(1.-effect),20)
				draw_texture_rect_region(civilian,Rect2(point-Vector2(21,28),Vector2(42,56)),Rect2(0,0,144,192))
			label="САНИТАРНЫЙ ТРАНСПОРТ / ПОСАДКА" if effect<=.55 else "САНИТАРНЫЙ ТРАНСПОРТ / ПАССАЖИР В САЛОНЕ"
	elif item_id=="field_stretcher":
		var center:=Vector2(size.x*.51+effect*size.x*.10,h*.70)
		var shift:=Vector2(52,-24)
		var far:=center+shift
		var near:=center-shift
		var walking:=effect>.04
		_actor(HERO_FRAMES,"walk_2" if walking else "stand_6",far,actor_height)
		_icon(preload("res://assets/stratagems/field_stretcher_patient.svg"),center-Vector2(0,15),Vector2(112,90))
		_actor(HERO_FRAMES,"walk_2" if walking else "stand_2",near,actor_height)
		label="НОСИЛКИ / ЭВАКУАЦИОННАЯ ПАРА"
	elif item_id=="field_stasis":
		var center:=Vector2(size.x*.65,h*.73)
		var deployed:=smoothstep(FIELD_DROP_SECONDS,2.55,elapsed)
		var z:=Vector2(size.x*.72,h*.33).lerp(center+Vector2(12,-5),phase)+Vector2(0,12.*effect)
		_actor(INFECTED_FRAMES,"walk_4",z,actor_height*.76,true,3.0 if elapsed>2.55 else 8.0)
		_icon(_head,center-Vector2(0,8),Vector2(lerpf(75.,minf(140.,size.x*.44),deployed),48))
		_actor(HERO_FRAMES,"walk_2" if elapsed<2.55 else "stand_2",Vector2(size.x*lerpf(.18,.28,deployed),h*.80),actor_height*.83)
		_actor(HERO_FRAMES,"stand_2",Vector2(size.x*.18,h*.49),actor_height*.74)
		if elapsed>2.55:_demo_meter(z-Vector2(0,actor_height*.72),1.-effect*.12,Color("#c2af70"))
		label="ПОРОГ / РАЗВЁРТЫВАНИЕ" if elapsed<2.55 else "ПОРОГ / КОНТАКТ · ЗАМЕДЛЕНИЕ И УРОН"
	elif item_id=="field_lotus":
		_actor(HERO_FRAMES,"stand_2",a,actor_height)
		_icon(_head,b-Vector2(0,10),Vector2(55,52))
		if elapsed>2.55:_ring(b,40.,Color(.73,.80,.54,.8-effect*.3))
		for i in 2:
			var z:=Vector2(size.x*.89,h*.31+i*h*.25).lerp(b+Vector2(18+i*19,-24+i*24),phase)
			_actor(INFECTED_FRAMES,"stand_6" if elapsed>2.55 else "walk_6",z,actor_height*.73)
		label="КОЛЮЧИЙ ЛОТОС / ВРЕМЕННАЯ ОСТАНОВКА"
	else:
		if item_id not in NATIVE_PACK_IDS:
			_actor(HERO_FRAMES,"stand_6",b,actor_height)
			_actor(HERO_FRAMES,"walk_2" if moving else "stand_2",a,actor_height)

		if item_id=="pack_supply":
			_icon(CRATE,a.lerp(b,effect)-Vector2(0,22+sin(effect*PI)*7.),Vector2(24,22),Color(1,1,1,clampf(phase*(1.-effect),.0,1.)))
			_demo_meter(b-Vector2(0,actor_height*.78),lerpf(.20,.75,effect),c)
			label="ТЫЛОВИК / ПЕРЕДАЧА ПРИПАСОВ"
		elif item_id=="pack_medical":
			_demo_meter(b-Vector2(0,actor_height*.78),lerpf(.28,1.,effect),c)
			if effect>.05:draw_string(VietnamTheme.FONT_BOLD,b-Vector2(8,actor_height*.62+effect*20),"+",HORIZONTAL_ALIGNMENT_LEFT,-1,22,c)
			label="ШОВ / ВОССТАНОВЛЕНИЕ HP ТОВАРИЩА"
		elif item_id=="pack_screen":
			if phase>.8:
				_ring(a,28.,Color(.55,.78,.79,.8));_ring(b,28.*effect,Color(.55,.78,.79,.8))
			label="ЗАСЛОН / ПАРТНЁР ПОДТВЕРЖДАЕТ ЗАЩИТУ"
		else:
			if phase>.8:
				_ring((a+b)*.5-Vector2(0,55),18.+22.*effect,Color(.80,.75,.49,.8))
			label="ФАРА / ОБСЛЕДОВАНИЕ ДВУХ СЕКТОРОВ"
			if effect>.15:
				var map_rect:=Rect2(size.x*.35,7.,size.x*.44,h*.28)
				draw_rect(map_rect,Color("#26312b"));draw_rect(map_rect,Color("#a8a17c"),false,1.)
				for j in 5:
					var point:=map_rect.position+Vector2(map_rect.size.x*(.12+.18*j),map_rect.size.y*(.25+.35*(j%2)))
					if effect>(j+1)*.14:draw_circle(point,4.,Color("#e1c276"))
	return label

func _drop(at:Vector2)->String:
	var u := clampf(1.-elapsed/2.1,0.,1.)
	var p := at+Vector2(16*sin(5*u),-u*at.y*.54)
	var vehicle := item_id in ["jeep_m151","furry_mech"]
	var w := 104. if vehicle else (137. if item_id=="barricade_sandbags" else 72.)
	var rig_width := minf(w*1.35,at.y*(.43 if item_id=="reinforce" else .52))
	_icon(GameGroundShadow.CONTACT,at+Vector2(0,0 if item_id=="reinforce" else 13),Vector2(w,19),Color(1,1,1,1.-u*.7))
	if u>0:
		FieldArt.rig(self,p-Vector2(0,33 if item_id=="reinforce" else (32 if item_id=="barricade_sandbags" else w*.22)),rig_width,u)
	else:
		_smoke(at+Vector2(21,8),(elapsed-2.1)*1.8,Color("d4ba8a"))
		_smoke(at-Vector2(26,-8),(elapsed-2.1)*1.8,Color("d4ba8a"))
	if item_id=="reinforce":
		_actor(HERO_FRAMES,"handgun_stand_2",p,96.,false)
	elif vehicle:
		_icon(_head,p+Vector2(maxf(elapsed-2.1,0.)*14,-10),Vector2(132,106))
	elif item_id=="resupply":
		_icon(CRATE,p,Vector2(88,80))
		var f:=smoothstep(2.1,3.8,elapsed)
		var left:=at+Vector2(-lerpf(105.,66.,f),5)
		var right:=at+Vector2(lerpf(105.,66.,f),-4)
		_actor(HERO_FRAMES,"walk_2" if elapsed<3.8 else "stand_2",left,80.)
		_actor(HERO_FRAMES,"walk_6" if elapsed<3.8 else "stand_6",right,80.)
		if u==0:
			for i in 4:
				var filled:=i<4-int(f*2.)
				draw_rect(Rect2(at+Vector2(-23+i*12,-65),Vector2(9,8)),Color("#cfbf88") if filled else Color("#353c28"))
				_draw_supply_transfer(at,left,right,f)
	elif item_id=="barricade_sandbags":
		for i in 2:
			_actor(INFECTED_FRAMES,"attack_3" if u==0 else "walk_3",at+Vector2(i*39-19,-20-u*40),76.)
		draw_texture_rect(WALL,FieldArt.barricade_rect(p,137./114.),false)
	else:
		_icon(CRATE,p,Vector2(w,60))
		if _head and u==0:
			var rise := smoothstep(2.1,2.52,elapsed)
			_icon(_head,p-Vector2(0,62*rise+sin(elapsed*4)*3),(Vector2(168,139) if item_id=="flak_m69" else Vector2(133,75))*rise)
	if u>0 and item_id=="barricade_sandbags":return "СБРОС  /  ЗАГРАЖДЕНИЕ"
	if u>0: return "СБРОС  /  "+str(StratagemData.get_stratagem(item_id).name).to_upper()
	return {"reinforce":"ПОДКРЕПЛЕНИЕ В СТРОЮ","resupply":"ОБЩИЙ ЯЩИК / ПОРЦИИ ДЛЯ ОТРЯДА","barricade_sandbags":"ЗАГРАЖДЕНИЕ ДЕРЖИТ ПРОХОД","jeep_m151":"M151  /  К МАШИНЕ","furry_mech":"РЫСЬ  /  ГОТОВА К БОЮ","prc25":"PRC-25  /  БЫСТРЫЙ ВЫЗОВ","flak_m69":"M69  /  БРОНЕЗАЩИТА","pack_supply":"ТЫЛОВИК / ПОДБОР И ПЕРЕДАЧА","pack_medical":"ШОВ / ПОЛЕВАЯ ПОМОЩЬ","pack_repair":"КЛЁПКА / ПОМОЩЬ ЭКИПАЖУ","pack_survey":"ФАРА / СВЕРКА ОРИЕНТИРА","pack_courier":"СВЯЗКА / ПЕРЕДАЧА ДОКУМЕНТА","pack_screen":"ЗАСЛОН / ИГРОВАЯ ЗАЩИТА","field_lantern":"ПОЛЕВОЙ ПРОЖЕКТОР / УСТАНОВКА","field_lure":"ШУМОВОЙ МАЯК / УСТАНОВКА","field_lotus":"КОЛЮЧИЙ ЛОТОС / ИГРОВОЙ ОБЕРЕГ","field_stasis":"ПОРОГ / ИГРОВОЕ ПОЛЕ","field_stretcher":"НОСИЛКИ / ЭВАКУАЦИЯ","field_relay":"РЕТРАНСЛЯТОР / СВЕРКА МАРШРУТА","field_crossing":"ПЕРЕПРАВА / ДВА БЕРЕГА","support_smoke":"ТУМАН СВЯЗИ / ТОЧКА СБОРА","transport_evacuator":"САНИТАРНЫЙ ТРАНСПОРТ / ЭВАКУАЦИЯ"}.get(item_id,"ОРУЖИЕ ДОСТАВЛЕНО")

func _draw_supply_transfer(at:Vector2,left:Vector2,right:Vector2,f:float)->void:
	if f<=0. or f>=1.:return
	var endpoint:=left if f<.5 else right
	var progress:=fposmod(f*2.,1.)
	_icon(CRATE,at.lerp(endpoint,progress)-Vector2(0,20+sin(progress*PI)*12.),Vector2(20,18))

func _victim(p:Vector2,h:float,death_age:float,i:int,walk:="walk_4")->void:
	if death_age<0.:
		_actor(INFECTED_FRAMES,walk,p,h)
		return
	var side:=str(i%4)
	var key:="dying_"+side
	var count:=INFECTED_FRAMES.get_frame_count(key)
	var index:=int(death_age*count/.56)
	if index>=count:
		key="dead_"+side
		index=0
	var frame:=INFECTED_FRAMES.get_frame_texture(key,index)
	_icon(GameGroundShadow.CONTACT,p,Vector2(h*.52,h*.17))
	var fall:=smoothstep(.0,.56,death_age)
	_icon(frame,p-Vector2(0,h*lerpf(.31,.17,fall)),Vector2.ONE*h)

func _burn_frame(i:int,p:Vector2,h:float,walk:String,age:float)->void:
	if i>=_burns.size():return
	var burn:=_burns[i]
	burn.position=p+Vector2(6,-4)
	var frame:=int(elapsed*8)%INFECTED_FRAMES.get_frame_count(walk)
	burn.preview_frame(INFECTED_FRAMES.get_frame_texture(walk,frame),h)
	burn.show_moment(age)

func _defense(at:Vector2)->String:
	var t := elapsed
	var enemy := Vector2(size.x*.74,at.y+10)
	var interval:=1.4
	var index:=mini(2,int(t/interval))
	var impact:=.82 if item_id in ["turret_mortar","turret_rocket"] else 1.06
	var target:=Vector2.ZERO
	for i in 3:
		var age:=t-i*interval-impact
		var point:=enemy+Vector2(i*17,-34+i*36)
		point.x+=maxf(0.,-age)*7.
		_victim(point,87.,age,i)
		if item_id=="turret_flamer":_burn_frame(i,point,87.,"walk_4",age+impact-.08 if age<0. else -1.)
		if i==index:target=point-Vector2(0,17)
	_icon(GameGroundShadow.CONTACT,at+Vector2(0,30),Vector2(100,30))
	_icon(BASE,at,Vector2(94,84))
	var pivot := at-Vector2(0,15)
	var angle := (target-pivot).angle()
	var phase := (t-index*interval)/interval
	var tip := pivot+FieldArt.tip(item_id).rotated(angle)*1.8
	draw_set_transform(pivot,angle,Vector2.ONE*1.8)
	draw_texture_rect(_head,Rect2(-18,-12,49,25),false)
	draw_set_transform(Vector2.ZERO)
	match item_id:
		"turret_mortar","turret_rocket":
			var f := minf(phase*1.7,1.)
			var shell := tip.lerp(target,f)
			if item_id=="turret_mortar":shell.y-=sin(f*PI)*minf(72.,at.y*.64)
			if f<1.:
				_smoke(shell,.3,Color("ede0bd"),21.)
				if item_id=="turret_mortar":
					draw_circle(shell,4.,Color("252519"))
					draw_circle(shell-Vector2(1,1),2.,Color("ecb365"))
				else:_icon(preload("res://assets/sprites/weapons/rocket_projectile.svg"),shell,Vector2(29,17))
			_effect(target,(phase-.58)*2.5,81.)
		"turret_flamer":
			if phase>.8:return "ОГНЕМЁТ  /  БЛИЖНИЙ БОЙ"
			draw_set_transform(tip,angle)
			preload("res://effects/flame_jet.gd").draw_jet(self,Vector2.ZERO,tip.distance_to(target)+19.,t)
			draw_set_transform(Vector2.ZERO)
		_:
			if phase>.8:return "СЕКТОР ПОД КОНТРОЛЕМ"
			var f := fposmod(t*(5 if item_id=="turret_m2" else 9),1.)
			var end := target+Vector2(0,sin(t*47)*7)
			draw_line(tip.lerp(end,f*.8),tip.lerp(end,minf(1.,f+.28)),Color("ffe5a0"),3. if item_id=="turret_m2" else 1.6,true)
			if f<.48:_icon(preload("res://assets/effects/muzzle_flash_uzi.png"),tip,Vector2.ONE*30.)
	return {"turret_m60":"M60  /  ПУЛЕМЁТНАЯ ОЧЕРЕДЬ","turret_m2":"M2  /  ТЯЖЁЛЫЙ ОГОНЬ","turret_mortar":"M29  /  НАВЕСНОЙ ОГОНЬ","turret_rocket":"M72  /  ПРЯМАЯ НАВОДКА","turret_flamer":"ОГНЕМЁТ  /  БЛИЖНИЙ БОЙ"}[item_id]

func _strike(at:Vector2)->String:
	var t := elapsed-1.6
	var s := minf(1.25,at.y/155.)
	var scan := item_id=="bird_dog"
	for i in 4:
		var p := at+Vector2((i-1.5)*39,sin(i*4)*24)
		if item_id=="napalm_f4":
			var contact:=.1+i*.16
			var age:=t-contact
			var delay:=1.03+.16*(i%3)
			var travel:=minf(age,delay)
			p.y=at.y+clampf(travel*24.,-49.,30.)
			p.x+=maxf(0.,travel)*((i-1.5)*7.-10.)
			p.y-=float(i%2)*smoothstep(0.,.9,travel)*18.
			_victim(p,79.,age-delay,i,"walk_3")
			_burn_frame(i,p,79.,"walk_3",age if age<delay else -1.)
		else:
			var hit:=99.
			match item_id:
				"artillery_105":hit=[.02,.85,.92,1.69][i]
				"b52":hit=.26*(i*2)+.04
				"ac47_spooky":hit=.18+i*.61
			_victim(p,79.,t-hit,i)
		if scan and t>-.4+i*.16:_ring(p+Vector2(0,6),17.,Color("ffdc89"))
	match item_id:
		"agent_orange":
			if _mist:
				_mist.visible=t>=0.
				_mist.size=Vector2(minf(size.x,352.),minf(at.y*1.52,248.))
				_mist.position=at-_mist.size*.5-Vector2(0,at.y*.18)
				(_mist.material as ShaderMaterial).set_shader_parameter("age",t)
		"napalm_f4":
			if _napalm:
				_napalm.visible=t>=0.
				_napalm.size=Vector2(size.x*.71,minf(57.,at.y*.48))
				_napalm.position=at-_napalm.size*.5-Vector2(0,8)
				var mat:=_napalm.material as ShaderMaterial
				mat.set_shader_parameter("sweep",clampf(t*1.6,0.,1.))
				mat.set_shader_parameter("intensity",1.-smoothstep(2.6,3.2,t))
		"ac47_spooky":
			if t>-.25 and t<2.08:
				var victim:=clampi(int((t+.43)/.61),0,3)
				var hit:=at+Vector2((victim-1.5)*39,sin(victim*4)*24-13)
				var source:=at+Vector2(184*(t+.16),-89)*s
				draw_line(source,hit,Color("ffe8a6"),1.7,true)
				_effect(hit,fposmod(t*4,1.),32.)
		"artillery_105","b52":
			var count := 7 if item_id=="b52" else 3
			for i in count:
				var p := at+Vector2((float(i)/(count-1)-.5)*151,sin(i*4)*26)
				var age := t-i*(.26 if count==7 else .83)
				if age<0:continue
				_icon(preload("res://assets/missions/props/prop_crater.png"),p,Vector2(61,41))
				_effect(p,age*1.45,96.)
				_smoke(p,age*.7,Color("493b31"),80.)
	FieldArt.fly(self,item_id,at,t,s)
	if t<0:return "ЗАХОД  /  "+str(StratagemData.get_stratagem(item_id).name).to_upper()
	return {"agent_orange":"АГЕНТ ОРАНЖЕВЫЙ  /  ОБЛАКО","napalm_f4":"F-4  /  НАПАЛМ","b52":"B-52  /  КОВРОВЫЙ УДАР","ac47_spooky":"AC-47  /  ПРИКРЫТИЕ","bird_dog":"BIRD DOG  /  ЦЕЛИ ОБНАРУЖЕНЫ","artillery_105":"105 ММ  /  СЕРИЯ РАЗРЫВОВ"}[item_id]
