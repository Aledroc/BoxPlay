extends Node
## The actual mission prop builders and snapshot handlers, without another
## procedural-map bake. The separate ENet test exercises the live convoy.
class VisualWorld extends MissionWorld:
 func _ready()->void:pass
func _ready()->void:call_deferred("verify")
func verify()->void:
 var host:=VisualWorld.new();host.process_mode=Node.PROCESS_MODE_DISABLED;add_child(host)
 var client:=VisualWorld.new();client.process_mode=Node.PROCESS_MODE_DISABLED;add_child(client)
 host.mission_seed=777;client.mission_seed=777
 var failed:Array[String]=[]
 for i in host.NETWORK_MISSION_PROPS.size():
  var kind:String=host.NETWORK_MISSION_PROPS[i];var pos:=Vector2(i*120,80)
  var src:=host.spawn_prop(kind,pos,{"count":3,"index":1})
  match kind:
   "flag":(src as Sprite2D).texture=preload("res://assets/missions/lowered.svg")
   "samples":
    var s:=src as Sprite2D;s.texture=preload("res://assets/missions/fuel.svg");s.scale=Vector2.ONE*.32;s.offset.y=-20.;s.hide()
   "jeep":src.call("drive",Vector2.UP,7.0)
   "barricade":
    src.get_node("BarricadeProgressBg").show();var b:=src.get_node("BarricadeProgress") as ColorRect;b.show();b.size.x=23.5
   "cage":
    (src.get_node("Gate") as Sprite2D).texture=preload("res://assets/missions/open_gate.svg")
    for n in 3:src.get_node("Inside%d"%n).hide()
   "nest","prisoner":(src.get_node("HpBar") as ColorRect).size.x=9.4
  var wire_kind:="mission_prop:"+kind
  var state:Variant=host._net_object_extra(src,wire_kind)
  var entry:Array=[i+1,wire_kind,pos.x,pos.y,state]
  var dst:=client._create_net_object(wire_kind,i+1,pos,entry)
  if not is_instance_valid(dst):failed.append(kind+": missing visual");continue
  client._apply_net_object_state(dst,wire_kind,pos,entry)
  var ok:bool=dst.visible==src.visible and dst.global_position.is_equal_approx(src.global_position) and dst.get_meta("mission_prop_kind")==kind
  if src is Sprite2D:
   ok=ok and (dst as Sprite2D).texture==src.texture and src.global_scale.distance_to(dst.global_scale)<.00015 and src.offset.distance_to(dst.offset)<.15
   if kind=="jeep":ok=ok and src.region_rect==dst.region_rect and src.get("heading")==dst.get("heading")
  if kind=="barricade":ok=ok and dst.get_node("BarricadeProgress").visible and is_equal_approx(dst.get_node("BarricadeProgress").size.x,23.5)
  if kind=="cage":ok=ok and dst.get_node("Gate").texture.resource_path.ends_with("open_gate.svg") and not dst.get_node("Inside2").visible
  if kind in ["nest","prisoner"]:ok=ok and is_equal_approx(dst.get_node("HpBar").size.x,9.4)
  if kind=="artillery":ok=ok and dst.get_meta("artillery_art_variant")==src.get_meta("artillery_art_variant")
  if not ok:failed.append(kind+": visual state mismatch")
  print("PROP_ART ",kind," replicated=",ok)
 print("PROP_ART_RESULT kinds=",host.NETWORK_MISSION_PROPS.size()," failures=",failed)
 get_tree().quit(0 if failed.is_empty() else 1)
