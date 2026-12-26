extends Node
const Board=preload("res://assets/stratagems/supply_flight/profile_study/pose_board.gd")
var failures:=0
func chk(ok:bool,s:String)->void:
 if not ok:failures+=1;push_error(s)
func _ready()->void:call_deferred("go")
func go()->void:
 var max_step:=0.;var support_error:=0.;var first_seen:=0;var second_seen:=0
 for dir in 8:
  var stage:=Board.new();stage.target_direction=dir;add_child(stage);stage.set_process(false)
  # The two straps run along the same inner plane: both lower anchors
  # project directly below their own upper anchor; both top coordinates
  # have the projected spacing of one transverse plane.
  var a:=Board.strap_anchor(dir,0,true);var b:=Board.strap_anchor(dir,1,true)
  var c:=Board.strap_anchor(dir,0,false);var d:=Board.strap_anchor(dir,1,false)
  chk(absf((c-a).x)<.001 and absf((d-b).x)<.001 and absf((c-a).y-(d-b).y)<.001,"two loops on one authored inner plane")
  if dir in [0,4]:chk(absf(a.x-b.x)<.001,"profile loops share one edge, never opposing sides")
  var prev:=Vector2.ZERO;var angles:Dictionary={};var first:=0;var second:=0
  for i in 83:
   var sec:=float(i)/30.;stage.pose(sec);angles[stage.active_direction]=1
   if i>0 and sec<Board.FINISH:max_step=maxf(max_step,stage.bag.global_position.distance_to(prev))
   prev=stage.bag.global_position;support_error=maxf(support_error,stage.support_gap)
   chk(absf(stage.bag.modulate.a+stage.wear.modulate.a-1.)<.003,"one seated visual, no duplicate")
   if sec>1.28 and sec<1.65:
    chk(stage.first_fitted>.99 and stage.second_fitted<.01 and stage.bag.visible,"first shoulder only")
    first+=1
   if sec>1.78 and sec<2.04:
    chk(stage.first_fitted>.99 and stage.second_fitted>.01,"separate second shoulder")
    second+=1
   if sec>Board.FINISH:
    chk(stage.active_direction==dir and not stage.bag.visible and stage.wear.visible and stage.wear.modulate.a>.999,"final native octant and one back object")
  chk(angles.size()==5 and first>6 and second>5,"same approved key timing in every facing")
  first_seen+=first;second_seen+=second
  stage.free()
 chk(max_step<4.2 and support_error<.08,"continuous path and visible thigh support")
 print("PROFILE_ART_ALL directions=8 samples=664 same_inner_plane=8 first_only=",first_seen," second=",second_seen," max_pack_step=",snappedf(max_step,.001)," support_error=",snappedf(support_error,.001)," failures=",failures)
 get_tree().quit(1 if failures else 0)
