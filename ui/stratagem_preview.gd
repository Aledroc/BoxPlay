class_name StratagemPreview
extends Control
## A small, silent, local presentation loop. No mission nodes, input, network,
## gameplay, weapon instances, damage or timers are created by this catalogue.
const LOOP_SECONDS:=4.8
const GROUND:=preload("res://assets/missions/props/ground_jungle_tile.jpg")
const PLANT:=preload("res://assets/missions/props/prop_palm_tree.png")
const BEACON:=preload("res://assets/stratagems/visuals/beacon.svg")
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
var _art:Texture2D
var _head:Texture2D
var _asset_id:=""
static var _explosion_frames_cache: Array[Texture2D] = []
var _redraw_timer: float = 0.0
var _field_light: TextureRect
const FIELD_LIGHT_PATH := "res://ui/field_light_preview.gd"
var _flare:Texture2D=preload("res://assets/effects/flare_glob.svg")
var _frames:Array[Texture2D]=[]

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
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
		_art=null;_head=null;_frames.clear();_asset_id=""
		return
	if _asset_id==item_id:return
	_asset_id=item_id
	if item_id=="flare":
		_art=null;_head=null;_frames.clear()
		return
	_art=StratagemData.load_icon(item_id)
	_head=null;_frames.clear()
	if category=="turret" and item_id!="barricade_sandbags":
		var art_id:String={"turret_m60":"m60","turret_m2":"m14","turret_mortar":"m79","turret_flamer":"flamethrower_m2a1","turret_rocket":"m72_law"}.get(item_id,"m60")
		var path:="res://assets/weapons/held_hd/"+art_id+".png"
		if ResourceLoader.exists(path):_head=load(path) as Texture2D
	elif item_id=="furry_mech":
		_head=load("res://assets/vehicles/mech_hull.svg") as Texture2D
	elif item_id=="jeep_m151":
		var atlas:=AtlasTexture.new()
		atlas.atlas=load("res://assets/missions/jeep.svg") as Texture2D
		var cell:=atlas.atlas.get_size()/Vector2(8,8)
		atlas.region=Rect2(Vector2(0,1)*cell,cell)
		_head=atlas
	elif category=="equipment":
		var path:="res://assets/weapons/held_hd/"+item_id+".png"
		if ResourceLoader.exists(path):_head=load(path) as Texture2D
	if category=="strike" or item_id in ["turret_mortar","turret_rocket"]:
		if _explosion_frames_cache.is_empty():
			for i in range(1,19):
				_explosion_frames_cache.append(load("res://assets/effects/explosion/%02d.png"%i) as Texture2D)
		_frames = _explosion_frames_cache

func _process(delta:float)->void:
	elapsed=fposmod(elapsed+delta,LOOP_SECONDS)
	_redraw_timer += delta
	if _redraw_timer >= 0.033:
		_redraw_timer = 0.0
		if _field_light!=null:_field_light.call("show_moment",elapsed)
		queue_redraw()

func _icon(tex:Texture2D,center:Vector2,extent:Vector2,tint:=Color.WHITE)->void:
	if not tex:return
	var dims:=tex.get_size()
	if dims.x<=0 or dims.y<=0:return
	var fitted:=dims*minf(extent.x/dims.x,extent.y/dims.y)
	draw_texture_rect(tex,Rect2(center-fitted*.5,fitted),false,tint)

func _actor(frames:SpriteFrames,animation:String,point:Vector2,height:float,tint:=Color.WHITE)->void:
	if not frames.has_animation(animation):return
	var n:=frames.get_frame_count(animation)
	if n<=0:return
	var frame:=frames.get_frame_texture(animation,int(elapsed*8)%n)
	draw_set_transform(point+Vector2(0,8),0.,Vector2(1.,.32))
	draw_circle(Vector2.ZERO,height*.23,Color(0,0,0,.30))
	draw_set_transform(Vector2.ZERO)
	_icon(frame,point-Vector2(0,height*.31),Vector2(height,height),tint)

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
	var bounds:=Rect2(Vector2.ZERO,size)
	draw_texture_rect(GROUND,bounds,false,Color(.88,.91,.76))
	draw_rect(bounds,Color(.07,.10,.045,.15))
	var caller:=Vector2(size.x*.18,size.y*.69)
	var target:=Vector2(size.x*.55,size.y*.62)
	var crowd:=Vector2(size.x*.83,size.y*.49)
	_icon(PLANT,Vector2(size.x*.12,size.y*.22),Vector2(76,92),Color(.66,.80,.62))
	_icon(PLANT,Vector2(size.x*.94,size.y*.26),Vector2(70,87),Color(.67,.80,.64))
	var t:=elapsed
	var phase:=clampf((t-1.6)/2.6,0.,1.)
	var marker:=Color(cue.r,cue.g,cue.b,.92)
	if t<1.6:
		_ring(target,25.+sin(t*9.)*3.,marker)
		var thrown:=clampf((t-.35)/.8,0.,1.)
		_icon(BEACON,caller.lerp(target,thrown)-Vector2(0,sin(thrown*PI)*37.),Vector2(17,17))
		if t>.75:_smoke(target,(t-.75)/1.3,marker)
	else:
		match category:
			"strike":
				if item_id in ["flare","bird_dog"]:
					var radius:=54.+sin(phase*TAU)*6.
					_ring(target,radius,Color(cue.r,cue.g,cue.b,.7))
					_icon(_flare,target-Vector2(0,51.-phase*14.),Vector2(30,40),Color(1,1,.65) if item_id=="flare" else cue)
					for i in 3:
						var p:=crowd+Vector2(-i*19.,i*22.)
						draw_arc(p,9,0,TAU,20,cue,1.4,true)
				elif item_id in ["napalm_f4","agent_orange"]:
					var tint:=Color("#d9a64e") if item_id=="napalm_f4" else Color("#9fc449")
					for i in 4:
						var p:=target+Vector2((i-1.5)*22.,sin(i*1.3)*13.)
						_smoke(p,fposmod(phase+i*.17,.8),tint,54.)
						if item_id=="napalm_f4":
							_icon(_flare,p,Vector2(27,40),Color("#f5a653"))
				else:
					# Distinct game-effect timelines, not a ballistic model.
					var count:=4 if item_id=="b52" else (3 if item_id=="artillery_105" else 2)
					for i in count:
						var p:=target+Vector2((i-1.5)*25.,sin(i*1.5)*15.)
						_effect(p,fposmod(phase*1.8-float(i)*.19,1.),62.)
			"turret":
				if item_id=="barricade_sandbags":_icon(WALL,target,Vector2(98,58))
				else:
					_icon(BASE,target+Vector2(0,6),Vector2(58,38))
					_icon(_head if _head else _art,target-Vector2(0,10),Vector2(54,41))
					if item_id in ["turret_mortar","turret_rocket"]:_effect(crowd,fposmod(phase*2.,1.),48.)
					elif item_id=="turret_flamer":_smoke(target.lerp(crowd,.5),fposmod(phase*3.,1.),Color("#efad58"),38.)
					else:
						if fposmod(t*7.,1.)<.44:draw_line(target+Vector2(16,-12),crowd,Color("#f0ca80"),2.,true)
				_ring(target,38.,Color(cue.r,cue.g,cue.b,.55))
			"equipment":
				var arrival:=clampf((t-1.6)/.55,0.,1.)
				var art_center:=target-Vector2(0,(1.-arrival)*70.)
				if item_id in ["jeep_m151","furry_mech"]:
					_icon(_head if _head else _art,art_center+Vector2(phase*30,-8),Vector2(98,86))
				else:
					_icon(CRATE,art_center,Vector2(62,58),Color.WHITE)
					if arrival>.8:_icon(_head if _head else _art,art_center-Vector2(0,31),Vector2(48,40))
				_ring(target,27.,Color(cue.r,cue.g,cue.b,.60))
	var caller_anim:="handgun_stand_2"
	_actor(HERO_FRAMES,caller_anim,caller,96.)
	for i in 3:
		var p:=crowd+Vector2(-i*18.,(i-1)*28.)
		var fade:=1.0 if t<2.1 or item_id in ["flare","bird_dog","barricade_sandbags"] or category=="equipment" else lerpf(1.,.25,phase)
		_actor(INFECTED_FRAMES,"walk_3",p,76.,Color(1,1,1,fade))
	draw_rect(Rect2(0,size.y-28,size.x,28),Color(.035,.048,.024,.91))
	var title:="1  РАДИО / ВЫЗОВ" if t<.9 else ("2  СИГНАЛ / ПРИБЫТИЕ" if t<1.6 else "3  "+("ПОДДЕРЖКА" if category=="equipment" else ("ЗАГРАЖДЕНИЕ / ОГОНЬ" if category=="turret" else "ЭФФЕКТ")))
	var font:=VietnamTheme.FONT_REGULAR
	draw_string(font,Vector2(8,size.y-9),title,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#f0e2c3"))
	draw_rect(Rect2(0,size.y-2,size.x*t/LOOP_SECONDS,2),cue)
