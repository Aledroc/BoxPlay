extends Node
## Existing artistic shadow caster lifetime only. No gameplay action.
var checks:=0
var failures:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;push_error(msg)
func _ready()->void:run.call_deferred()
func run()->void:
 GameGroundShadow.force_sync_masks=false
 var root:=Node2D.new();add_child(root)
 var art:=Sprite2D.new();art.texture=load("res://assets/missions/foliage/approved_palm.png")
 art.scale=Vector2.ONE*.42;root.add_child(art)
 var cast:Polygon2D=GameGroundShadow.attach(root,art,"palm").cast
 var lamp:=PointLight2D.new();lamp.texture=GameGroundShadow.BEAM_ART;lamp.energy=1.;add_child(lamp);lamp.global_position=Vector2(-70.,0.)
 var sample:={"origin":lamp.global_position,"light":lamp}
 var dead_ids:Array[int]=[]
 var locals:Array[Polygon2D]=[]
 for i in 3:
  var local:=Polygon2D.new();root.add_child(local);locals.append(local)
  GameGroundShadow._height_poll_frame=-1
  GameGroundShadow._update_height_mask(local,cast,sample)
  var mask:=local.get_node("HeightAlphaProjection") as Sprite2D
  dead_ids.append(mask.get_instance_id())
 ck(GameGroundShadow._height_jobs.size()==2 and GameGroundShadow._height_pending.size()==1,"two running plus one pending actual art projection")
 # Reproduce scene transition: render nodes disappear while CPU jobs
 # still complete. The queue is not allowed to dereference old nodes.
 for local in locals:local.free()
 var cleared:=false
 for i in 100:
  await get_tree().create_timer(.025).timeout
  GameGroundShadow._height_poll_frame=-1
  GameGroundShadow._poll_height_jobs()
  if GameGroundShadow._height_jobs.is_empty() and GameGroundShadow._height_pending.is_empty():
   cleared=true;break
 ck(cleared,"completed and pending destroyed objects released")
 for id in dead_ids:ck(not GameGroundShadow._height_jobs.has(id) and not GameGroundShadow._height_pending.has(id),"destroyed request absent")
 if not cleared:finish();return
 var fresh:=Polygon2D.new();root.add_child(fresh)
 GameGroundShadow._height_poll_frame=-1
 GameGroundShadow._update_height_mask(fresh,cast,sample)
 var new_mask:=fresh.get_node("HeightAlphaProjection") as Sprite2D
 var valid_done:=false
 for i in 100:
  await get_tree().create_timer(.025).timeout
  GameGroundShadow._height_poll_frame=-1
  GameGroundShadow._update_height_mask(fresh,cast,sample)
  if new_mask.has_meta("height_data") and new_mask.texture:
   valid_done=true;break
 ck(valid_done,"new scene caster still receives actual art mask")
 ck(GameGroundShadow._height_jobs.is_empty() and GameGroundShadow._height_pending.is_empty(),"no stale requests after new scene")
 finish()
func finish()->void:
 print("HEIGHT_QUEUE_LIFECYCLE_RESULT checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
