extends "res://assets/stratagems/supply_flight/profile_study/pose_board.gd"
## One hand-keyed visual costume rehearsal. This does not equip anything in
## gameplay, change resistance statistics or create any armor simulation.
const ClothVest=preload("res://assets/stratagems/vest_study/vest_views.gd")
const VEST_END:=3.28
var loose:Sprite2D
var garment:Sprite2D
var leaves:Array[Sprite2D]=[]
var closure:=0.
var vest_view:=1
var fitted_row:=0
var pack_alpha:=1.
var shoulder_contact:=0.
func configure(stage_only:bool=false)->void:
 if rig:return
 actor=DummyActor.new();actor.z_index=8;add_child(actor)
 var carrier:=Node2D.new();actor.add_child(carrier)
 rig=Hero.new();carrier.add_child(rig);rig.configure("gijoe",Vector2.ONE,Vector2.ZERO)
 setup_art()
 if not stage_only:set_process(false)
func setup_art()->void:
 loose=Sprite2D.new();loose.name="LooseTextileVest";loose.centered=false;loose.offset=-Vector2(88.,79.36);loose.z_index=7;loose.scale=Vector2.ONE*.179;add_child(loose)
 garment=Sprite2D.new();garment.name="FittedTextileVest";garment.centered=false;garment.offset=-Vector2(88.,48.);joint("torso").add_child(garment)
 garment.modulate.a=0.;garment.hide()
 for part in 4:
  var leaf:=Sprite2D.new();leaf.name=["RearCloth","FirstShoulder","SecondShoulder","ClosureTab"][part]
  leaf.centered=false;leaf.offset=loose.offset;add_child(leaf);leaf.hide();leaves.append(leaf)
 if not live_mode:pose(0.)
func duration()->float:return VEST_END
func finish_live(direction:int)->void:
 loose.hide()
 for leaf in leaves:leaf.hide()
 chest_fit(direction,8)
 garment.modulate.a=1.;garment.show()
func live_visible(shown:bool)->void:
 if is_instance_valid(garment):garment.visible=shown
func release_live()->void:
 if is_instance_valid(garment):
  garment.hide();garment.queue_free()
 hide();queue_free()
func fitted_art()->Array:
 return [garment] if is_instance_valid(garment) else []
func _process(dt:float)->void:
 age+=dt;pose(age)
 if age>=VEST_END+.15:set_process(false)
func chest_fit(oct:int,row:int)->void:
 var torso:=rig.get_part("torso")
 var h:=absf(torso.get_rect().size.y*torso.scale.y)
 var w:=absf(torso.get_rect().size.x*torso.scale.x)
 var neck:=torso.position.y+torso.get_rect().position.y*torso.scale.y
 var ratio:=clampf(h/70.,.70,1.08)
 garment.scale=Vector2(ratio*clampf(w/(58.*ratio),.81,1.07),ratio)
 garment.position=Vector2(torso.position.x,neck+1.6)
 garment.texture=ClothVest.get_view(oct,row,true)
 garment.z_index=torso.z_index+1
# Original illustrated pose study from observed ordinary garment photographs.
# Each arm is an independently articulated continuous native branch. The
# elbow cue selects which of the two natural limb bends reads in this camera.
func lane(direction:int,side:float,out:float,down:float,front:float=0.)->Vector2:
 var yaw:=PI*.25*direction+(.31 if direction==0 else 0.)
 return Vector2(-sin(yaw)*side*out+cos(yaw)*front,cos(yaw)*side*out*.38+sin(yaw)*front*.38+down)

func linked_arm(l:String,target:Vector2,elbow_cue:Vector2,near:bool,weight:float=1.)->void:
 var root:=joint("torso");var up:="upper_arm_"+l;var fo:="forearm_"+l;var ha:="hand_"+l
 var elbow_bone:=joint(fo);var shoulder_bone:=joint(up)
 var v1:Vector2=rig._bases[fo];var v2:Vector2=rig._bases[ha]
 var origin:Vector2=rig._bases[up]
 var want:=root.to_local(target)-Vector2(rig._hands[ha])*.60-origin
 var axis:=want.normalized()
 if axis.length_squared()<.001:axis=Vector2.DOWN
 var len1:=v1.length();var len2:=v2.length()
 var dist:=clampf(want.length(),absf(len1-len2)+.04,len1+len2-.04)
 var along:=(len1*len1-len2*len2+dist*dist)/(2.*dist)
 var rise:=sqrt(maxf(0.,len1*len1-along*along))
 var cue:=root.to_local(elbow_cue)-origin
 var e1:=axis*along+axis.orthogonal()*rise
 var e2:=axis*along-axis.orthogonal()*rise
 var elbow:=e1 if e1.distance_squared_to(cue)<e2.distance_squared_to(cue) else e2
 var end:=axis*dist
 var a:=wrapf(elbow.angle()-v1.angle(),-PI,PI)
 var b:=wrapf((end-elbow).angle()-v2.angle()-a,-PI,PI)
 var m:=lerp_angle(shoulder_bone.rotation,a,weight);var n:=lerp_angle(elbow_bone.rotation,b,weight)
 direct(up,m,5 if near else 0);direct(fo,n,4 if near else 1);direct(ha,-m-n,5 if near else 1)

func pose(sec:float)->void:
 if not rig:return
 var t:=clampf(sec,0.,VEST_END)
 var oct:=0 if target_direction==0 else 1
 active_direction=oct
 var f:=Vector2.from_angle(PI*.25*oct)
 rig.update_pose(oct,f,Vector2.ZERO,false,false,1./30.,Color.WHITE)
 var root:=joint("torso");var hip:Vector2=rig._bases["pelvis"]
 var bend:=smoothstep(.10,.43,t)*(1.-smoothstep(.62,1.02,t))
 var first_weight:=smoothstep(.80,1.18,t)*(1.-smoothstep(1.27,1.55,t))
 var second_weight:=smoothstep(1.36,1.80,t)*(1.-smoothstep(1.98,2.25,t))
 root.rotation=(.31*bend+.09*first_weight-.07*second_weight)*signf(f.x+.01)
 var waist:=Vector2(.20+f.x*1.25*bend,-8.70+2.9*bend+.32*first_weight+.18*second_weight)
 root.position=rig._skeleton.to_local(to_global(waist))-hip.rotated(root.rotation)
 direct("head",-root.rotation*.64+.12*bend,6);direct("pelvis",0.,1)
 var left_foot:=Vector2(-3.1,4.);var right_foot:=Vector2(3.2,4.1)
 if oct==0 or oct==4:left_foot.x=-3.6;right_foot.x=3.0
 foot("left",left_foot,f,t);foot("right",right_foot,f,t)
 closure=smoothstep(2.40,2.88,t)
 fitted_row=roundi(closure*8.)
 chest_fit(oct,fitted_row)
 var target:=garment.to_global(Vector2(88.,79.36)+garment.offset)
 var target_local:=to_local(target)
 var left_sh:=joint("upper_arm_left").global_position
 var right_sh:=joint("upper_arm_right").global_position
 var take:=smoothstep(.15,.43,t)
 var lift:=smoothstep(.46,.93,t)
 var first_thread:=smoothstep(.48,.98,t)
 var first_set:=smoothstep(.91,1.26,t)
 var second_thread:=smoothstep(1.38,1.94,t)
 var second_set:=smoothstep(1.90,2.18,t)
 var settle_right:=smoothstep(1.22,1.52,t)
 var settle_left:=smoothstep(1.96,2.25,t)
 # The first limb is long and DOWN/OUT; the other hand brings fabric UP
 # along it. Then the first returns and the opposite arm extends OUT
 # through its own opening. These are distinct silhouette keys, not two
 # symmetrically bent wrists at shoulder height.
 var ground:=to_global(Vector2(5.8,1.4) if oct in [0,1] else Vector2(0.,2.8))
 var grasp_l:=ground+Vector2(-2.0,-5.7)
 var grasp_r:=ground+Vector2(2.3,-4.0)
 var right_open:=right_sh+lane(oct,-1.,13.4,9.0,6.4 if oct==0 else 2.4)
 var right_fall:=right_sh+lane(oct,-1.,1.4,13.2,.0)
 var left_support:=right_sh+lane(oct,-1.,.4,5.6,-.7)
 var left_up:=right_sh+lane(oct,-1.,.3,1.15,-.6)
 var left_open:=left_sh+lane(oct,1.,17.8,-1.3,-5.3 if oct==0 else 1.8)
 var left_fall:=left_sh+lane(oct,1.,1.6,13.8,.0)
 var right_work:=right_sh+lane(oct,-1.,2.7,7.8,4.3)
 var tab:=garment.to_global(ClothVest.anchor(oct,0.,32.))
 var support:=grasp_l.lerp(left_support,lift).lerp(left_up,first_set)
 var palm_r:=grasp_r.lerp(right_open,first_thread).lerp(right_fall,settle_right)
 var palm_l:=support.lerp(left_open,second_thread).lerp(left_fall,settle_left)
 var start_close:=smoothstep(2.22,2.40,t)
 palm_r=palm_r.lerp(right_work,start_close).lerp(tab+Vector2(0.,.75*closure),closure)
 var rest_r:=1.-smoothstep(2.90,VEST_END,t)
 var rest_l:=1.-smoothstep(2.13,2.40,t)
 var near_left:=f.x>=-.01
 # The working elbow stays in its own lane. In profile the far branches
 # are foreshortened by projection and the torso correctly hides them.
 var elbow_l:=left_sh+lane(oct,1.,5.0,5.1,1.4)
 var elbow_r:=right_sh+lane(oct,-1.,5.0,5.1,1.4)
 elbow_l=elbow_l.lerp(left_sh+lane(oct,1.,9.1,1.4,-3.0 if oct==0 else 1.4),second_thread*(1.-settle_left))
 elbow_r=elbow_r.lerp(right_sh+lane(oct,-1.,8.1,5.1,4.0 if oct==0 else 2.0),first_thread*(1.-settle_right))
 linked_arm("left",palm_l,elbow_l,near_left,take*rest_l)
 linked_arm("right",palm_r,elbow_r,not near_left,take*rest_r)
 var actual_l:=palm("left");var actual_r:=palm("right")
 # Solid cloth is carried by the support palm against the first opening.
 # The hanging rear panel travels with that opening around the outer
 # shoulder, never as a duplicated/fading sheet across the body.
 vest_view=oct
 loose.texture=ClothVest.get_view(vest_view,0,false)
 loose.scale=Vector2.ONE*.179
 loose.rotation=-.12+.20*sin(PI*lift)-root.rotation*.12
 var collar:=ClothVest.anchor(oct,-10.,5.)+Vector2(0.,-31.36)
 var collar_offset:=(collar*loose.scale).rotated(loose.rotation)
 var supported_center:=to_local(actual_l)-collar_offset
 loose.position=to_local(ground).lerp(supported_center,take)
 loose.z_index=actor.z_index+(-1 if t<.44 else 3)
 var split:=.98
 loose.visible=t<split;loose.modulate.a=1.
 pack_alpha=1. if t<split else 0.
 garment.visible=false;garment.modulate.a=1.
 var first_seat:=smoothstep(.98,1.27,t)
 var back_turn:=smoothstep(1.00,1.17,t)
 var back_seat:=smoothstep(1.17,1.53,t)
 var second_out:=smoothstep(1.27,1.63,t)
 var second_seat:=smoothstep(1.70,2.16,t)
 # First leaf starts exactly with the held cloth, then sits on its own
 # shoulder. At the second opening the remaining leaf follows the actual
 # wrist/arm to the outside, then settles; the rear stays underneath.
 var loose_center:=loose.position
 var right_edge:=target_local+lane(oct,-1.,8.5,-1.5,-1.)
 var left_edge:=target_local+lane(oct,1.,8.1,-.8,-1.)
 var back_position:=loose_center.lerp(right_edge,back_turn).lerp(target_local,back_seat)
 var first_position:=loose_center.lerp(target_local,first_seat)+lane(oct,-1.,3.2,-.8,-.4)*sin(PI*first_seat)
 # A visible open edge wraps around the second shoulder, toward the
 # actual extending arm instead of drifting independently across the chest.
 var second_cue:=left_edge.lerp(to_local(actual_l)+lane(oct,1.,-1.6,3.8,0.),.54)
 var second_position:=loose_center.lerp(second_cue,second_out).lerp(target_local,second_seat)
 var positions:=[back_position,first_position,second_position,target_local]
 var poses:=[back_seat,first_seat,second_seat,1.]
 var torso:=rig.get_part("torso")
 var chest_layer:=actor.z_index+torso.z_index+1
 for part in 4:
  var leaf:=leaves[part]
  leaf.visible=t>=split and (part!=3 or closure>.94)
  if not leaf.visible:continue
  leaf.position=positions[part]
  leaf.rotation=lerp_angle(loose.rotation,garment.global_rotation,poses[part])
  leaf.scale=loose.scale.lerp(garment.global_scale,poses[part])
  leaf.texture=ClothVest.piece(oct,fitted_row if part!=0 else 0,part)
  if part==0:leaf.z_index=actor.z_index+3 if t<1.12 else chest_layer-4
  elif part==1:leaf.z_index=actor.z_index+3 if first_seat<.75 else chest_layer
  elif part==2:leaf.z_index=actor.z_index+4 if second_seat<.85 else chest_layer+1
  else:leaf.z_index=chest_layer+2
 # Visible grasping forearms/palms stay above only the cloth they actually
 # touch. The held outer shoulder never draws over the head.
 if t>.39 and t<1.29:
  rig.get_part("forearm_left").z_index=5;rig.get_part("hand_left").z_index=6
  rig.get_part("forearm_right").z_index=4;rig.get_part("hand_right").z_index=5
 elif t>=1.29 and t<2.22:
  rig.get_part("forearm_left").z_index=5;rig.get_part("hand_left").z_index=6
 elif t>=2.22:
  # Do not demote the working hand while it is still visibly withdrawing
  # over the closed front. Wait for its actual wrist/palm to clear the
  # lower cloth edge before restoring the normal depth.
  var local_palm:=garment.to_local(palm("right"))
  var hem:=maxf(ClothVest.anchor(oct,-17.,47.).y,ClothVest.anchor(oct,17.,47.).y)
  var outside:=local_palm.y>hem+4.0
  if t<3.17 or not outside:
   rig.get_part("forearm_right").z_index=5;rig.get_part("hand_right").z_index=6
 shoulder_contact=clampf((first_set+second_set)*.5,0.,1.)
