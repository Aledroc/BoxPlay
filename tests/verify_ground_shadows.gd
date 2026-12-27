extends Node2D
## Ground projection regression for the current alpha foundation. The
## former contact blobs and native per-prop occluders were intentionally
## removed; a passing test must not require them to come back.
var failures:=0
func check(ok:bool,msg:String)->void:
 print("GROUND_SHADOW ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func cast_in(root:Node,tag:String)->Polygon2D:
 for n in get_tree().get_nodes_in_group(GameGroundShadow.GROUP):
  if not n is Polygon2D or not root.is_ancestor_of(n) or not n.has_meta("source_art"):continue
  var art:Sprite2D=n.get_meta("source_art")
  if tag in str(art.name).to_lower() or tag in art.texture.resource_path.to_lower():return n
 return null
func valid_foundation(cast:Polygon2D)->bool:
 if not is_instance_valid(cast) or not cast.has_meta("source_art"):return false
 var mesh:=cast.get_node_or_null("AlphaProjection") as MeshInstance2D
 if not is_instance_valid(mesh) or not mesh.mesh or not mesh.texture:return false
 var pairs:Array=mesh.get_meta("foundation_support_pairs",[])
 if pairs.size()<3:return false
 for pair in pairs:
  if not Vector2(pair[0]).is_equal_approx(Vector2(pair[1])):return false
 var root:=cast.get_parent()
 return cast.position.is_equal_approx(cast.get_meta("shadow_ground_anchor")) and not root.has_node("GroundLightOccluder") and cast.color.a<.001
func sun_test(cast:Polygon2D,room:Node)->bool:
 if not cast:return false
 room.set_day_night(150.,true);GameGroundShadow.refresh_cast(cast)
 var noon:Vector2=-cast.transform.y;var alpha:=cast.modulate.a
 var start:=valid_foundation(cast)
 room.set_day_night(30.,true);GameGroundShadow.refresh_cast(cast)
 var morning:Vector2=-cast.transform.y
 var middle:=valid_foundation(cast)
 room.set_day_night(450.,true);GameGroundShadow.refresh_cast(cast)
 var dark:Vector2=-cast.transform.y
 return start and middle and valid_foundation(cast) and absf(morning.normalized().dot(noon.normalized()))<.95 and dark.normalized().dot(noon.normalized())<-.8 and cast.modulate.a<alpha*.5
func run()->void:
 var m:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 m.mission_seed=777;add_child(m);m.set_process(false);m.set_physics_process(false)
 var r:=m.current_room as MissionStripRoom
 var bush:=cast_in(r,"bush")
 var rock:=cast_in(r,"rock")
 check(sun_test(bush,r),"bush alpha footprint remains attached through celestial change")
 check(sun_test(rock,r),"stone alpha footprint remains attached through celestial change")
 var foliage:=r.get_node("Foliage")
 var actual:=0
 var shadow_batches:=0
 for child in foliage.get_children():
  if child.name.begins_with("FoliageContact_"):shadow_batches+=1
  elif child.name.begins_with("Foliage_"):actual+=child.multimesh.instance_count
 check(shadow_batches<=3 and actual==r.get_foliage_count(),"batched ground art preserves actual vegetation count")
 print("GROUND_SHADOW_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
