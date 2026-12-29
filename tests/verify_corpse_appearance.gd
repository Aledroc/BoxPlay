extends Node
var failures:=0
func ck(ok:bool,label:String)->void:
 print("CORPSE_ART ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func actor_with_id(id:int,biome:int)->CreatureBase:
 var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
 z.set_meta("gait_visual_id",id);z.set_meta("appearance_biome",biome)
 add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
 return z
func matches(rig:Node,atlas:Texture2D)->bool:
 for key in rig.ORDER:
  var tex:=rig.get_part(key).texture as AtlasTexture
  if tex==null or tex.atlas!=atlas:return false
 return true
func run()->void:
 var z:=actor_with_id(17,2)
 var rig:Node=z.visual_root.get("_body_rig")
 rig.set_gait_identity(17,"normal",2)
 var atlas:Texture2D=(rig.get_part("head").texture as AtlasTexture).atlas
 z.remove_meta("gait_visual_id");z.remove_meta("appearance_biome")
 z.is_dead=true;z.visual_root._sync_visuals(.05)
 for i in 12:rig.update_death_pose(.04,Vector2.RIGHT)
 ck(atlas.resource_path.ends_with("zombie_rice_paddy.webp") and matches(rig,atlas),"living atlas remains unchanged throughout fall")
 var fresh:=actor_with_id(17,3)
 var other:Node=fresh.visual_root.get("_body_rig")
 # Simulate the reconstructed rig of a newly arrived corpse, before its
 # first living update. Exact source data and real sprites are used.
 other.configure("zombie",fresh.visual_root.char_sprite.scale,fresh.visual_root.char_sprite.offset)
 fresh.is_dead=true;other.update_death_pose(.25,Vector2.RIGHT)
 var expected:Texture2D=load("res://assets/characters/skeletons/variants/zombie_swamp.webp")
 ck(matches(other,expected),"newly replicated corpse chooses its known biome before falling")
 var original:=actor_with_id(3,4)
 var stock:Node=original.visual_root.get("_body_rig")
 stock.configure("zombie",original.visual_root.char_sprite.scale,original.visual_root.char_sprite.offset)
 original.is_dead=true;stock.update_death_pose(.25,Vector2.RIGHT)
 ck(stock.appearance_variant==0 and matches(stock,stock._atlas),"original variant stays original")
 print("CORPSE_ART_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
