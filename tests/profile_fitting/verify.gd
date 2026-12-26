extends Node
## One-camera authored visual key samples only. No receiving/inventory/gameplay.
const Board=preload("res://assets/stratagems/supply_flight/profile_study/pose_board.gd")
var failures:=0
func chk(ok:bool,s:String)->void:
 if not ok:failures+=1;push_error(s)
func _ready()->void:call_deferred("go")
func go()->void:
 var actor:=Board.new();add_child(actor);actor.set_process(false)
 var prev:=Vector2.ZERO;var max_delta:=0.;var max_ground:=0.;var max_air:=0.;var thigh_gap:=0.
 var first_step:=0;var second_step:=0
 var grips:=0;var first_only:=0;var second_only:=0;var final:=0;var angles:Dictionary={}
 for n in 83:
  var t:=float(n)/30.;actor.pose(t);angles[actor.active_direction]=1
  if n>0:max_delta=maxf(max_delta,actor.bag.global_position.distance_to(prev))
  prev=actor.bag.global_position
  var left:Vector2=actor.joint("foot_left").global_position;var right:Vector2=actor.joint("foot_right").global_position
  max_ground=maxf(max_ground,minf(absf(left.y-4.),absf(right.y-4.37) if t>1.62 else absf(right.y-4.)))
  max_air=maxf(max_air,maxf(4.-left.y,4.-right.y))
  if t>1.11 and t<1.24 and left.y<2.8 and absf(right.y-4.)<.08:first_step+=1
  if t>1.42 and t<1.55 and right.y<2.8 and absf(left.y-4.)<.08:second_step+=1
  thigh_gap=maxf(thigh_gap,actor.support_gap)
  if t>.43 and t<.53:
   chk(actor.active_direction==0 and actor.grab_error<.03 and actor.strands[0].visible and actor.strands[2].visible,"initial facing and both held loops")
   grips+=1
  if t>1.28 and t<1.65:
   chk(actor.first_fitted>.99 and actor.second_fitted<.01 and actor.bag.visible,"first loop supports while second is loose")
   first_only+=1
  if t>1.78 and t<2.04:
   chk(actor.first_fitted>.99 and actor.second_fitted>.01,"separate second shoulder phase")
   second_only+=1
  chk(absf(actor.bag.modulate.a+actor.wear.modulate.a-1.)<.003,"single visual item at seating")
  if t>Board.FINISH:
   chk(not actor.bag.visible and actor.wear.visible and actor.wear.modulate.a>.999 and actor.active_direction==4,"one fitted item and final profile")
   final+=1
 chk(grips>=2 and first_only>6 and second_only>5 and final>6 and angles.size()==5,"authored silhouette sequence")
 chk(max_delta<3.0 and max_ground<.8 and max_air<3.3 and thigh_gap<.06 and first_step>=2 and second_step>=2,"visible continuous pack, held knee and planted ankles")
 print("PROFILE_ART samples=83 grip_frames=",grips," first_shoulder_only=",first_only," second_phase=",second_only," final_frames=",final," max_pack_step=",snappedf(max_delta,.001)," ankle_baseline_max=",snappedf(max_ground,.001)," thigh_support_error=",snappedf(thigh_gap,.001)," first_step=",first_step," second_step=",second_step," failures=",failures)
 actor.free();get_tree().quit(1 if failures else 0)
