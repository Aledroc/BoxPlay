extends Node2D
var failures:=0
var exports:Array=[]
var textures:Dictionary={}
var path:=OS.get_environment("BL_HEAVY_QA_OUT")
func check(ok:bool,msg:String)->void:
 print("HEAVY_ART ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func record_pose(rig:Node,label:String)->void:
 if path.is_empty():return
 var rows:Array=[]
 for name in rig.ORDER:
  var art:Sprite2D=rig.get_part(name)
  if not art.is_visible_in_tree() or not art.texture:continue
  var t:=art.global_transform
  var key:=str(art.texture.get_instance_id())
  if not textures.has(key):
   var im:=art.texture.get_image()
   if im.is_compressed():im.decompress()
   im.save_png(path+"/"+key+".png")
   textures[key]=true
  var rect:=art.get_rect()
  var z:=art.z_index
  var ancestor:=art.get_parent()
  while ancestor!=rig and ancestor is CanvasItem:
   z+=ancestor.z_index;ancestor=ancestor.get_parent()
  rows.append({"path":key+".png","z":z,"order":rows.size(),"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"x":[t.x.x,t.x.y],"y":[t.y.x,t.y.y],"origin":[t.origin.x,t.origin.y],"flip_h":art.flip_h,"flip_v":art.flip_v})
 exports.append({"id":label,"rows":rows})
func run()->void:
 if not path.is_empty():DirAccess.make_dir_recursive_absolute(path)
 for kind in ["bomber","tank","devil"]:
  test_species(kind)
 if not path.is_empty():
  var f:=FileAccess.open(path+"/poses.json",FileAccess.WRITE);f.store_string(JSON.stringify(exports))
 print("HEAVY_ART_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)

func test_species(kind:String)->void:
 var actor:CreatureBase=load("res://entities/%s.tscn"%kind).instantiate()
 add_child(actor);actor.set_physics_process(false);actor.visual_root.set_process(false)
 var rig:Node=actor.visual_root.get("_body_rig")
 var ok:bool=rig.is_configured()
 var unique:Dictionary={}
 for biome in range(1,5):
  rig.set_gait_identity(17,"normal",biome)
  var atlas_path:="res://assets/characters/skeletons/variants/%s_%s.webp"%[kind,rig.BIOME_APPEARANCES[biome]]
  var valid:bool=rig.appearance_variant==1 and rig.appearance_biome==biome
  for direction in 8:
   rig.reset_life_pose()
   var f:=Vector2.from_angle(direction*PI/4.)
   for frame in 14:rig.update_pose(direction,f,f*85.,false,false,.035,Color.WHITE)
   for part in rig.ORDER:
    var art:Sprite2D=rig.get_part(part)
    var tex:AtlasTexture=art.texture
    var expected:Array=rig._skin_data.directions[str(direction)][part].independent_rect
    valid=valid and art.visible and art.global_position.is_finite() and tex.atlas.resource_path==atlas_path and tex.region==Rect2(expected[0],expected[1],expected[2],expected[3])
    var image:=tex.get_image()
    if image.is_compressed():image.decompress()
    valid=valid and image.get_used_rect().has_area() and image.get_width()==int(expected[2]) and image.get_height()==int(expected[3])
   if direction==1:unique[atlas_path]=rig.get_part("head").texture
   record_pose(rig,"%s_%s_%d"%[kind,rig.BIOME_APPEARANCES[biome],direction])
  check(valid,"%s %s: eight native directions, unchanged regions and all visible parts"%[kind,rig.BIOME_APPEARANCES[biome]])
  ok=ok and valid
  # Return to known identity; resource wrappers must actually be shared.
  rig.set_gait_identity(3,"normal",biome)
  ok=ok and rig.appearance_variant==0
  rig.set_gait_identity(17,"normal",biome)
  rig._set_direction(1)
  ok=ok and rig.get_part("head").texture==unique[atlas_path]
 check(unique.size()==4 and ok,"four unique atlases, original remains selectable, resource reuse")
 actor.set_meta("net_id",17);actor.set_meta("appearance_biome",2);actor.visual_root._sync_visuals(.035)
 var host_texture:Texture2D=rig.get_part("head").texture
 actor.remove_meta("net_id");actor.set_meta("gait_visual_id",17);actor.visual_root._sync_visuals(.035)
 var wire_ok:=true
 for habitat in range(1,5):
  for low in [0,31,32,63]:
   var packed:int=low|((habitat-1)<<6)
   wire_ok=wire_ok and packed<=255 and (packed&63)==low and ((packed>>6)&3)+1==habitat
 check(rig.appearance_biome==2 and rig.get_part("head").texture==host_texture and wire_ok,"same host/client cosmetic identity and four complete byte codes")
 actor.queue_free()
