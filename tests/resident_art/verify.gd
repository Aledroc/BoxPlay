extends Node
const Native=preload("res://assets/characters/enemy_reference_rig.gd")
const Resident=preload("res://assets/characters/resident_study/worker_rig.gd")
class Dummy extends Node2D:
 var is_dead:bool=false
var failures:=0
func chk(ok:bool,s:String)->void:
 if not ok:failures+=1;push_error(s)
func _ready()->void:call_deferred("go")
func go()->void:
 var actor:=Dummy.new();add_child(actor);var carrier:=Node2D.new();actor.add_child(carrier)
 var a:=Native.new();var b:=Resident.new();carrier.add_child(a);carrier.add_child(b)
 var frames:=load("res://assets/characters/zombie_frames.tres") as SpriteFrames
 var den:=maxf(1.,float(frames.get_frame_texture(&"stand_2",0).get_width())/160.)
 for rig in [a,b]:
  chk(rig.configure("zombie",Vector2.ONE*.5/den,Vector2(-88,-108)*den),"approved ZMB-01 anatomy")
  rig.disable_hit_zones()
 for dir in 8:
  var f:=Vector2.from_angle(PI*.25*dir)
  for n in 8:
   a.update_pose(dir,f,Vector2.ZERO,false,false,.035,Color.WHITE);b.update_pose(dir,f,Vector2.ZERO,false,false,.035,Color.WHITE)
  for k in a.ORDER:
   var p:=a.get_part(k);var q:=b.get_part(k)
   chk(p.texture.get_size()==q.texture.get_size() and p.offset==q.offset and p.get_parent().position==q.get_parent().position,"original cell, pivot and native bone placement "+k)
   if Resident.ART.has(k):chk(q.texture is AtlasTexture and (q.texture as AtlasTexture).atlas==Resident.CLOTH,"fresh civilian costume part "+k)
   else:chk(p.texture==q.texture,"original bare hand & forearm")
 b.set_part_visible("arm_right",false);b.set_part_visible("leg_left",false);b.set_part_visible("leg_right",false);b.set_crawling(true)
 for n in 25:b.update_pose(0,Vector2.RIGHT,Vector2(12.,0.),false,false,.04,Color.WHITE)
 chk(not b.get_part("hand_right").is_visible_in_tree() and not b.get_part("foot_left").is_visible_in_tree(),"hidden branches preserved")
 chk(b._crawl_support_mode=="left","existing crawl state")
 print("RESIDENT_ART directions=8 costume_cells=",Resident.ART.size()*8," original anatomical cells=120 source_pose_anchors=120 hidden_branches=3 crawl_support=1 failures=",failures)
 actor.free();get_tree().quit(1 if failures else 0)
