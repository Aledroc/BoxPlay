extends Node2D
## Single-camera, hand-keyed costume storyboard. No game state, movement
## input, resources or receipt logic. The approved hero and pack art stay.
const Hero=preload("res://assets/stratagems/supply_flight/fitted_hero.gd")
const HeroBase=preload("res://assets/characters/hero_reference_rig.gd")
const Wear=preload("res://assets/stratagems/supply_flight/back_carry.gd")
const HandViews=preload("res://assets/stratagems/supply_flight/hand_views.gd")
const Cloth=preload("res://assets/stratagems/supply_flight/cloth_views.gd")
const Gait=preload("res://assets/characters/gait_motion.gd")
# [second, painted octant, waist x/y, chest tilt, two ankle positions,
#  loose pack center x/y, cloth rotation].
# These are original pose-board silhouettes authored from the observed
# sequence: wide planted bend; both loops; weight on thigh; first shoulder;
# torso moves under the pack; remaining arm; adjustment. The approved
# profile is projected to all eight octants.
const KEYS:Array=[
 [0.,2,Vector2(-.25,-8.75),0.,Vector2(-3.3,4),Vector2(2.8,4),Vector2(12.,2.),0.],
 [.16,0,Vector2(-.45,-8.50),.06,Vector2(-4.4,4),Vector2(4.0,4),Vector2(12.,2.),0.],
 [.43,0,Vector2(-1.2,-4.70),.57,Vector2(-5.3,4),Vector2(5.2,4),Vector2(12.,2.),-.09],
 [.53,0,Vector2(-1.2,-4.70),.57,Vector2(-5.3,4),Vector2(5.2,4),Vector2(12.,2.),-.09],
 [.78,0,Vector2(-.9,-5.25),.34,Vector2(-5.3,4),Vector2(5.2,4),Vector2(8.7,-5.4),-.10],
 [.96,0,Vector2(-.6,-5.15),.28,Vector2(-5.3,4),Vector2(5.2,4),Vector2(8.8,-5.8),.05],
 # Transfer to the planted right boot before the first quarter turn.
 [1.07,0,Vector2(1.05,-6.50),.21,Vector2(-5.3,4),Vector2(5.2,4),Vector2(9.9,-7.5),.17],
 [1.17,1,Vector2(2.15,-7.08),.15,Vector2(-4.4,1.55),Vector2(5.2,4),Vector2(10.6,-9.6),.20],
 [1.28,2,Vector2(1.20,-7.65),.04,Vector2(-2.90,4),Vector2(5.2,4),Vector2(12.0,-11.5),.24],
 # The left boot now becomes the planted support while the right steps
 # under the turning body; it does not merely flip its sprite in place.
 [1.37,2,Vector2(-.30,-7.52),-.09,Vector2(-2.90,4),Vector2(5.2,4),Vector2(11.9,-12.5),.20],
 [1.48,3,Vector2(-1.35,-7.72),-.22,Vector2(-2.90,4),Vector2(3.8,1.65),Vector2(9.9,-13.7),.12],
 [1.62,4,Vector2(-.50,-8.02),-.25,Vector2(-2.90,4),Vector2(2.35,4.37),Vector2(7.5,-13.9),.03],
 [1.85,4,Vector2(-.18,-8.25),-.14,Vector2(-2.8,4),Vector2(2.2,4.37),Vector2(6.6,-14.5),0.],
 [2.05,4,Vector2(-.25,-8.6),-.04,Vector2(-2.4,4),Vector2(1.9,4.37),Vector2(6.4,-14.5),0.],
 [2.40,4,Vector2(-.25,-8.75),0.,Vector2(-2.4,4),Vector2(1.9,4.37),Vector2(6.4,-14.5),0.]
]
const FIRST_OPEN:=.91
const SECOND_OPEN:=1.68
const SEATED:=1.84
const FINISH:=2.40
class DummyActor extends Node2D:
 var is_dead:bool=false
@export_range(0,7) var target_direction:int=4
@export var expanded_hand_views:bool=false
var hand_view:=Vector2i(12,2)
var actor:DummyActor
var rig:HeroBase
var live_mode:=false
var pack_id:="prc25"
var bag:Sprite2D
var wear:Wear
var strands:Array[Line2D]=[]
var age:=0.
# Chief and Deadpool have much wider actual shoulder joints. Their
# separate fitting gesture keeps the far hand at its own shoulder.
var legacy_fitting:=false
var _loose_bottom_px:=0.
var legacy_contact_error:=0.
var legacy_foot_error:=0.
var active_direction:=2
var support_gap:=0.
var first_fitted:=0.
var second_fitted:=0.
var grab_error:=0.
func joint(k:String)->Bone2D:return rig.get_part(k).get_parent() as Bone2D
func configure(stage_only:bool=false)->void:
 if rig:return
 actor=DummyActor.new();actor.z_index=8;add_child(actor)
 var carrier:=Node2D.new();actor.add_child(carrier)
 rig=Hero.new();carrier.add_child(rig);rig.configure("gijoe",Vector2.ONE,Vector2.ZERO)
 setup_art()
 if not stage_only:set_process(false)
func bind_live(body:HeroBase)->void:
 rig=body
 actor=DummyActor.new();add_child(actor)
 setup_art()
 set_process(false)
func setup_art()->void:
 bag=Sprite2D.new();bag.texture=Cloth.loose_view(target_direction,pack_id);bag.z_index=7;bag.scale=Vector2.ONE*.179;add_child(bag)
 if legacy_fitting:
  var im:=bag.texture.get_image()
  if im and not im.is_empty():_loose_bottom_px=float(im.get_used_rect().end.y)-bag.texture.get_size().y*.5
 wear=Wear.new();wear.attach(rig);wear.equip(pack_id,posmod(target_direction-2,8));wear.modulate.a=0.
 for i in 4:
  var line:=Line2D.new();line.name="ClothLoop"+str(i)
  line.width=1.02 if i%2==0 else .50;line.default_color=Color("#282b21") if i%2==0 else Color("#bcaa77")
  line.joint_mode=Line2D.LINE_JOINT_ROUND;line.antialiased=true;add_child(line);strands.append(line)
 if not live_mode:pose(0.)
func _ready()->void:
 if not live_mode:configure(true)
 else:set_process(false)
func duration()->float:return FINISH
func finish_live(direction:int)->void:
 bag.hide()
 for line in strands:line.hide()
 wear.face(direction);wear.modulate.a=1.;wear.show()
func live_visible(shown:bool)->void:
 if is_instance_valid(wear):wear.visible=shown
func release_live()->void:
 if is_instance_valid(wear):
  wear.hide();wear.queue_free()
 hide();queue_free()
func fitted_art()->Array:
 return [wear,wear.straps] if is_instance_valid(wear) else []
func _process(dt:float)->void:
 age+=dt;pose(age)
 if age>=FINISH+.10:set_process(false)

func raw_record(sec:float)->Array:
 var t:=clampf(sec,0.,FINISH)
 for i in range(1,KEYS.size()):
  var b:Array=KEYS[i];var a:Array=KEYS[i-1]
  if t<=float(b[0]):
   var q:=smoothstep(float(a[0]),float(b[0]),t)
   return [t,a[1] if q<.55 else b[1],Vector2(a[2]).lerp(b[2],q),lerpf(a[3],b[3],q),Vector2(a[4]).lerp(b[4],q),Vector2(a[5]).lerp(b[5],q),Vector2(a[6]).lerp(b[6],q),lerpf(a[7],b[7],q)]
 return KEYS[-1].duplicate()

# Hand-keyed profile remains exact. Other eight-view costumes reuse the
# pose table with its time and weight transfer; projection is in the
# illustrated ground plane only, never by rotating the whole screen sprite.
func record(sec:float)->Array:
 var k:=raw_record(sec)
 if target_direction==4:return k
 var t:=float(k[0]);var yaw:=PI*.25*float(target_direction-4)
 var c:=cos(yaw);var sn:=sin(yaw)
 var oct:=posmod(int(k[1])+target_direction-4,8)
 var waist:Vector2=k[2];var dx:=waist.x+.25
 var tilt:=float(k[3])
 k[1]=oct;k[2]=Vector2(-.25+dx*c,waist.y+dx*sn*.44+absf(sn*tilt)*1.6)
 k[3]=tilt*c
 var narrow:=oct in [0,4]
 var base_l:=-2.4 if narrow else -3.30
 var base_r:=1.9 if narrow else 2.80
 # Each foot keeps its original transverse lane. Project the keyed
 # longitudinal step independently; the pivot's first and second supports
 # remain distinct rather than collapsing in the two head-on views.
 var swap:=c<-.01
 var lf:Vector2=k[5] if swap else k[4];var rf:Vector2=k[4] if swap else k[5]
 var sx:=1.9 if swap else -2.4;var rx:=-2.4 if swap else 1.9
 var ld:=lf.x-sx;var rd:=rf.x-rx
 k[4]=Vector2(base_l+ld*c,lf.y+ld*sn*.44)
 k[5]=Vector2(base_r+rd*c,rf.y+rd*sn*.44)
 var center:Vector2=k[6]
 # During the turn the real parcel is outside the shoulder. An additional
 # lateral ground-plane arc makes that plane visible from front/rear too.
 var arc:=sin(PI*smoothstep(.43,1.58,t))*8.6
 var outer_side:float=signf(c) if absf(c)>.15 else -signf(sn)
 var lateral:=arc*absf(sn)*(-outer_side*signf(sn))
 k[6]=Vector2(center.x*c-lateral*sn,center.y+(center.x*sn+lateral*c)*.44)
 k[7]=float(k[7])*c
 return k

# Both shoulder loops originate on ONE inner contact plane of this exact
# sewn bag. Source geometry in softpack.py has center z=23.5 and body-
# facing surface z≈11.4. The two loops are side-by-side on that same
# face, never attached to the decorative outer flap or opposite sides.
static func strap_anchor(direction:int,which:int,upper:bool)->Vector2:
 var i:=12-direction if direction in [5,7] else direction
 var a:=PI*.25*float(i)
 var x:=-11.6 if which==0 else 11.3
 var z:=11.4;var y:=7.0 if upper else 36.0
 return Vector2(-x*sin(a)-(z-23.5)*cos(a),(y-23.0)*.96+(x*cos(a)-(z-23.5)*sin(a))*.36)*1.32

func direct(key:String,angle:float,depth:int)->void:
 var b:=joint(key);b.position=Vector2(rig._bases[key]);b.rotation=angle
 rig.get_part(key).z_index=depth

func foot(limb:String,goal:Vector2,face:Vector2,t:float)->void:
 var root:=joint("torso");var up:="thigh_"+limb;var shin:="shin_"+limb;var end:="foot_"+limb
 var a:Vector2=rig._bases[shin];var b:Vector2=rig._bases[end]
 var p:=root.to_local(to_global(goal))-Vector2(rig._bases[up])
 # Bend toward the pack until the actor turns. The foot targets are keyed
 # and planted on the same baseline rather than crossed by a shared gait.
 var bend:=-1. if face.x>.85 else 1. if face.x<-.85 else 1. if limb=="left" else -1.
 if t>1.03 and t<1.37:
  bend=1. if limb=="left" else -1.
 elif t>=1.37 and t<1.62:
  bend=1. if limb=="left" else -1.
 var raw:=Gait.solve(p,a.length(),b.length(),bend)
 var oa:=a.angle()-PI*.5;var ob:=b.angle()-PI*.5
 var u:=wrapf(raw.x-oa,-PI,PI);var v:=wrapf(raw.y+oa-ob,-PI,PI)
 var z:=-2 if limb==("left" if face.x>=-.01 else "right") else -5
 direct(up,u,z+2);direct(shin,v,z+1);direct(end,-root.rotation-u-v,z)

func palm(l:String)->Vector2:
 return joint("hand_"+l).to_global(Vector2(rig._hands["hand_"+l])*.60)
func arm(l:String,target:Vector2,bend:float,near:bool,weight:float=1.)->void:
 var root:=joint("torso");var up:="upper_arm_"+l;var fo:="forearm_"+l;var ha:="hand_"+l
 var u:=joint(up);var v:=joint(fo);var hand:=joint(ha)
 var a:Vector2=rig._bases[fo];var b:Vector2=rig._bases[ha]
 var requested:=root.to_local(target)-Vector2(rig._hands[ha])*.60
 var need:=requested-Vector2(rig._bases[up]);var len_a:=a.length();var len_b:=b.length()
 var raw:=Gait.solve(need,len_a,len_b,bend)
 var oa:=a.angle()-PI*.5;var ob:=b.angle()-PI*.5
 var q1:=wrapf(raw.x-oa,-PI,PI);var q2:=wrapf(raw.y+oa-ob,-PI,PI)
 var m:=lerp_angle(u.rotation,q1,weight);var n:=lerp_angle(v.rotation,q2,weight)
 direct(up,m,5 if near else 0);direct(fo,n,4 if near else 1);direct(ha,-m-n,5 if near else 1)

func loop(index:int,pts:PackedVector2Array,z:int,visible_alpha:float)->void:
 for k in 2:
  var l:Line2D=strands[index*2+k]
  l.points=pts;l.z_index=z+k;l.modulate.a=visible_alpha;l.visible=visible_alpha>.001
func cloth_path(index:int,eye:Vector2,end:Vector2,belly:Vector2,alpha:float,z:int)->void:
 # Loose soft U with a visible return edge instead of a straight stick.
 var outward:float=-1. if index==0 else 1.
 var a:=eye.lerp(end,.35)+Vector2(outward*1.0,.6)
 var b:=end+Vector2(outward*.80,.60)
 var c:=b.lerp(belly,.48)+Vector2(outward*.75,1.25)
 var pts:=PackedVector2Array()
 for n in 9:
  var q:=float(n)/8.;pts.append(to_local(eye.bezier_interpolate(a,end+Vector2(outward*.2,-.3),end,q)))
 for n in range(1,9):
  var q:=float(n)/8.;pts.append(to_local(end.bezier_interpolate(b,c,belly,q)))
 loop(index,pts,z,alpha)

func pose(sec:float)->void:
 if not rig:return
 if legacy_fitting:
  _legacy_pose(clampf(sec,0.,FINISH));return
 var t:=clampf(sec,0.,FINISH)
 var k:=record(t);var oct:=int(k[1]);active_direction=oct
 var f:=Vector2.from_angle(PI*.25*oct)
 rig.update_pose(oct,f,Vector2.ZERO,false,false,1./30.,Color.WHITE)
 if t>=FINISH and target_direction!=4:
  wear.face(target_direction);wear.show();wear.modulate.a=1.;bag.hide();bag.modulate.a=0.
  for line:Line2D in strands:line.hide()
  return
 var root:=joint("torso");root.rotation=float(k[3])
 # Waist is the explicit keyframe anchor. The head and torso lean as a
 # whole, not by stretching the shoulder lines.
 var hip:Vector2=rig._bases["pelvis"]
 root.position=rig._skeleton.to_local(to_global(Vector2(k[2])))-hip.rotated(root.rotation)
 var look_down:=smoothstep(.15,.43,t)*(1.-smoothstep(.53,1.03,t))
 direct("head",-root.rotation*.76+.22*look_down,6);direct("pelvis",0.,1)
 foot("left",k[4],f,t);foot("right",k[5],f,t)
 wear.face(oct)
 var pack:=to_global(Vector2(k[6]))
 var yaw:=PI*.25*float(target_direction-4)
 var first_is_right:=cos(yaw)>=-.01
 if absf(cos(yaw))<.15:first_is_right=sin(yaw)<0.
 var near_knee:=joint("shin_right" if first_is_right else "shin_left").global_position
 var rest:=smoothstep(.55,.78,t)*(1.-smoothstep(.98,1.13,t))
 var thigh_support:=near_knee+Vector2(3.6*cos(yaw),-5.6+3.6*sin(yaw)*.44)
 pack=pack.lerp(thigh_support,rest*(.99 if target_direction==4 else 1.))
 support_gap=pack.distance_to(thigh_support) if rest>.97 else 0.
 # The drawing stays far outside the silhouette during the side swing. Only
 # after the pivot does it approach its exact fitted center.
 var seat_start:=1.50 if target_direction==4 else 1.62
 var seat:=smoothstep(seat_start,SEATED,t)
 if t>seat_start:pack=pack.lerp(wear.wear_center_world(),seat)
 bag.global_position=pack;bag.rotation=float(k[7])*(1.-seat)+wear.global_rotation*seat
 if expanded_hand_views:
  var direction:=12-target_direction if target_direction in [5,7] else target_direction
  # The same facing plane opens toward the observer at the thigh, rolls
  # away outside the shoulder, then returns to the accepted fitted pose.
  var arc:=smoothstep(.38,.82,t)*(1.-smoothstep(1.40,SEATED,t))
  var sail:=smoothstep(.65,1.12,t)*(1.-smoothstep(1.42,SEATED,t))
  var tilt:=-12.*smoothstep(.36,.77,t)*(1.-smoothstep(.92,1.23,t))+12.*smoothstep(1.06,1.40,t)*(1.-smoothstep(1.50,SEATED,t))
  var side:=-1. if target_direction in [0,1,7] else 1.
  hand_view=HandViews.choose(float(direction)*45.+side*(15.*arc+30.*sail),tilt)
  bag.texture=HandViews.frame(hand_view)

 bag.scale=Vector2.ONE*lerpf(.179,wear.global_scale.x,seat)
 var reveal:=smoothstep(SEATED-.025,SEATED+.11,t)
 bag.modulate.a=1.-reveal;bag.visible=reveal<.999
 wear.modulate.a=reveal;wear.visible=reveal>.001
 # The near/far depth switch is outside the profile silhouette.
 bag.z_index=actor.z_index+(-1 if t<.49 else 3 if t<1.46 else wear.z_index)
 if t>=FINISH:bag.hide();wear.show()
 first_fitted=smoothstep(FIRST_OPEN,1.26,t)
 second_fitted=smoothstep(SECOND_OPEN,2.04,t)
 var shoulder_l:=joint("upper_arm_left").global_position
 var shoulder_r:=joint("upper_arm_right").global_position
 var enter:=smoothstep(.17,.43,t)
 var first_reach:=enter*(1.-smoothstep(1.45,1.83,t))
 var second_reach:=enter*(1.-smoothstep(2.05,FINISH,t))
 var reach_l:=second_reach if first_is_right else first_reach
 var reach_r:=first_reach if first_is_right else second_reach
 # Atlas-center coordinates use the very same projection as the artwork.
 var eye_l:=bag.to_global(HandViews.anchor(hand_view,0,true) if expanded_hand_views else strap_anchor(target_direction,0,true))
 var eye_r:=bag.to_global(HandViews.anchor(hand_view,1,true) if expanded_hand_views else strap_anchor(target_direction,1,true))
 var belly_l:=bag.to_global(HandViews.anchor(hand_view,0,false) if expanded_hand_views else strap_anchor(target_direction,0,false))
 var belly_r:=bag.to_global(HandViews.anchor(hand_view,1,false) if expanded_hand_views else strap_anchor(target_direction,1,false))
 # Both hands grasp the two loops on the *inner* side, not at either edge.
 var toward_body:=(joint("torso").global_position-pack).normalized()
 var pull_l:=Vector2(toward_body.x*1.35,-1.7)
 var pull_r:=Vector2(toward_body.x*1.12,-1.32)
 var grip_l:=eye_l+pull_l;var grip_r:=eye_r+pull_r
 var first_grip:=grip_r if first_is_right else grip_l
 var second_grip:=grip_l if first_is_right else grip_r
 var first_shoulder:=shoulder_r if first_is_right else shoulder_l
 var second_shoulder:=shoulder_l if first_is_right else shoulder_r
 var hand_side:float=1. if first_is_right else -1.
 var first_tip:=first_shoulder+Vector2(hand_side*1.75,1.15)
 var lower:=pack+Vector2(toward_body.x*1.15,3.9).rotated(bag.rotation)
 var first_wrist:=first_grip.lerp(first_tip,first_fitted)
 var second_wrist:=second_grip.lerp(lower,smoothstep(.88,1.07,t))
 second_wrist=second_wrist.lerp((eye_l if first_is_right else eye_r)+pull_l,smoothstep(1.46,1.69,t))
 second_wrist=second_wrist.lerp(second_shoulder+Vector2(-hand_side*.65,1.6),second_fitted)
 if t>1.98:second_wrist=second_shoulder+Vector2(-hand_side*.65,3.0+1.6*sin(PI*smoothstep(1.98,2.26,t)))
 var wrist_r:=first_wrist if first_is_right else second_wrist
 var wrist_l:=second_wrist if first_is_right else first_wrist
 var near:="left" if f.x>=-.01 else "right"
 arm("left",wrist_l,-1.,"left"==near or oct==2,reach_l)
 arm("right",wrist_r,1.,"right"==near or oct==2,reach_r)
 var exposed:=t>.43 and t<1.46
 # If the hands are actually in front of the loose object, place those
 # grips above the cloth but never move the far elbow in front of the head.
 if exposed:
  for limb in ["left","right"]:
   var tip:=palm(limb)
   if absf(tip.x-joint("torso").global_position.x)>3.1:rig.get_part("hand_"+limb).z_index=5
 var end_l:=eye_l+Vector2(toward_body.x*1.4,4.)
 var end_r:=eye_r+Vector2(toward_body.x*1.4,4.2)
 var first_loop:=end_r if first_is_right else end_l
 var second_loop:=end_l if first_is_right else end_r
 var first_palm:=palm("right") if first_is_right else palm("left")
 var second_palm:=palm("left") if first_is_right else palm("right")
 first_loop=first_loop.lerp(first_palm,enter).lerp(first_shoulder+Vector2(hand_side*.4,-.1),first_fitted)
 second_loop=second_loop.lerp(second_palm,enter*(1.-smoothstep(.90,1.11,t)))
 second_loop=second_loop.lerp(second_palm,smoothstep(1.46,1.68,t)).lerp(second_shoulder+Vector2(-hand_side*.2,.4),second_fitted)
 end_r=first_loop if first_is_right else second_loop
 end_l=second_loop if first_is_right else first_loop
 var first_alpha:=1.-smoothstep(SEATED-.035,SEATED+.12,t)
 var second_alpha:=1.-smoothstep(2.01,2.16,t)
 var ar:=first_alpha if first_is_right else second_alpha
 var al:=second_alpha if first_is_right else first_alpha
 # At the back of the actor the body-facing fabric belongs behind the
 # exterior bag surface. The two straps emerge from the same inner plane
 # and can be seen as loops only from the appropriate edge.
 var line_layer:=bag.z_index+1
 # The outside flap does not have wearable straps pasted over it. In
 # rear views both real loops are on the far face; only edge tips that
 # protrude beyond the bag are visible. Inner light stays under the sack.
 if target_direction in [5,6,7]:line_layer=bag.z_index-2
 if expanded_hand_views:line_layer=bag.z_index-2 if sin(deg_to_rad(hand_view.x*15.))<-.04 else bag.z_index+1
 # Visible grasping palms can cover a strap but cannot cover the helmet.
 if line_layer>bag.z_index and t>.43 and t<1.46:
  for limb in ["left","right"]:
   var tip:=palm(limb)
   if absf(tip.x-joint("torso").global_position.x)>3.1:rig.get_part("hand_"+limb).z_index=6
 cloth_path(0,eye_l,end_l,belly_l,al,line_layer)
 cloth_path(1,eye_r,end_r,belly_r,ar,line_layer)
 if t>=FINISH:
  for line:Line2D in strands:line.hide()
 if t>.43 and t<.53:
  grab_error=maxf(palm("left").distance_to(end_l),palm("right").distance_to(end_r))


# An authored one-hand lift and independent strap fastening for the two
# legacy silhouettes. Use their actual neutral hip, ankle and shoulder
# sockets, not the narrow shared character's screen coordinates.
func _legacy_pose(t:float)->void:
 var oct:=target_direction
 active_direction=oct
 var f:=Vector2.from_angle(PI*.25*oct)
 rig.update_pose(oct,f,Vector2.ZERO,false,false,1./30.,Color.WHITE)
 var root:=joint("torso")
 var hip:Vector2=rig._bases["pelvis"]
 var hip_world:Vector2=rig._skeleton.to_global(Vector2(rig._bases["torso"])+hip)
 var foot_world:Dictionary={}
 for limb in ["left","right"]:
  var base:Vector2=rig._bases["torso"]+rig._bases["thigh_"+limb]+rig._bases["shin_"+limb]+rig._bases["foot_"+limb]
  foot_world[limb]=rig._skeleton.to_global(base)
 var yaw:=PI*.25*float(oct-4)
 var side:=1. if cos(yaw)>.15 or (absf(cos(yaw))<=.15 and sin(yaw)<0.) else -1.
 var first:="right" if side>0. else "left"
 var second:="left" if first=="right" else "right"
 var first_i:=1 if first=="right" else 0
 var second_i:=1-first_i
 var unit:=rig._skeleton.global_scale.x/.25
 var bend:=smoothstep(.13,.49,t)*(1.-smoothstep(.74,1.30,t))
 var upper_lean:=.43*side*bend
 # Keep both boots planted in their original, asymmetric lanes; lower
 # the actual pelvis rather than sliding the torso or scaling limbs.
 var waist:=hip_world+Vector2(side*1.6,4.7)*unit*bend
 root.rotation=upper_lean
 root.position=rig._skeleton.to_local(waist)-hip.rotated(root.rotation)
 direct("head",-root.rotation*.82+.13*side*bend,6)
 direct("pelvis",-.20*root.rotation,1)
 for limb in ["left","right"]:
  foot(limb,to_local(Vector2(foot_world[limb])),f,t)
 legacy_foot_error=maxf(joint("foot_left").global_position.distance_to(foot_world.left),joint("foot_right").global_position.distance_to(foot_world.right))
 wear.face(oct)
 var bag_scale:=wear.global_scale.x
 bag.global_scale=Vector2.ONE*bag_scale
 var floor_y:float=maxf(float(foot_world.left.y),float(foot_world.right.y))+2.0*unit
 var neutral_shoulder:Vector2=rig._skeleton.to_global(Vector2(rig._bases["torso"])+rig._bases["upper_arm_"+first])
 var ground:=Vector2(neutral_shoulder.x+side*2.7*unit,floor_y-_loose_bottom_px*bag_scale)
 var thigh:=Vector2(waist.x+side*9.5*unit,waist.y+1.6*unit)
 var above:=neutral_shoulder+Vector2(side*3.8,6.1)*unit
 var path:=ground.lerp(thigh,smoothstep(.48,.86,t)).lerp(above,smoothstep(.86,1.35,t))
 var seat:=smoothstep(1.43,SEATED,t)
 path=path.lerp(wear.wear_center_world(),seat)
 bag.global_position=path;bag.rotation=-side*.13*sin(PI*smoothstep(.42,1.38,t))*(1.-seat)+wear.global_rotation*seat
 var reveal:=smoothstep(SEATED-.025,SEATED+.11,t)
 bag.modulate.a=1.-reveal;bag.visible=reveal<.999
 wear.modulate.a=reveal;wear.visible=reveal>.001
 bag.z_index=1 if t<.46 else 3 if t<1.53 else wear.z_index
 first_fitted=smoothstep(1.32,1.67,t)
 second_fitted=smoothstep(1.65,2.13,t)
 var shoulder_a:=joint("upper_arm_"+first).global_position
 var shoulder_b:=joint("upper_arm_"+second).global_position
 var pull:=Vector2(-side*.65,-1.05)*unit
 var grip:=bag.to_global(strap_anchor(oct,first_i,true))+pull
 var hand_a:=grip.lerp(shoulder_a+Vector2(side*.55,1.6)*unit,first_fitted)
 var hand_b:=shoulder_b+Vector2(-side*.70,2.6)*unit
 # Hand A lifts; the wider far arm never crosses the chest on pickup.
 var reach_a:=smoothstep(.16,.45,t)*(1.-smoothstep(1.87,FINISH,t))
 var reach_b:=smoothstep(1.45,1.84,t)*(1.-smoothstep(2.17,FINISH,t))
 arm(first,hand_a,-side,true,reach_a)
 arm(second,hand_b,side,false,reach_b)
 var palm_a:=palm(first)
 # Once grasped, pull the loose fabric along with the actual solved
 # palm. The pack cannot float away from it even if the old arm's
 # proportions differ. Release this constraint only as it seats.
 var grip_weight:=smoothstep(.40,.48,t)*(1.-smoothstep(1.35,1.54,t))
 var shift:Vector2=palm_a-(bag.to_global(strap_anchor(oct,first_i,true))+pull)
 bag.global_position+=shift*grip_weight
 legacy_contact_error=palm_a.distance_to(bag.to_global(strap_anchor(oct,first_i,true))+pull)
 if t>.42 and t<1.54:
  rig.get_part("hand_"+first).z_index=5
  rig.get_part("forearm_"+first).z_index=4
 # Two loops originate from their same authored body-facing cloth plane.
 # Near palm grips the first; the far loop arrives at its own shoulder.
 var eye_a:=bag.to_global(strap_anchor(oct,first_i,true))
 var belly_a:=bag.to_global(strap_anchor(oct,first_i,false))
 var eye_b:=bag.to_global(strap_anchor(oct,second_i,true))
 var belly_b:=bag.to_global(strap_anchor(oct,second_i,false))
 var a_end:=eye_a+Vector2(-side*.5,4.)*unit
 a_end=a_end.lerp(palm_a,smoothstep(.21,.46,t)).lerp(shoulder_a,first_fitted)
 var b_end:=eye_b+Vector2(side*.55,4.)*unit
 b_end=b_end.lerp(palm(second),smoothstep(1.45,1.82,t)).lerp(shoulder_b,second_fitted)
 # During the transfer the inner attachment passes behind the torso.
 # Hide the long cloth arcs there; the proper separate shoulder ribbon
 # layer of the fitted prop takes over. Never draw both across the chest.
 var layer:=bag.z_index+1 if oct not in [5,6,7] else bag.z_index-2
 if t>1.43:layer=mini(layer,rig.get_part("torso").z_index-2)
 cloth_path(first_i,eye_a,a_end,belly_a,1.-smoothstep(SEATED-.035,SEATED+.12,t),layer)
 cloth_path(second_i,eye_b,b_end,belly_b,1.-smoothstep(2.04,2.22,t),layer)
 if t>=FINISH:
  finish_live(oct)
