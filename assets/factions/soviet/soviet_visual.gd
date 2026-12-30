extends Node2D
# Hand-authored faceted texture families. Layered procedural pose, not tint-only clones.
const HUMAN_ART=preload("res://assets/factions/soviet/soviet_human_art.gd")
const BODY_RIG=preload("res://assets/factions/soviet/soviet_body_rig.gd")
var _body_rig:Node2D=null
var _attack_anim_timer:=0.
var _phase:=0.
var _pose_clock:=0.
var _last_human_pose:Array=[]
var _last_direction:=Vector2.RIGHT
var _actor:SovietUnit
var _cast:Polygon2D
var _impact_left:=0.
var _impact_dir:=Vector2.UP
var _impact_blocked:=false
var _move_cue_left:=0.
var _last_health:float=-1.
static var _textures:Dictionary={}
const OUTLINE:=Color("#211f19")
const BOOT:=Color("#34352c")
const LIGHT:=Color("#b19d75")
const DOG_ART=[preload("res://assets/factions/soviet/shepherd/shepherd_0.png"),preload("res://assets/factions/soviet/shepherd/shepherd_1.png")]
const VEHICLE_ART=preload("res://assets/factions/soviet/soviet_vehicle_art.gd")
const DOG_CELL:=Vector2(228.,174.)
const DOG_FRAME_SIZE:=Vector2(60.8,46.4)
func _ready()->void:
 _actor=get_parent() as SovietUnit
 if _actor.role_id=="sov_dog":texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 _phase=float(_actor.get_instance_id()%13)*.38
 if _actor.role_id not in ["sov_tank","sov_air","sov_dog"]:
  _body_rig=BODY_RIG.new();_body_rig.name="BodyParts";add_child(_body_rig);_body_rig.configure(_actor)
  refresh_human_pose()
 if _actor.role_id not in ["sov_tank","sov_air"]:
  _cast=GameGroundShadow.actor_cast(self)
  GameGroundShadow.update_actor_cast(_cast,Vector2.ZERO,19. if _actor.role_id!="sov_dog" else 26.,42. if _actor.role_id!="sov_dog" else 24.,_actor.role_id=="sov_dog")
func _texture(id:String,variant:int,view:String)->Texture2D:
 var k:="%s_%d_%s"%[id,variant,view]
 if not _textures.has(k):
  var path:="res://assets/factions/soviet/"+k+".svg"
  if not ResourceLoader.exists(path):path="res://assets/factions/soviet/"+id+"_0_"+view+".svg"
  if ResourceLoader.exists(path):_textures[k]=load(path)
  else:_textures[k]=null
 return _textures[k]
func present_tank_impact(direction:Vector2,blocked:bool)->void:
 _impact_left=.19 if blocked else .27
 _impact_dir=direction.normalized() if direction.length_squared()>.001 else Vector2.UP
 _impact_blocked=blocked
 queue_redraw()
func _process(delta:float)->void:
 if not is_instance_valid(_actor):return
 if not _actor.is_dead:_attack_anim_timer=maxf(0.,_attack_anim_timer-delta)
 _impact_left=maxf(0.,_impact_left-delta)
 _move_cue_left=maxf(0.,_move_cue_left-delta)
 if _actor.role_id=="sov_tank" and _actor.get_meta("network_visual_puppet",false) and _last_health>=0. and _actor.health<_last_health:
  present_tank_impact(-_last_direction,false);_actor._cue("Soviet.Tank.Hit2.ogg",.52)
 _last_health=_actor.health
 if not _actor.is_dead:
  var moving:float=_actor.velocity.length()
  if moving>2.:
   _phase+=delta*(7.5 if _actor.role_id=="sov_dog" else 4.5+moving*.055)
   if _move_cue_left<=0.:
    if _actor.role_id=="sov_tank":_actor._cue("Soviet.Tank.Move.ogg",.42);_move_cue_left=2.2
    elif _actor.role_id=="sov_dog":_actor._cue("Soviet.Dog.Paw.ogg",.25);_move_cue_left=.30
  else:_phase=lerpf(_phase,roundf(_phase/PI)*PI,1.-exp(-delta*8.))
  if _actor.facing_direction.length_squared()>.01:_last_direction=_actor.facing_direction.normalized()
 if not _actor.is_dead:_pose_clock+=delta
 if is_instance_valid(_body_rig) and not _actor.is_dead:refresh_human_pose()
 elif _actor.is_dead and is_instance_valid(_cast):_cast.rotation=-rotation
 queue_redraw()
func present_part(key:String,texture:Texture2D,p:Vector2,size:Vector2,angle:float,flip:float)->void:
 if is_instance_valid(_body_rig):_body_rig.present(key,texture,p,size,angle,flip)
# Finalize the last native body frame synchronously: a new corpse on a
# guest may receive appearance, direction and lost-part flags together,
# before the regular visual process ever runs. No new gameplay state.
func prepare_death_visual()->float:
 if not is_instance_valid(_actor):return .95
 if _actor.facing_direction.length_squared()>.01:_last_direction=_actor.facing_direction.normalized()
 if not is_instance_valid(_body_rig):return .05 if _actor.role_id=="sov_tank" else .95
 _attack_anim_timer=0.
 _last_human_pose=[]
 _body_rig.set_crawling(_actor.is_crawling())
 refresh_human_pose()
 _body_rig.disable_hit_zones()
 # The crawler already has a body tilt. Never add a second full tilt.
 return (.95 if _last_direction.x>=0. else -.95)-_body_rig.rotation

func refresh_human_pose()->void:
 if not is_instance_valid(_body_rig):return
 var walk:=sin(_phase) if _actor.velocity.length_squared()>4. else 0.
 var active:=_actor.role_visual_active() and not _actor.is_dead
 if active and _actor.role_id=="sov_scout":walk*=1.13
 var signature:Array=[_last_direction,walk,_attack_anim_timer,_actor.reload_left,active,_actor._appearance_variant,_actor.limb_mask]
 if signature==_last_human_pose:return
 _last_human_pose=signature
 _body_rig.begin_frame(_last_direction)
 HUMAN_ART.render(self,_actor.role_id,_actor._appearance_variant,_last_direction,walk,absf(walk)*1.3,clampf(_attack_anim_timer/.22,0.,1.),_actor.reload_left,active)
 _body_rig.end_frame()
func _body_part(points:PackedVector2Array,fill:Color)->void:
 draw_colored_polygon(points,fill)
 var edge:=points.duplicate();edge.append(points[0])
 draw_polyline(edge,OUTLINE,1.35,true)
func _leg(base:Vector2,swing:float,palette:Color,scale_factor:float=1.)->void:
 var knee:=base+Vector2(swing*.42,7.*scale_factor)
 var foot:=base+Vector2(swing,14.*scale_factor)
 var w:=2.8*scale_factor
 _body_part(PackedVector2Array([base+Vector2(-w,0),base+Vector2(w,0),knee+Vector2(w,0),foot+Vector2(w*.65,0),foot+Vector2(-w*.8,0),knee+Vector2(-w,0)]),palette)
 _body_part(PackedVector2Array([foot+Vector2(-w,-2),foot+Vector2(w,-2),foot+Vector2(w+1.5,2),foot+Vector2(-w-1,2)]),BOOT)
func _paw(base:Vector2,swing:float,palette:Color,far:bool=false)->void:
 var knee:=base+Vector2(swing*.42,6.)
 var paw:=base+Vector2(swing,8.5)
 var w:=2.1 if far else 2.8
 _body_part(PackedVector2Array([base+Vector2(-w,0),base+Vector2(w,0),knee+Vector2(w*.7,0),paw+Vector2(w*.6,-1),paw+Vector2(-w*.8,-1),knee+Vector2(-w*.6,0)]),palette)
 _body_part(PackedVector2Array([paw+Vector2(-w,-1),paw+Vector2(w,-1),paw+Vector2(w+1,1.8),paw+Vector2(-w-1,1.8)]),palette.darkened(.22))
func _shadow(width:float,depth:float)->void:
 # Slanted body silhouette, never a solid black circle.
 draw_colored_polygon(PackedVector2Array([Vector2(-width*.55,-depth*.4),Vector2(width*.4,-depth*.55),Vector2(width*.95,depth*.7),Vector2(-width*.2,depth*.85)]),Color(.12,.13,.09,.19))
func _draw()->void:
 if not is_instance_valid(_actor):return
 var id:String=_actor.role_id
 var variant:int=_actor._appearance_variant
 var direction:=_last_direction
 var view:="side" if absf(direction.x)>.52 else ("front" if direction.y>=0. else "back")
 if id in ["sov_tank","sov_dog"] and absf(direction.x)>.38 and absf(direction.y)>.38:
  view="diag_front" if direction.y>0. else "diag_back"
 var mirror:=view in ["side","diag_front","diag_back"] and direction.x<0.
 var flip:=Vector2(-1,1) if mirror else Vector2.ONE
 var walk:=sin(_phase) if _actor.velocity.length_squared()>4. else 0.
 var role_active:=_actor.role_visual_active() and not _actor.is_dead
 var role_buff:=_actor.role_visual_buff() and not _actor.is_dead
 if role_active and id=="sov_scout":walk*=1.13
 var bob:=absf(walk)*1.3
 var attack:=clampf(_attack_anim_timer/.22,0.,1.)
 var tell:float=0. if _actor.is_dead else _actor.tell_left/maxf(.05,_actor.tell_duration)
 if id=="sov_air":
  _shadow(62.,20.)
  VEHICLE_ART.draw_air(self,direction,_pose_clock,_actor.velocity.length_squared()>4.)
  if tell>0.:
   draw_circle(Vector2.ZERO,_actor.attack_range,Color(.7,.47,.23,.09))
   draw_arc(Vector2.ZERO,_actor.attack_range,0.,TAU,48,Color("#d1a96b"),2.,true)
   draw_arc(Vector2.ZERO,_actor.attack_range-6.,-PI*.5,-PI*.5+TAU*(1.-tell),48,Color("#f4d293"),3.,true)
  return
 if id=="sov_tank":
  _shadow(92.,33.)
  VEHICLE_ART.draw_tank(self,direction,_phase,_actor.velocity.length_squared()>4.)
  if absf(walk)>.3:
   for i in 3:
    draw_circle(Vector2(-22.0+i*20.,11.+absf(walk)*2.),1.8,Color(.70,.61,.41,.23))
  if _impact_left>0.:
   var k:=clampf(_impact_left/(.19 if _impact_blocked else .27),0.,1.)
   var point:=_impact_dir*24.+Vector2(0,-18.)
   var shade:=Color(1.,.88,.55,k) if _impact_blocked else Color(1.,.55,.28,k)
   for i in 5:
    var a:=_impact_dir.rotated((float(i)-2.)*.43)
    draw_line(point+a*2.,point+a*(4.+12.*(1.-k)),shade,1.3,true)
 elif id=="sov_dog":
  if not is_instance_valid(_cast):_shadow(32.,12.)
  # True authored directional atlas: no squeezed side view or duplicated
  # paw overlays. Opposite diagonal leg pairs use independent trot poses.
  var row:int={"side":0,"diag_front":1,"front":2,"diag_back":3,"back":4}.get(view,0)
  var col:=0
  if attack>.10:col=9 if attack>.55 else 10
  elif _actor.velocity.length_squared()>4.:col=1+posmod(floori(_phase*8./TAU),8)
  draw_set_transform(Vector2.ZERO,0.,flip)
  draw_texture_rect_region(DOG_ART[posmod(variant,2)],Rect2(Vector2(-DOG_FRAME_SIZE.x*.5,-38.4),DOG_FRAME_SIZE),Rect2(Vector2(col,row)*DOG_CELL,DOG_CELL))
  draw_set_transform(Vector2.ZERO)
 else:
  if not is_instance_valid(_cast):_shadow(19.,8.)
  _draw_role_cue(id,direction,role_active,role_buff)
 if tell>0.:
  # Clearly visible fictional anticipation cue above the unit, not a trajectory.
  var height:float=54. if id!="sov_tank" else -VEHICLE_ART.tank_top_y(direction)+24.
  if id=="sov_dog":height=34.
  var p:=Vector2(0,-height)
  if id=="sov_radio":
   draw_arc(p,4.,-.8,PI+.8,12,Color("#e9c27f"),1.4,true)
   draw_arc(p,7.,-.8,PI+.8,12,Color("#e9c27f"),1.4,true)
   draw_circle(p,1.6,Color("#bd8246"))
  else:
   draw_arc(p,7.,-PI*.5,-PI*.5+TAU*(1.-tell),18,Color("#f2c77f"),1.7,true)
   draw_circle(p,1.4,Color("#bd8246"))
 if attack>.12 and id!="sov_dog":
  var origin:=VEHICLE_ART.tank_visual_anchor(direction,_phase,_actor.velocity.length_squared()>4.) if id=="sov_tank" else direction*12.+Vector2(0,-19.)
  draw_colored_polygon(PackedVector2Array([origin,origin+direction*8.+direction.orthogonal()*3.,origin+direction*13.,origin+direction*8.-direction.orthogonal()*3.]),Color(1.,.79,.43,attack*.82))
 if id=="sov_tank" and _actor.health<_actor.max_health:
  var ratio:float=clampf(_actor.health/maxf(1.,_actor.max_health),0.,1.)
  var bar_y:float=VEHICLE_ART.tank_top_y(direction)-9.
  draw_rect(Rect2(-22,bar_y,44,4),OUTLINE)
  draw_rect(Rect2(-21,bar_y+1.,42*ratio,2),Color("#c1b67c"))

# Small inked game feedback, attached to the actor. No giant target rings.
func _draw_role_cue(id:String,direction:Vector2,active:bool,buffed:bool)->void:
 var gold:=Color("#d0b77e")
 var ink:=Color("#2b291f")
 if active:
  if id=="sov_guard":
   var p:=Vector2(0,-53)
   var outline:=PackedVector2Array([p+Vector2(-6,-4),p+Vector2(6,-4),p+Vector2(5,2),p+Vector2(0,6),p+Vector2(-5,2),p+Vector2(-6,-4)])
   draw_colored_polygon(outline.slice(0,5),Color("#a79365"))
   draw_polyline(outline,ink,1.4,true)
   draw_line(p+Vector2(-3,0),p+Vector2(3,0),Color("#e7d2a0"),1.2,true)
  elif id=="sov_scout":
   var p:Vector2=-direction*9.+Vector2(0,-1.)
   for i in 2:
    var start:=p+direction.orthogonal()*(float(i)*5.-2.5)
    draw_line(start,start-direction*(6.+float(i)*2.),ink,2.4,true)
    draw_line(start,start-direction*(6.+float(i)*2.),gold,1.05,true)
  elif id=="sov_officer":
   var p:=Vector2(0,-52)
   for i in [0,1]:
    var radius:=4.+float(i)*4.
    draw_arc(p,radius,PI+.15,TAU-.15,12,ink,2.6,true)
    draw_arc(p,radius,PI+.15,TAU-.15,12,gold,1.25,true)
   draw_circle(p,1.7,gold)
 if buffed:
  # Stacking is impossible in the host game; this tiny badge is just feedback.
  var p:=Vector2(10,-43)
  var line:=PackedVector2Array([p+Vector2(-3,3),p,p+Vector2(3,3)])
  draw_polyline(line,ink,2.8,true);draw_polyline(line,gold,1.3,true)
