extends Node2D
# Hand-authored faceted texture families. Layered procedural pose, not tint-only clones.
var _body_rig:Node2D=null # CreatureBase uses a body fallback for this experimental art.
var _attack_anim_timer:=0.
var _phase:=0.
var _pose_clock:=0.
var _last_direction:=Vector2.RIGHT
var _actor:SovietUnit
var _cast:Polygon2D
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
func _process(delta:float)->void:
 if not is_instance_valid(_actor):return
 _attack_anim_timer=maxf(0.,_attack_anim_timer-delta)
 if not _actor.is_dead:
  var moving:float=_actor.velocity.length()
  if moving>2.:_phase+=delta*(7.5 if _actor.role_id=="sov_dog" else 4.5+moving*.055)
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
func _shadow(width:float,depth:float)->void:
 # Slanted body silhouette, never a solid black circle.
 draw_colored_polygon(PackedVector2Array([Vector2(-width*.55,-depth*.4),Vector2(width*.4,-depth*.55),Vector2(width*.95,depth*.7),Vector2(-width*.2,depth*.85)]),Color(.12,.13,.09,.19))
func _draw()->void:
 if not is_instance_valid(_actor):return
 var id:String=_actor.role_id
 var variant:int=_actor._appearance_variant
 var direction:=_last_direction
 var view:="side" if absf(direction.x)>.52 else ("front" if direction.y>=0. else "back")
 var mirror:=view=="side" and direction.x<0.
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
   draw_texture_rect(air,Rect2(-44,-44,88,88),false)
   draw_set_transform(Vector2.ZERO)
  if tell>0.:
   draw_circle(Vector2.ZERO,_actor.attack_range,Color(.7,.47,.23,.09))
   draw_arc(Vector2.ZERO,_actor.attack_range,0.,TAU,48,Color("#d1a96b"),2.,true)
   draw_arc(Vector2.ZERO,_actor.attack_range-6.,-PI*.5,-PI*.5+TAU*(1.-tell),48,Color("#f4d293"),3.,true)
  return
 var tex:=_texture(id,variant,view)
 if id=="sov_tank":
  _shadow(67.,25.)
  draw_set_transform(Vector2(0,-1.-absf(walk)*.7),0.,flip)
  if tex:draw_texture_rect(tex,Rect2(-43,-40,86,55),false)
  for i in 4:
   var y:=4.+posmod(i*5+int(_phase*4.),20)
   draw_line(Vector2(-36,y*.32),Vector2(-29,y*.32),Color("#aa9d73"),1.2)
   draw_line(Vector2(27,y*.32),Vector2(35,y*.32),Color("#aa9d73"),1.2)
  draw_set_transform(Vector2.ZERO)
 elif id=="sov_dog":
  if not is_instance_valid(_cast):_shadow(32.,12.)
  draw_set_transform(Vector2.ZERO,0.,flip)
  var stride:=walk*3.1
  _leg(Vector2(-13,-12.-bob),stride,Color("#665a43"),.72)
  _leg(Vector2(8,-12.-bob),-stride,Color("#665a43"),.72)
  if tex:draw_texture_rect(tex,Rect2(-24,-30-bob,48,34),false)
  _leg(Vector2(-8,-11.-bob),-stride,Color("#99815f"),.72)
  _leg(Vector2(15,-11.-bob),stride,Color("#99815f"),.72)
  draw_set_transform(Vector2.ZERO)
 else:
  if not is_instance_valid(_cast):_shadow(22.,9.)
  draw_set_transform(Vector2.ZERO,0.,flip)
  var leg_color:=Color("#706c53") if variant==0 else Color("#8b7959")
  _leg(Vector2(-5.4,-12.-bob),walk*4.1,leg_color)
  _leg(Vector2(6.0,-12.-bob),-walk*4.1,leg_color.darkened(.13))
  var recoil:=Vector2(-attack*2.7,-bob)
  if _actor.reload_left>0.:recoil.y+=2.5*sin(_actor.reload_left*4.)
  if tex:draw_texture_rect(tex,Rect2(Vector2(-16,-42)+recoil,Vector2(32,34)),false)
  draw_set_transform(Vector2.ZERO)
 if tell>0.:
  # Clearly visible fictional anticipation cue above the unit, not a trajectory.
  var height:=54. if id!="sov_tank" else 48.
  if id=="sov_dog":height=34.
  var p:=Vector2(0,-height)
  draw_arc(p,7.,-PI*.5,-PI*.5+TAU*(1.-tell),18,Color("#f2c77f"),2.,true)
  draw_circle(p,1.8,Color("#bd8246"))
 if attack>.12 and id!="sov_dog":
  var origin:=direction*(39. if id=="sov_tank" else 19.)+Vector2(0,-11.)
  draw_colored_polygon(PackedVector2Array([origin,origin+direction*8.+direction.orthogonal()*3.,origin+direction*13.,origin+direction*8.-direction.orthogonal()*3.]),Color(1.,.79,.43,attack*.82))
 if id=="sov_tank" and _actor.health<_actor.max_health:
  var ratio:float=clampf(_actor.health/maxf(1.,_actor.max_health),0.,1.)
  draw_rect(Rect2(-22,-47,44,4),OUTLINE)
  draw_rect(Rect2(-21,-46,42*ratio,2),Color("#c1b67c"))
