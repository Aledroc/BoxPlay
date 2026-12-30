extends Node2D
# Hand-authored faceted texture families. Layered procedural pose, not tint-only clones.
var _body_rig:Node2D=null # CreatureBase uses a body fallback for this experimental art.
var _attack_anim_timer:=0.
var _phase:=0.
var _pose_clock:=0.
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
func _ready()->void:
 _actor=get_parent() as SovietUnit
 _phase=float(_actor.get_instance_id()%13)*.38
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
 _attack_anim_timer=maxf(0.,_attack_anim_timer-delta)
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
 _pose_clock+=delta
 queue_redraw()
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
 var bob:=absf(walk)*1.3
 var attack:=clampf(_attack_anim_timer/.22,0.,1.)
 var tell:float=_actor.tell_left/maxf(.05,_actor.tell_duration)
 if id=="sov_air":
  var air:=_texture(id,0,"side")
  if air:
   _shadow(46.,18.)
   draw_set_transform(Vector2(0,-95),direction.angle()+PI*.5)
   draw_texture_rect(air,Rect2(-42,-39,84,78),false)
   draw_set_transform(Vector2.ZERO)
  if tell>0.:
   draw_circle(Vector2.ZERO,_actor.attack_range,Color(.7,.47,.23,.09))
   draw_arc(Vector2.ZERO,_actor.attack_range,0.,TAU,48,Color("#d1a96b"),2.,true)
   draw_arc(Vector2.ZERO,_actor.attack_range-6.,-PI*.5,-PI*.5+TAU*(1.-tell),48,Color("#f4d293"),3.,true)
  return
 var tex:Texture2D=_texture(id,variant,view) if id in ["sov_tank","sov_dog"] else null
 if id=="sov_tank":
  _shadow(67.,25.)
  var diagonal:=view.begins_with("diag")
  draw_set_transform(Vector2(0,-1.-absf(walk)*.7)-direction*attack*1.8,(.065 if view=="diag_front" else -.065)*flip.x if diagonal else 0.,Vector2(flip.x*(.87 if diagonal else 1.),1.))
  if tex:draw_texture_rect(tex,Rect2(-47,-43,94,58),false)
  # Existing texture tread facets remain aligned; subtle dust under tracks.
  if absf(walk)>.3:
   for i in 3:
    draw_circle(Vector2(-22.0+i*20.,11.+absf(walk)*2.),1.8,Color(.70,.61,.41,.23))
  draw_set_transform(Vector2.ZERO)
  if _actor.health<_actor.max_health*.7:
   draw_line(Vector2(-17,-18),Vector2(-10,-24),Color("#322c22"),2.,true)
   draw_line(Vector2(-16,-17),Vector2(-9,-23),Color("#ae9870"),.8,true)
  if _actor.health<_actor.max_health*.35:
   draw_colored_polygon(PackedVector2Array([Vector2(12,-18),Vector2(20,-20),Vector2(18,-12),Vector2(10,-11)]),Color("#302c25"))
  if _impact_left>0.:
   var k:=clampf(_impact_left/.19,0.,1.)
   var point:=_impact_dir*24.+Vector2(0,-18.)
   var shade:=Color(1.,.88,.55,k) if _impact_blocked else Color(1.,.55,.28,k)
   for i in 5:
    var a:=_impact_dir.rotated((float(i)-2.)*.43)
    draw_line(point+a*2.,point+a*(4.+12.*(1.-k)),shade,1.3,true)
 elif id=="sov_dog":
  if not is_instance_valid(_cast):_shadow(32.,12.)
  var diagonal:=view.begins_with("diag")
  draw_set_transform(Vector2.ZERO,0.,Vector2(flip.x*(.82 if diagonal else 1.),1.))
  var stride:=walk*3.4
  var side_view:=view in ["side","diag_front","diag_back"]
  var rear_a:=Vector2(-15.,-13.-bob) if side_view else Vector2(-11.,-15.-bob)
  var rear_b:=Vector2(8.,-13.-bob) if side_view else Vector2(11.,-15.-bob)
  _paw(rear_a,stride,Color("#67543a"),true)
  _paw(rear_b,-stride,Color("#67543a"),true)
  if tex:draw_texture_rect(tex,Rect2(-23,-28-bob,46,27),false)
  _paw(Vector2(-10.,-10.-bob),-stride,Color("#a58a61"))
  _paw(Vector2(13. if side_view else 9.,-10.-bob),stride,Color("#a58a61"))
  draw_set_transform(Vector2.ZERO)
 else:
  if not is_instance_valid(_cast):_shadow(19.,8.)
  preload("res://assets/factions/soviet/soviet_human_art.gd").render(self,id,variant,direction,walk,bob,attack,_actor.reload_left)
 if tell>0.:
  # Clearly visible fictional anticipation cue above the unit, not a trajectory.
  var height:=54. if id!="sov_tank" else 48.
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
  var origin:=direction*(34. if id=="sov_tank" else 12.)+Vector2(0,-22. if id=="sov_tank" else -19.)
  draw_colored_polygon(PackedVector2Array([origin,origin+direction*8.+direction.orthogonal()*3.,origin+direction*13.,origin+direction*8.-direction.orthogonal()*3.]),Color(1.,.79,.43,attack*.82))
 if id=="sov_tank" and _actor.health<_actor.max_health:
  var ratio:float=clampf(_actor.health/maxf(1.,_actor.max_health),0.,1.)
  draw_rect(Rect2(-22,-47,44,4),OUTLINE)
  draw_rect(Rect2(-21,-46,42*ratio,2),Color("#c1b67c"))
