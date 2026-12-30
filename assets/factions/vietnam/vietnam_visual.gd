extends Node2D
const ART=preload("res://assets/factions/vietnam/vietnam_human_art.gd")
const RIG=preload("res://assets/factions/vietnam/vietnam_body_rig.gd")
var _body_rig:Node2D
var _actor:VietnamUnit
var _attack_anim_timer:=0.
var _phase:=0.
var _last_direction:=Vector2.RIGHT
var _last_pose:Array=[]
var _cast:Polygon2D
var _ground_anchor:Node2D
var _lift:=0.
func _ready()->void:
 _actor=get_parent() as VietnamUnit
 _phase=float(_actor.get_instance_id()%13)*.38
 _body_rig=RIG.new();_body_rig.name="BodyParts";add_child(_body_rig);_body_rig.configure(_actor)
 _ground_anchor=Node2D.new();_ground_anchor.name="GroundContactAnchor";add_child(_ground_anchor)
 _cast=GameGroundShadow.actor_cast(self)
 GameGroundShadow.update_actor_cast(_cast,Vector2.ZERO,19.,42.,false)
 refresh_human_pose()
func present_part(key:String,texture:Texture2D,p:Vector2,size:Vector2,angle:float,flip:float)->void:
 if is_instance_valid(_body_rig):_body_rig.present(key,texture,p,size,angle,flip)
func _process(delta:float)->void:
 if not is_instance_valid(_actor):return
 _attack_anim_timer=maxf(0.,_attack_anim_timer-delta)
 if not _actor.is_dead:
  var moving:=_actor.velocity.length()
  if moving>2.:_phase+=delta*(4.4+moving*.065)*(1.2 if _actor.role_id=="vn_gong" else 1.)
  else:_phase=lerpf(_phase,roundf(_phase/PI)*PI,1.-exp(-delta*8.))
  if _actor.facing_direction.length_squared()>.01:_last_direction=_actor.facing_direction.normalized()
  var target_lift:=14.*sin(PI*(1.-_actor.warning_fraction())) if _actor.role_tree_active() else 0.
  _lift=lerpf(_lift,target_lift,1.-exp(-delta*12.));position.y=-_lift
  if is_instance_valid(_ground_anchor):_ground_anchor.position.y=_lift
  if is_instance_valid(_cast):_cast.position.y=_lift
  refresh_human_pose()
 queue_redraw()
func refresh_human_pose()->void:
 if not is_instance_valid(_actor) or not is_instance_valid(_body_rig):return
 var walk:=sin(_phase) if _actor.velocity.length_squared()>4. else 0.
 var active:=_actor.role_visual_active() or _actor.role_guard_active()
 var signature:Array=[_last_direction,walk,_attack_anim_timer,_actor._appearance_variant,_actor.limb_mask,active]
 if signature==_last_pose:return
 _last_pose=signature
 _body_rig.begin_frame(_last_direction)
 ART.render(self,_actor.role_id,_actor._appearance_variant,_last_direction,walk,absf(walk)*1.3,clampf(_attack_anim_timer/.25,0.,1.),0.,active)
 _body_rig.end_frame()
func _draw()->void:
 if not is_instance_valid(_actor) or _actor.is_dead:return
 if _actor.role_buff_active():
  draw_arc(Vector2.ZERO,13.,0.,TAU,24,Color("#9aab79"),1.1,true)
 if _actor.role_guard_active():
  draw_arc(Vector2.ZERO,15.,PI*.15,PI*.85,20,Color("#b2b49a"),1.5,true)
 if _actor.role_visual_active():
  var fraction:float=_actor.warning_fraction()
  var color:=Color("#d3ae65")
  if _actor.role_id=="vn_gong":color=Color("#e2af55")
  # Stylized game warning beneath actor; does not obscure sprite parts.
  draw_arc(Vector2(0,0),17.,0.,TAU,32,Color(color,.30),1.2,true)
  draw_arc(Vector2(0,0),17.,-PI*.5,-PI*.5+TAU*(1.-fraction),32,color,2.,true)
