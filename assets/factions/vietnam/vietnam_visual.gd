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
  # Teal paired upward marks: a temporary beneficial game state.
  draw_polyline(PackedVector2Array([Vector2(-5,-42),Vector2(-2,-45),Vector2(1,-42)]),Color("#9ac2a8"),1.4,true)
  draw_polyline(PackedVector2Array([Vector2(0,-42),Vector2(3,-45),Vector2(6,-42)]),Color("#9ac2a8"),1.4,true)
 if _actor.role_guard_active():
  # Shield silhouette distinct from support. No second ground circle.
  var at:=Vector2(0,-44.)
  var shield:=PackedVector2Array([at+Vector2(-5,-4),at+Vector2(5,-4),at+Vector2(5,1),at+Vector2(0,5),at+Vector2(-5,1),at+Vector2(-5,-4)])
  draw_polyline(shield,Color("#d0bd8e"),1.6,true)
 if _actor.role_visual_active():
  var color:=Color("#c79561") if _actor.role_id=="vn_gong" else Color("#b7a577")
  # A compact overhead game cue; no second full ground ring.
  var y:=-46.
  draw_line(Vector2(-2,y),Vector2(-2,y+5.),color,1.7,true)
  draw_circle(Vector2(-2,y+8.),.95,color)
