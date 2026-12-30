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
var _tree_phase:="ground"
var _guard_blend:=0.
var _guard_release:=0.
var _was_guarding:=false
var _gong_beat:=0
var _role_pose:=""
var _role_amount:=0.
var _foot_contact:=-1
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
# Visual-only progression from existing authoritative/replica warning
# fraction. Existing maximum lift and every gameplay clock are untouched.
static func tree_phase(fraction:float)->String:
 var t:=clampf(1.-fraction,0.,1.)
 if t<.30:return "up"
 if t<.68:return "hold"
 return "down"
static func tree_lift(fraction:float)->float:
 var t:=clampf(1.-fraction,0.,1.)
 if t<.30:return 14.*smoothstep(0.,.30,t)
 if t<.68:return 14.
 return 14.*(1.-smoothstep(.68,1.,t))
static func gong_beat(fraction:float)->int:
 return clampi(floori((1.-clampf(fraction,0.,1.))*3.),0,2)
static func gong_pulse(fraction:float)->float:
 var p:=clampf(1.-fraction,0.,.9999)*3.
 return sin(fmod(p,1.)*PI)
func _process(delta:float)->void:
 if not is_instance_valid(_actor):return
 _attack_anim_timer=maxf(0.,_attack_anim_timer-delta)
 if not _actor.is_dead:
  var moving:=_actor.velocity.length()
  if moving>2.:_phase+=delta*(4.4+moving*.065)*(1.2 if _actor.role_id=="vn_gong" else 1.)
  else:_phase=lerpf(_phase,roundf(_phase/PI)*PI,1.-exp(-delta*8.))
  if _actor.facing_direction.length_squared()>.01:_last_direction=_actor.facing_direction.normalized()
  var climbing:bool=_actor.role_tree_active()
  var fraction:float=_actor.warning_fraction()
  var target_lift:=tree_lift(fraction) if climbing else 0.
  _lift=lerpf(_lift,target_lift,1.-exp(-delta*16.));position.y=-_lift
  if is_instance_valid(_ground_anchor):_ground_anchor.position.y=_lift
  if is_instance_valid(_cast):_cast.position.y=_lift
  _tree_phase=tree_phase(fraction) if climbing else ("down" if _lift>.35 else "ground")
  _present_foot_contact(moving,climbing)
  var guarding:bool=_actor.role_id=="vn_thunder" and _actor.role_guard_active()
  if _was_guarding and not guarding:_guard_release=.32
  _was_guarding=guarding
  _guard_release=maxf(0.,_guard_release-delta)
  _guard_blend=move_toward(_guard_blend,1. if guarding else 0.,delta*(8. if guarding else 5.))
  _role_pose="";_role_amount=0.
  if climbing or (_actor.role_id=="vn_shadow" and _lift>.35):
   _role_pose="tree"
   # Preserve the old maximum root lift. Far arm reaches the stylized
   # tree silhouette, while near hand/prop retain the original pose.
   _role_amount=clampf(_lift/14.,0.,1.)
  elif _guard_blend>.015:
   _role_pose="guard";_role_amount=_guard_blend
  elif _actor.role_id=="vn_gong" and _actor.role_visual_active():
   _gong_beat=gong_beat(fraction)
   _role_pose="gong";_role_amount=gong_pulse(fraction)
  refresh_human_pose()
 elif is_instance_valid(_cast):_cast.rotation=-rotation
 queue_redraw()
# Use the common recorded terrain footstep bank and bounded non-player
# pool. Purely local presentation; host and guest do not replicate steps.
func _present_foot_contact(moving:float,climbing:bool)->void:
 if moving<=4. or climbing or _lift>.35:
  _foot_contact=-1;return
 var beat:=floori(_phase/PI)
 if _foot_contact<0:
  _foot_contact=beat;return
 if beat==_foot_contact:return
 _foot_contact=beat
 var sm:=get_node_or_null("/root/SoundManager")
 if not is_instance_valid(sm):return
 var mode:="crawl" if _actor.is_crawling() else ("run" if moving>82. else "walk")
 var voice:AudioStreamPlayer=sm.play_footstep(_actor,_actor.global_position,mode,posmod(beat+_actor.get_instance_id(),5))
 if not is_instance_valid(voice):return
 # Light textile/sandal silhouettes are brighter, heavier ones lower.
 # Retain surface sample selection, local listener, SFX and voice budget.
 var pitch:=1.0
 match _actor.role_id:
  "vn_shadow","vn_gong":pitch=1.12
  "vn_thunder":pitch=.87
  "vn_weaver","vn_elder":pitch=.95
 voice.pitch_scale*=pitch

# Finalize the last native body frame synchronously: a new corpse on a
# guest may receive appearance, direction and lost-part flags together,
# before the regular visual process ever runs. No new gameplay state.
func prepare_death_visual()->float:
 if not is_instance_valid(_actor):return .95
 if _actor.facing_direction.length_squared()>.01:_last_direction=_actor.facing_direction.normalized()
 _lift=0.;position.y=0.;_tree_phase="ground";_role_pose="";_role_amount=0.
 if is_instance_valid(_ground_anchor):_ground_anchor.position=Vector2.ZERO
 if is_instance_valid(_cast):_cast.position.y=0.
 _guard_blend=0.;_guard_release=0.;_was_guarding=false
 if not is_instance_valid(_body_rig):return .05 if _actor.role_id=="sov_tank" else .95
 _attack_anim_timer=0.
 _last_pose=[]
 _body_rig.set_crawling(_actor.is_crawling())
 refresh_human_pose()
 _body_rig.disable_hit_zones()
 # The crawler already has a body tilt. Never add a second full tilt.
 return (.95 if _last_direction.x>=0. else -.95)-_body_rig.rotation

func refresh_human_pose()->void:
 if not is_instance_valid(_actor) or not is_instance_valid(_body_rig):return
 var walk:=sin(_phase) if _actor.velocity.length_squared()>4. else 0.
 var active:=not _actor.is_dead and (_actor.role_visual_active() or _actor.role_guard_active())
 var signature:Array=[_last_direction,walk,_attack_anim_timer,_actor._appearance_variant,_actor.limb_mask,active,_role_pose,roundf(_role_amount*64.)/64.]
 if signature==_last_pose:return
 _last_pose=signature
 _body_rig.begin_frame(_last_direction)
 ART.render(self,_actor.role_id,_actor._appearance_variant,_last_direction,walk,absf(walk)*1.3,clampf(_attack_anim_timer/.25,0.,1.),0.,active,_role_pose,_role_amount)
 _body_rig.end_frame()
func _draw()->void:
 if not is_instance_valid(_actor) or _actor.is_dead:return
 if _actor.role_buff_active():
  # Teal paired upward marks: a temporary beneficial game state.
  draw_polyline(PackedVector2Array([Vector2(-5,-56),Vector2(-2,-59),Vector2(1,-56)]),Color("#9ac2a8"),1.4,true)
  draw_polyline(PackedVector2Array([Vector2(0,-56),Vector2(3,-59),Vector2(6,-56)]),Color("#9ac2a8"),1.4,true)
 if _guard_blend>.015 or _guard_release>0.:
  # Raised status marker sits above the approved wide hats rather than
  # underneath the crown. The fade represents the existing end event,
  # not a guessed client-side gameplay countdown.
  var at:=Vector2(0,-56.)
  var tint:=Color("#d0bd8e")
  var shield:=PackedVector2Array([at+Vector2(-5,-4),at+Vector2(5,-4),at+Vector2(5,1),at+Vector2(0,5),at+Vector2(-5,1),at+Vector2(-5,-4)])
  var alpha:=_guard_blend if _was_guarding else maxf(_guard_blend,_guard_release/.32)
  draw_colored_polygon(PackedVector2Array([shield[0],shield[1],shield[2],shield[3],shield[4]]),Color("#34382b",.85*alpha))
  draw_polyline(shield,Color(tint,alpha),1.6,true)
  if not _was_guarding:
   draw_line(at+Vector2(-4,4),at+Vector2(4,-4),Color(tint,alpha),1.4,true)
 if _actor.role_visual_active():
  if _actor.role_id=="vn_gong":
   # Three beat pips follow the existing game warning fraction.
   for i in 3:
    var color:=Color("#d78f5e",.94 if i<=_gong_beat else .30)
    draw_rect(Rect2(Vector2(-7.+float(i)*6.,-56.),Vector2(4.,3.)),color)
  elif _actor.role_tree_active():
   var color:=Color("#b2bc86")
   var up:=_tree_phase=="up"
   if _tree_phase=="hold":
    draw_line(Vector2(-5,-48),Vector2(5,-48),color,1.5,true)
   else:
    var y:=-48.
    draw_polyline(PackedVector2Array([Vector2(-4,y+(2. if up else -2.)),Vector2(0.,y+(-2. if up else 2.)),Vector2(4,y+(2. if up else -2.))]),color,1.5,true)
  else:
   var y:=-54.
   draw_line(Vector2(-2,y),Vector2(-2,y+4.),Color("#b7a577"),1.4,true)
   draw_circle(Vector2(-2,y+7.),.8,Color("#b7a577"))
